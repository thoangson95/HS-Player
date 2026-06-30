import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fijkplayer/fijkplayer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../providers/providers.dart';
import '../../data/models/channel.dart';
import '../../data/models/watch_history.dart';
import '../../data/models/movie_skip_settings.dart';
import '../widgets/common/toast.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  final String channelId;
  final String? streamUrl;
  final List<Channel>? relatedServers;
  final List<Channel>? allEpisodes;

  const PlayerScreen({super.key, required this.channelId, this.streamUrl, this.relatedServers, this.allEpisodes});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  FijkPlayer player = FijkPlayer();
  Timer? _saveTimer;
  Timer? _hideOverlayTimer;
  Timer? _seekDebounceTimer;
  int? _pendingSeekPosition;

  void _debouncedSeek(int targetMilliseconds) {
    if (targetMilliseconds < 0) targetMilliseconds = 0;
    if (_duration.inMilliseconds > 0 && targetMilliseconds > _duration.inMilliseconds) {
      targetMilliseconds = _duration.inMilliseconds;
    }
    
    _pendingSeekPosition = targetMilliseconds;
    
    // Cập nhật giao diện ngay lập tức
    _positionNotifier.value = Duration(milliseconds: targetMilliseconds);
    
    _seekDebounceTimer?.cancel();
    _seekDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      if (_pendingSeekPosition != null) {
        player.seekTo(_pendingSeekPosition!);
        _pendingSeekPosition = null;
      }
    });
  }
  
  late String _currentChannelId;
  late List<Channel>? _currentRelatedServers;
  String _currentStreamUrl = '';
  
  bool _isPopping = false;
  bool _isLoading = true;
  bool _showOverlay = true;
  FijkState _lastState = FijkState.idle;

  final ValueNotifier<Duration> _positionNotifier = ValueNotifier(Duration.zero);
  Duration _duration = Duration.zero;

  late final FocusNode _playPauseFocusNode;
  final FocusNode _skipIntroFocusNode = FocusNode();
  late final FocusNode _backFocusNode;
  final FocusNode _skipAdFocusNode = FocusNode();
  final FocusNode _episodesFocusNode = FocusNode();
  final FocusNode _serversFocusNode = FocusNode();
  final FocusNode _extPlayerFocusNode = FocusNode();

  bool _showSkipIntro = false;
  Timer? _skipIntroHideTimer;
  MovieSkipSettings? _movieSkipSettings;
  
  late final FocusNode _sliderFocusNode;

  KeyEventResult _handleRightSideKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        FocusNode? leftmost;
        if (_movieSkipSettings != null && _movieSkipSettings!.skipAdDurationSeconds > 0) leftmost = _skipAdFocusNode;
        else if (widget.allEpisodes != null && widget.allEpisodes!.length > 1) leftmost = _episodesFocusNode;
        else if (_currentRelatedServers != null && _currentRelatedServers!.length > 1) leftmost = _serversFocusNode;
        else leftmost = _extPlayerFocusNode;
        
        if (node == leftmost) {
           _backFocusNode.requestFocus();
           return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void initState() {
    super.initState();
    _currentChannelId = widget.channelId;
    _currentRelatedServers = widget.relatedServers;

    _skipAdFocusNode.onKeyEvent = _handleRightSideKey;
    _episodesFocusNode.onKeyEvent = _handleRightSideKey;
    _serversFocusNode.onKeyEvent = _handleRightSideKey;
    _extPlayerFocusNode.onKeyEvent = _handleRightSideKey;

    _backFocusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            _playPauseFocusNode.requestFocus();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            if (_movieSkipSettings != null && _movieSkipSettings!.skipAdDurationSeconds > 0) {
              _skipAdFocusNode.requestFocus();
            } else if (widget.allEpisodes != null && widget.allEpisodes!.length > 1) {
              _episodesFocusNode.requestFocus();
            } else if (_currentRelatedServers != null && _currentRelatedServers!.length > 1) {
              _serversFocusNode.requestFocus();
            } else {
              _extPlayerFocusNode.requestFocus();
            }
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      }
    );

    _playPauseFocusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _backFocusNode.requestFocus();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            _sliderFocusNode.requestFocus();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
    );
    
    _sliderFocusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _playPauseFocusNode.requestFocus();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            return KeyEventResult.handled; // Chặn nhảy ra khỏi slider
          }
        }
        return KeyEventResult.ignored;
      },
    );
    
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
    
    // Đợi widget mount xong mới đọc settings
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPlayer();
    });
  }

  Channel? _getChannel() {
    final channels = ref.read(channelsProvider);
    try { 
      return channels.firstWhere((c) => c.id == _currentChannelId); 
    } catch (_) {
      if (widget.allEpisodes != null) {
        try { return widget.allEpisodes!.firstWhere((c) => c.id == _currentChannelId); } catch (_) {}
      }
      if (widget.relatedServers != null) {
        try { return widget.relatedServers!.firstWhere((c) => c.id == _currentChannelId); } catch (_) {}
      }
    }
    return null;
  }

  Future<void> _initPlayer() async {
    if (!mounted) return;
    setState(() { _isLoading = true; });
    
    final channel = _getChannel();
    
    final history = ref.read(historyProvider.notifier).getHistoryForChannel(_currentChannelId);
    final settings = ref.read(settingsProvider);
    
    // Đọc skip settings
    String movieName = '';
    if (channel != null) {
      final gtMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(channel.groupTitle);
      movieName = gtMatch?.group(1)?.trim() ?? channel.groupTitle;
    } else if (history != null) {
      final gtMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(history.groupTitle);
      movieName = gtMatch?.group(1)?.trim() ?? history.groupTitle;
    }
    if (movieName.isNotEmpty) {
      _movieSkipSettings = ref.read(skipSettingsProvider.notifier).getSkipSettingsForMovie(movieName);
    }
    
    String finalStreamUrl = '';
    if (widget.streamUrl != null && widget.streamUrl!.isNotEmpty) {
      finalStreamUrl = widget.streamUrl!;
    } else if (channel != null) {
      finalStreamUrl = channel.streamUrl;
    } else if (history != null && history.streamUrl.isNotEmpty) {
      finalStreamUrl = history.streamUrl;
    }

    if (finalStreamUrl.isEmpty) {
      if (mounted) context.showToast('Không tìm thấy link phát', isError: true);
      return;
    }
    _currentStreamUrl = finalStreamUrl;
    
    // Resolve URL qua proxy
    final resolvedUrl = await _resolveStreamUrl(finalStreamUrl);
    
    _applyOptimizedOptions(settings.lowPerformanceMode);
    _setupPlayerListeners();

    await player.setDataSource(resolvedUrl, autoPlay: true);

    if (history != null && history.positionSeconds > 0) {
      for (int i = 0; i < 15; i++) {
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        if (player.value.duration.inSeconds > 0) {
          await player.seekTo(history.positionSeconds * 1000);
          break;
        }
      }
    }

    _saveTimer = Timer.periodic(const Duration(seconds: 15), (_) => _savePosition());
    _startHideOverlayTimer();
    
    if (mounted) setState(() { _isLoading = false; });
  }
  
  void _setupPlayerListeners() {
    player.addListener(_onPlayerChange);
    
    // Update position chỉ khi showOverlay (giảm tải CPU)
    player.onCurrentPosUpdate.listen((pos) {
      if (!mounted) return;
      
      // Kiểm tra Skip Intro
      if (_movieSkipSettings != null && _movieSkipSettings!.skipIntroDurationSeconds > 0) {
        int currentSec = pos.inSeconds;
        int startSec = _movieSkipSettings!.skipIntroStartSeconds;
        if (currentSec >= startSec && currentSec < startSec + 10) {
          if (!_showSkipIntro) {
            setState(() { _showSkipIntro = true; });
            _skipIntroHideTimer?.cancel();
            _skipIntroHideTimer = Timer(const Duration(seconds: 10), () {
              if (mounted) setState(() { _showSkipIntro = false; });
            });
            // Focus nút skip intro
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted && _skipIntroFocusNode.canRequestFocus) {
                _skipIntroFocusNode.requestFocus();
              }
            });
          }
        } else {
          if (_showSkipIntro) {
            setState(() { _showSkipIntro = false; });
          }
        }
      }
      
      if (_showOverlay) {
        _positionNotifier.value = pos;
      }
    });
  }

  void _applyOptimizedOptions(bool lowPerfMode) {
    // === TẦNG 1: HARDWARE DECODING TỐI ĐA ===
    player.setOption(FijkOption.playerCategory, "mediacodec", 1);
    player.setOption(FijkOption.playerCategory, "mediacodec-avc", 1); // Chỉ dùng HW decode cho H264
    player.setOption(FijkOption.playerCategory, "mediacodec-hevc", 1); // Và H265
    player.setOption(FijkOption.playerCategory, "mediacodec-auto-rotate", 0);

    if (lowPerfMode) {
      // Bỏ qua deblock filter (Cực kỳ hiệu quả cho máy yếu, giảm mượt một chút nhưng ăn cực ít CPU)
      player.setOption(FijkOption.codecCategory, "skip_loop_filter", 48); 
      player.setOption(FijkOption.playerCategory, "framedrop", 5); // Cho phép drop frame để giữ đồng bộ A/V và tránh khựng
      player.setOption(FijkOption.playerCategory, "max-fps", 30);
    } else {
      player.setOption(FijkOption.codecCategory, "skip_loop_filter", 0); 
      player.setOption(FijkOption.playerCategory, "framedrop", 1); // Drop frame chuẩn để tránh mất đồng bộ Audio/Video
    }

    // === BUFFER TỐI ƯU ===
    player.setOption(FijkOption.playerCategory, "max-buffer-size", 5 * 1024 * 1024); // 5MB thay vì 15MB để tránh tràn RAM máy chiếu
    player.setOption(FijkOption.playerCategory, "min-frames", 5);
    player.setOption(FijkOption.playerCategory, "infbuf", 0); // 0: KHÔNG dùng buffer vô hạn để tránh đầy RAM kích hoạt GC (Garbage Collection) gây giật lag mỗi vài giây!
    player.setOption(FijkOption.playerCategory, "packet-buffering", 1);

    // === AUDIO SYNC ===
    player.setOption(FijkOption.playerCategory, "opensles", 0); // Tắt OpenSL ES, dùng AudioTrack nhẹ hơn
    player.setOption(FijkOption.playerCategory, "soundtouch", 0); // TẮT soundtouch để tránh CPU bị quá tải gây giật hình

    // === MẠNG ===
    player.setOption(FijkOption.formatCategory, "reconnect", 1);
    player.setOption(FijkOption.formatCategory, "timeout", 10000000);
    player.setOption(FijkOption.formatCategory, "rw_timeout", 10000000);
    player.setOption(FijkOption.formatCategory, "dns_cache_clear", 1);
    
    // ĐỂ PLAYER TỰ DO TÍNH TOÁN (Xóa flush_packets để tránh bị khựng mỗi vài giây do ép đẩy dữ liệu)
    player.setOption(FijkOption.formatCategory, "analyzeduration", 5000000); // Tăng lên 5s để nhận diện chuẩn A/V sync
    player.setOption(FijkOption.formatCategory, "probesize", 1024 * 1024 * 5); // 5MB
  }

  void _onPlayerChange() {
    if (!mounted) return;
    
    final value = player.value;
    
    // Cập nhật duration 1 lần, không dùng setState nhiều
    if (_duration != value.duration) {
      setState(() { _duration = value.duration; });
    }
    
    // Ẩn overlay ngay lập tức khi video thực sự bắt đầu phát (từ trạng thái khác chuyển sang started)
    if (value.state == FijkState.started && _lastState != FijkState.started) {
      setState(() { _showOverlay = false; });
    }
    
    _lastState = value.state;
    
    if (value.state == FijkState.error) {
      context.showToast('Lỗi phát video!', isError: true);
    }
  }

  void _startHideOverlayTimer() {
    _hideOverlayTimer?.cancel();
    _hideOverlayTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && player.state == FijkState.started) {
        setState(() => _showOverlay = false);
      }
    });
  }

  void _toggleOverlay() {
    setState(() => _showOverlay = !_showOverlay);
    if (_showOverlay) {
      _positionNotifier.value = player.currentPos; // Update ngay khi bật
      _startHideOverlayTimer();
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted && _playPauseFocusNode.canRequestFocus) {
          _playPauseFocusNode.requestFocus();
        }
      });
    }
  }

  Future<void> _savePosition() async {
    if (_duration.inSeconds == 0) return;
    
    final channel = _getChannel();
    
    final historyObj = ref.read(historyProvider.notifier).getHistoryForChannel(_currentChannelId);
    
    // Đọc position hiện tại
    final currentPosSeconds = player.currentPos.inSeconds;
    final isCompleted = currentPosSeconds > (_duration.inSeconds * 0.95);

    final history = WatchHistory(
      channelId: _currentChannelId,
      channelName: channel?.name ?? historyObj?.channelName ?? 'Unknown',
      groupTitle: channel?.groupTitle ?? historyObj?.groupTitle ?? '',
      logo: channel?.logo ?? historyObj?.logo ?? '',
      streamUrl: channel?.streamUrl ?? widget.streamUrl ?? historyObj?.streamUrl ?? '',
      watchedAt: DateTime.now(),
      positionSeconds: currentPosSeconds,
      durationSeconds: _duration.inSeconds,
      isCompleted: isCompleted,
    );
    
    await ref.read(historyProvider.notifier).addOrUpdateHistorySilent(history);
  }

  Future<void> _switchServer(Channel newChannel, {bool seekToCurrentPos = true}) async {
    _savePosition();

    Duration currentPos = player.currentPos;
    
    _saveTimer?.cancel();
    _seekDebounceTimer?.cancel();
    _pendingSeekPosition = null;
    
    setState(() {
      _isLoading = true; // Ẩn hoàn toàn video cũ trên UI trước
    });
    
    // GIẢI PHÓNG HOÀN TOÀN TRÌNH PHÁT CŨ ĐỂ TRÁNH TRÀN BỘ NHỚ VÀ CHỒNG CHÉO MEDIA CODEC
    await player.release();
    player = FijkPlayer();
    
    setState(() {
      _currentChannelId = newChannel.id;
      _currentStreamUrl = newChannel.streamUrl;
    });
    
    final resolvedUrl = await _resolveStreamUrl(newChannel.streamUrl);
    
    final settings = ref.read(settingsProvider);
    _applyOptimizedOptions(settings.lowPerformanceMode);
    
    _setupPlayerListeners();
    
    await player.setDataSource(resolvedUrl, autoPlay: true);
    
    if (seekToCurrentPos && currentPos.inSeconds > 0) {
      for (int i = 0; i < 10; i++) {
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        if (player.value.duration.inSeconds > 0) {
          await player.seekTo(currentPos.inMilliseconds);
          break;
        }
      }
    }
    
    _saveTimer = Timer.periodic(const Duration(seconds: 15), (_) => _savePosition());
    
    if (mounted) setState(() { _isLoading = false; });
  }

  void _showServerSelection() {
    if (_currentRelatedServers == null || _currentRelatedServers!.length <= 1) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black87,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Đổi Server', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              Expanded(
                child: ListView(
                  shrinkWrap: true,
                  children: _currentRelatedServers!.map((ep) {
                    String rawName = ep.name;
                    final match = RegExp(r'\((.*?)\)|\[(.*?)\]$').firstMatch(rawName);
                    final serverName = match != null ? (match.group(1) ?? match.group(2) ?? rawName) : rawName;
                    final isCurrent = ep.id == _currentChannelId;
                    
                    return ListTile(
                      title: Text(serverName ?? ep.name, style: TextStyle(color: isCurrent ? Colors.green : Colors.white)),
                      trailing: isCurrent ? const Icon(Icons.check, color: Colors.green) : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        if (!isCurrent) _switchServer(ep);
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEpisodeSelection() {
    if (widget.allEpisodes == null || widget.allEpisodes!.isEmpty) return;
    
    final Map<String, List<Channel>> grouped = {};
    for (var ep in widget.allEpisodes!) {
      String rawName = ep.name;
      final gtMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(ep.groupTitle);
      String movieTitle = gtMatch?.group(1)?.trim() ?? ep.groupTitle;
      
      if (rawName.toLowerCase().startsWith(movieTitle.toLowerCase())) {
        rawName = rawName.substring(movieTitle.length).trim();
        if (rawName.startsWith('-')) rawName = rawName.substring(1).trim();
      }

      final match = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$').firstMatch(rawName);
      final baseName = match != null ? match.group(1)?.trim() : rawName;
      final key = baseName ?? rawName;
      
      if (!grouped.containsKey(key)) grouped[key] = [];
      grouped[key]!.add(ep);
    }
    
    final groups = grouped.entries.map((e) => MapEntry(e.key, e.value)).toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black87,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: Container(
            height: MediaQuery.of(context).size.height * 0.6,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Chọn Tập', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: MediaQuery.of(context).size.width > 600 ? 5 : 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 2.5,
                    ),
                    itemCount: groups.length,
                    itemBuilder: (context, index) {
                      final groupName = groups[index].key;
                      final servers = groups[index].value;
                      final firstEp = servers.first;
                      final isCurrentEpisode = servers.any((s) => s.id == _currentChannelId);
                      
                      return ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isCurrentEpisode ? Colors.green : Colors.black54,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(4),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          if (!isCurrentEpisode) {
                            setState(() => _currentRelatedServers = servers);
                            _switchServer(firstEp, seekToCurrentPos: false);
                          }
                        },
                        child: Text(
                          groupName, 
                          textAlign: TextAlign.center, 
                          style: const TextStyle(fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<String> _resolveStreamUrl(String url) async {
    try {
      if (mounted) context.showToast('Đang lấy link phát...', isInfo: true);
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 10);
      final request = await client.getUrl(Uri.parse(url));
      request.followRedirects = false; 
      final response = await request.close();
      
      if (response.statusCode == 301 || response.statusCode == 302 || response.statusCode == 307) {
        final location = response.headers.value('location');
        if (location != null && location.isNotEmpty) {
          client.close();
          return location;
        }
      }
      
      final body = await response.transform(const SystemEncoding().decoder).join();
      client.close();
      
      final trimmed = body.trim();
      if (trimmed.startsWith('http') && !trimmed.contains('\n') && !trimmed.contains('<')) {
        return trimmed;
      }
      return url;
    } catch (e) { return url; }
  }

  Future<void> _openInExternalPlayer() async {
    if (_currentStreamUrl.isEmpty) {
      if (mounted) context.showToast('Không có link phát', isError: true);
      return;
    }
    
    await player.pause();
    
    final resolvedUrl = await _resolveStreamUrl(_currentStreamUrl);
    
    if (Platform.isAndroid) {
      try {
        final intent = AndroidIntent(
          action: 'action_view',
          data: resolvedUrl,
          type: 'video/*',
          flags: <int>[268435456], 
        );
        await intent.launch();
        if (mounted) context.showToast('Đã mở bằng trình phát ngoài');
      } catch (e) {
        final uri = Uri.parse(resolvedUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          if (mounted) context.showToast('Không tìm thấy trình phát video. Hãy cài MX Player!', isError: true);
          await player.start(); 
        }
      }
    } else {
      final uri = Uri.parse(resolvedUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  void _playNextEpisode() {
    if (widget.allEpisodes == null || widget.allEpisodes!.isEmpty) return;
    
    final Map<String, List<Channel>> grouped = {};
    for (var ep in widget.allEpisodes!) {
      final match = RegExp(r'^(.*?)(?:\s+\((.*?)\))?$').firstMatch(ep.name);
      final baseName = match != null ? match.group(1)?.trim() : ep.name;
      final key = baseName ?? ep.name;
      if (!grouped.containsKey(key)) grouped[key] = [];
      grouped[key]!.add(ep);
    }
    final groups = grouped.entries.map((e) => MapEntry(e.key, e.value)).toList();
    
    int currentIndex = groups.indexWhere((g) => g.value.any((c) => c.id == _currentChannelId));
    if (currentIndex != -1 && currentIndex < groups.length - 1) {
      final nextGroupServers = groups[currentIndex + 1].value;
      setState(() => _currentRelatedServers = nextGroupServers);
      _switchServer(nextGroupServers.first, seekToCurrentPos: false);
    } else {
      if (mounted) context.showToast('Đây là tập cuối', isInfo: true);
    }
  }

  void _playPreviousEpisode() {
    if (widget.allEpisodes == null || widget.allEpisodes!.isEmpty) return;
    
    final Map<String, List<Channel>> grouped = {};
    for (var ep in widget.allEpisodes!) {
      final match = RegExp(r'^(.*?)(?:\s+\((.*?)\))?$').firstMatch(ep.name);
      final baseName = match != null ? match.group(1)?.trim() : ep.name;
      final key = baseName ?? ep.name;
      if (!grouped.containsKey(key)) grouped[key] = [];
      grouped[key]!.add(ep);
    }
    final groups = grouped.entries.map((e) => MapEntry(e.key, e.value)).toList();
    
    int currentIndex = groups.indexWhere((g) => g.value.any((c) => c.id == _currentChannelId));
    if (currentIndex > 0) {
      final prevGroupServers = groups[currentIndex - 1].value;
      setState(() => _currentRelatedServers = prevGroupServers);
      _switchServer(prevGroupServers.first, seekToCurrentPos: false);
    } else {
      if (mounted) context.showToast('Đây là tập đầu tiên', isInfo: true);
    }
  }

  void _handleDpadPress(KeyEvent event) {
    if (event is KeyDownEvent) {
      final settings = ref.read(settingsProvider);
      final step = Duration(seconds: settings.seekStepSeconds);
      
      if (event.logicalKey == LogicalKeyboardKey.mediaPlayPause) {
        if (player.state == FijkState.started) {
          player.pause();
        } else {
          player.start();
        }
        return;
      }

      if (!_showOverlay) {
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _startHideOverlayTimer();
          _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) - step.inMilliseconds);
        } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _startHideOverlayTimer();
          _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) + step.inMilliseconds);
        } else if (event.logicalKey == LogicalKeyboardKey.select || event.logicalKey == LogicalKeyboardKey.enter) {
          if (!_skipIntroFocusNode.hasFocus) {
            _toggleOverlay();
          }
        }
      } else {
        _startHideOverlayTimer(); // reset timer khi đang hiện overlay mà có bấm
      }
      
      if (event.logicalKey == LogicalKeyboardKey.mediaTrackNext) {
        _playNextEpisode();
      } else if (event.logicalKey == LogicalKeyboardKey.mediaTrackPrevious) {
        _playPreviousEpisode();
      }
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    if (duration.inHours > 0) {
      return "${duration.inHours}:$twoDigitMinutes:$twoDigitSeconds";
    }
    return "$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _hideOverlayTimer?.cancel();
    _seekDebounceTimer?.cancel();
    _positionNotifier.dispose();
    _playPauseFocusNode.dispose();
    _skipIntroFocusNode.dispose();
    _backFocusNode.dispose();
    if (!_isPopping) {
       _savePosition().then((_) {
         Future.microtask(() => ref.read(historyProvider.notifier).refresh());
       });
       player.release();
       SystemChrome.setPreferredOrientations([]);
       SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
       WakelockPlus.disable();
    }
    super.dispose();
  }

  void _exitPlayer() async {
    if (!_isPopping) {
      setState(() { _isPopping = true; });
      _saveTimer?.cancel();
      _hideOverlayTimer?.cancel();
      _seekDebounceTimer?.cancel();
      await _savePosition();
      await player.release();
      SystemChrome.setPreferredOrientations([]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
      WakelockPlus.disable();
      Future.microtask(() => ref.read(historyProvider.notifier).refresh());
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isSmallScreen = MediaQuery.of(context).size.shortestSide < 600;
    
    return PopScope(
      canPop: _isPopping,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (_showOverlay) {
          setState(() { _showOverlay = false; });
          return;
        }
        _exitPlayer();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          autofocus: true,
          onKeyEvent: (node, event) {
            _handleDpadPress(event);
            return KeyEventResult.ignored; 
          },
          child: GestureDetector(
            onTap: _toggleOverlay,
            behavior: HitTestBehavior.opaque,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : FijkView(
                          player: player,
                          color: Colors.transparent,
                          panelBuilder: (FijkPlayer player, FijkData data, BuildContext context, Size viewSize, Rect texturePos) {
                            // Không dùng panel mặc định, trả về Container rỗng để dùng Overlay custom
                            return Container();
                          },
                          fit: settings.videoFitMode == 'cover' ? FijkFit.cover : (settings.videoFitMode == 'fill' ? FijkFit.fill : FijkFit.contain),
                        ),
                ),
                
                if (_showOverlay)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: Container(color: Colors.black45),
                    ),
                  ),

                if (_showOverlay)
                  Positioned.fill(
                    child: Center(
                      child: FocusTraversalGroup(
                        policy: WidgetOrderTraversalPolicy(),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            iconSize: 48,
                            focusColor: Colors.white24,
                            icon: const Icon(Icons.replay_10, color: Colors.white),
                            onPressed: () {
                              _startHideOverlayTimer();
                              _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) - (settings.seekStepSeconds * 1000));
                            },
                          ),
                          const SizedBox(width: 32),
                          IconButton(
                            focusNode: _playPauseFocusNode,
                            iconSize: 64,
                            focusColor: Colors.white24,
                            icon: Icon(player.state == FijkState.started ? Icons.pause_circle_filled : Icons.play_circle_filled, color: Colors.white),
                            onPressed: () {
                              if (player.state == FijkState.started) {
                                player.pause();
                                _startHideOverlayTimer();
                              } else {
                                player.start();
                                setState(() { _showOverlay = false; });
                              }
                              setState(() {}); 
                            },
                          ),
                          const SizedBox(width: 32),
                          IconButton(
                            iconSize: 48,
                            focusColor: Colors.white24,
                            icon: const Icon(Icons.forward_10, color: Colors.white),
                            onPressed: () {
                              _startHideOverlayTimer();
                              _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) + (settings.seekStepSeconds * 1000));
                            },
                          ),
                        ],
                      ),
                      ),
                    ),
                  ),

                if (_showSkipIntro && _movieSkipSettings != null)
                  Positioned(
                    bottom: 100,
                    right: 32,
                    child: RepaintBoundary(
                      child: ElevatedButton.icon(
                        focusNode: _skipIntroFocusNode,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.9),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        icon: const Icon(Icons.fast_forward),
                        label: const Text('Bỏ qua giới thiệu'),
                        onPressed: () {
                          _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) + (_movieSkipSettings!.skipIntroDurationSeconds * 1000));
                          setState(() { _showSkipIntro = false; });
                        },
                      ),
                    ),
                  ),

                if (_showOverlay)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: RepaintBoundary(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, Colors.black87],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (!isSmallScreen)
                              IconButton(
                                icon: Icon(player.state == FijkState.started ? Icons.pause : Icons.play_arrow, color: Colors.white),
                                onPressed: () {
                                  if (player.state == FijkState.started) {
                                    player.pause();
                                    _startHideOverlayTimer();
                                  } else {
                                    player.start();
                                    setState(() { _showOverlay = false; });
                                  }
                                  setState(() {}); // re-render icon
                                },
                              ),
                            
                            Expanded(
                              child: ValueListenableBuilder<Duration>(
                                valueListenable: _positionNotifier,
                                builder: (context, position, child) {
                                  return Row(
                                    children: [
                                      Text(_formatDuration(position), style: const TextStyle(color: Colors.white)),
                                      Expanded(
                                        child: ListenableBuilder(
                                          listenable: _sliderFocusNode,
                                          builder: (context, _) {
                                            return Container(
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: _sliderFocusNode.hasFocus ? Colors.red : Colors.transparent,
                                                  width: 2,
                                                ),
                                                borderRadius: BorderRadius.circular(20),
                                                color: _sliderFocusNode.hasFocus ? Colors.white.withOpacity(0.1) : Colors.transparent,
                                              ),
                                              child: Slider(
                                                autofocus: true,
                                                focusNode: _sliderFocusNode,
                                                value: position.inSeconds.toDouble(),
                                                min: 0,
                                                max: _duration.inSeconds > 0 ? _duration.inSeconds.toDouble() : 100,
                                                activeColor: Colors.red,
                                                inactiveColor: Colors.white30,
                                                onChanged: (val) {
                                                  _startHideOverlayTimer();
                                                  if (_duration.inSeconds > 0) {
                                                    _debouncedSeek(val.toInt() * 1000);
                                                  }
                                                },
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            
                            Text(_formatDuration(_duration), style: const TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (settings.showClockInPlayer && !settings.lowPerformanceMode)
                  const Positioned(
                    top: 16,
                    right: 16,
                    child: RepaintBoundary(
                      child: PlayerClockWidget(),
                    ),
                  ),
                
                if (_showOverlay)
                  Positioned(
                    top: 16,
                    left: 16,
                    right: (settings.showClockInPlayer && !settings.lowPerformanceMode) ? 110 : 16,
                    child: RepaintBoundary(
                      child: Focus(
                        canRequestFocus: false,
                        onKeyEvent: (node, event) {
                          if (event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent')) {
                            if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                              _playPauseFocusNode.requestFocus();
                              return KeyEventResult.handled;
                            }
                          }
                          return KeyEventResult.ignored;
                        },
                        child: Row(
                          children: [
                            IconButton(
                              focusNode: _backFocusNode,
                              focusColor: Colors.white24,
                              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30),
                              onPressed: _exitPlayer,
                            ),
                            const Spacer(),
                            if (_movieSkipSettings != null && _movieSkipSettings!.skipAdDurationSeconds > 0)
                              IconButton(
                                focusNode: _skipAdFocusNode,
                                focusColor: Colors.white24,
                                icon: const Icon(Icons.block, color: Colors.white),
                                tooltip: 'Bỏ qua quảng cáo',
                                onPressed: () {
                                  _startHideOverlayTimer();
                                  _debouncedSeek((_pendingSeekPosition ?? player.currentPos.inMilliseconds) + (_movieSkipSettings!.skipAdDurationSeconds * 1000));
                                },
                              ),
                            if (widget.allEpisodes != null && widget.allEpisodes!.length > 1)
                              IconButton(
                                focusNode: _episodesFocusNode,
                                focusColor: Colors.white24,
                                icon: const Icon(Icons.list, color: Colors.white),
                                tooltip: 'Chọn Tập',
                                onPressed: _showEpisodeSelection,
                              ),
                            if (_currentRelatedServers != null && _currentRelatedServers!.length > 1)
                              IconButton(
                                focusNode: _serversFocusNode,
                                focusColor: Colors.white24,
                                icon: const Icon(Icons.dns, color: Colors.white),
                                tooltip: 'Đổi Server',
                                onPressed: _showServerSelection,
                              ),
                            IconButton(
                              focusNode: _extPlayerFocusNode,
                              focusColor: Colors.white24,
                              icon: const Icon(Icons.open_in_new, color: Colors.white),
                              tooltip: 'Mở bằng trình phát ngoài (MX Player, VLC...)',
                              onPressed: _openInExternalPlayer,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PlayerClockWidget extends StatefulWidget {
  const PlayerClockWidget({super.key});

  @override
  State<PlayerClockWidget> createState() => _PlayerClockWidgetState();
}

class _PlayerClockWidgetState extends State<PlayerClockWidget> {
  late Timer _timer;
  late DateTime _time;

  @override
  void initState() {
    super.initState();
    _time = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (now.minute != _time.minute) {
        if (mounted) setState(() => _time = now);
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timeString = '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.access_time, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(timeString, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
