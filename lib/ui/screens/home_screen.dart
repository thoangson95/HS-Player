import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../data/models/channel.dart';
import '../../data/models/movie_skip_settings.dart';
import '../../providers/providers.dart';
import '../widgets/common/toast.dart';
import '../widgets/hero_carousel.dart';
import '../widgets/horizontal_movie_row.dart';
import 'player_screen.dart';
import 'movie_detail_screen.dart';
import 'category_screen.dart';
import '../../core/constants/app_colors.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    final activePlaylist = ref.read(activePlaylistProvider);
    if (activePlaylist == null) {
      if (mounted) context.showToast('Đang tải danh sách nguồn phim...', isInfo: true);
      try {
        final response = await http.get(Uri.parse('https://demo41v2.nasanivietnam.info/NguonPhim/playlist.php'));
        if (response.statusCode == 200) {
          final List<dynamic> sources = jsonDecode(response.body);
          for (var source in sources) {
            try {
              await ref.read(playlistRepositoryProvider).syncPlaylist(source['url'], name: source['name']);
            } catch (e) {
              debugPrint("Error syncing ${source['url']}: $e");
            }
          }
          if (mounted) context.showToast('Tải thành công!');
        }
      } catch (e) {
        if (mounted) context.showToast('Lỗi tải phim: $e', isError: true);
      } finally {
        ref.invalidate(playlistsProvider);
        ref.invalidate(activePlaylistProvider);
        ref.invalidate(channelsProvider);
      }
    } else {
      final settings = ref.read(settingsProvider);
      if (settings.autoRefreshInterval > 0 &&
          DateTime.now().difference(activePlaylist.updatedAt).inHours >= settings.autoRefreshInterval) {
        ref.read(playlistRepositoryProvider).syncPlaylist(activePlaylist.url, name: activePlaylist.name).then((_) {
          ref.invalidate(playlistsProvider);
          ref.invalidate(activePlaylistProvider);
          ref.invalidate(channelsProvider);
        }).catchError((e) {
          debugPrint('Auto refresh failed: $e');
        });
      }
    }
  }

  void _showSourceDialog() {
    final playlists = ref.read(playlistsProvider);
    if (playlists.isEmpty) {
      context.showToast('Chưa có nguồn phim nào.', isError: true);
      return;
    }
    
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Đổi nguồn phim', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              const Divider(color: AppColors.surfaceHighlight, height: 1),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: playlists.map((p) {
                      return ListTile(
                        title: Text(p.name, style: const TextStyle(color: AppColors.textPrimary)),
                        trailing: p.isActive ? const Icon(Icons.check_circle, color: AppColors.accent) : null,
                        onTap: () {
                          Navigator.pop(context);
                          ref.read(playlistRepositoryProvider).setActivePlaylist(p.id).then((_) {
                            ref.invalidate(activePlaylistProvider);
                            ref.invalidate(channelsProvider);
                            if (mounted) context.showToast('Đã đổi nguồn sang ${p.name}');
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _navigateToPlayer(Channel channel) {
    // 0. Tìm Real Channel từ TẤT CẢ NGUỒN (Playlists) thay vì chỉ nguồn hiện tại
    final allChannelsInApp = ref.read(playlistRepositoryProvider).getAllChannels();
    Channel realChannel = channel;
    try {
      // 1. Cố gắng match bằng URL nếu URL cố định
      realChannel = allChannelsInApp.firstWhere((c) => c.streamUrl == channel.streamUrl && c.streamUrl.isNotEmpty);
    } catch (_) {
      try {
        // 2. Fallback match chuẩn theo tên tập và tên phim
        realChannel = allChannelsInApp.firstWhere((c) => c.name == channel.name && c.groupTitle == channel.groupTitle);
      } catch (_) {
        try {
          // 3. Fallback match theo tên tập và TÊN PHIM ĐÃ LỌC (baseName)
          final regex = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false);
          final oldBaseName = regex.firstMatch(channel.groupTitle)?.group(1)?.trim() ?? channel.groupTitle;
          
          realChannel = allChannelsInApp.firstWhere((c) {
             final newBaseName = regex.firstMatch(c.groupTitle)?.group(1)?.trim() ?? c.groupTitle;
             return c.name == channel.name && newBaseName == oldBaseName;
          });
        } catch (_) {}
      }
    }

    // 1. Tìm cleanMovieName từ realChannel
    final regex = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false);
    final gtMatch = regex.firstMatch(realChannel.groupTitle);
    final movieName = gtMatch?.group(1)?.trim() ?? realChannel.groupTitle;

    // 2. Tìm tất cả các episodes của phim này từ ĐÚNG PLAYLIST CỦA NÓ
    final playlistChannels = ref.read(playlistRepositoryProvider).getChannels(realChannel.playlistId);
    final movieEpisodes = playlistChannels.where((c) {
      final cMatch = regex.firstMatch(c.groupTitle);
      final cBaseName = cMatch?.group(1)?.trim() ?? c.groupTitle;
      return cBaseName == movieName;
    }).toList();
    
    // 3. Tìm tab name của channel đang mở
    final t1 = gtMatch?.group(2)?.trim();
    final t2 = gtMatch?.group(3)?.trim();
    String currentTabName = (t1 != null && t1.isNotEmpty) ? t1 : ((t2 != null && t2.isNotEmpty) ? t2 : 'Mặc định');
    
    // 4. Lọc ra allEpisodes trong cùng tab
    List<Channel> allEpisodes = [];
    for (var ep in movieEpisodes) {
      final epMatch = regex.firstMatch(ep.groupTitle);
      final epT1 = epMatch?.group(2)?.trim();
      final epT2 = epMatch?.group(3)?.trim();
      String epTabName = (epT1 != null && epT1.isNotEmpty) ? epT1 : ((epT2 != null && epT2.isNotEmpty) ? epT2 : 'Mặc định');
      if (epTabName == currentTabName) {
        allEpisodes.add(ep);
      }
    }

    // NẾU KHÔNG CÓ TẬP NÀO TRONG TAB HIỆN TẠI (Ví dụ: Tab Vietsub cũ đã bị xóa, chỉ còn Thuyết Minh)
    // CHÚNG TA LẤY TOÀN BỘ CÁC TẬP CỦA PHIM (movieEpisodes) ĐỂ KHÔNG BỊ MẤT NÚT CHỌN TẬP
    if (allEpisodes.isEmpty && movieEpisodes.isNotEmpty) {
      allEpisodes = movieEpisodes;
    }

    if (allEpisodes.isEmpty) {
      allEpisodes = [realChannel];
    }
    
    // 5. Tìm baseName của tập hiện tại
    String rawName = realChannel.name;
    if (rawName.toLowerCase().startsWith(movieName.toLowerCase())) {
      rawName = rawName.substring(movieName.length).trim();
      if (rawName.startsWith('-')) {
        rawName = rawName.substring(1).trim();
      }
    }
    final nameMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$').firstMatch(rawName);
    String baseName = nameMatch?.group(1)?.trim() ?? rawName;

    // 6. Tìm relatedServers (cùng baseName trong cùng tab)
    List<Channel> relatedServers = [];
    for (var ep in allEpisodes) {
      String epRaw = ep.name;
      if (epRaw.toLowerCase().startsWith(movieName.toLowerCase())) {
        epRaw = epRaw.substring(movieName.length).trim();
        if (epRaw.startsWith('-')) {
          epRaw = epRaw.substring(1).trim();
        }
      }
      final epMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$').firstMatch(epRaw);
      String epBase = epMatch?.group(1)?.trim() ?? epRaw;
      if (epBase == baseName) {
        relatedServers.add(ep);
      }
    }

    if (relatedServers.isEmpty) {
      relatedServers = [realChannel];
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PlayerScreen(
        channelId: realChannel.id,
        streamUrl: realChannel.streamUrl,
        allEpisodes: allEpisodes,
        relatedServers: relatedServers,
      )),
    ).then((_) {
      ref.read(historyProvider.notifier).refresh();
    });
  }

  void _navigateToDetail(MapEntry<String, List<Channel>> entry, [String? preferredServer]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => MovieDetailScreen(
        title: entry.key,
        episodes: entry.value,
        preferredServerKeyword: preferredServer,
      )),
    ).then((_) {
      ref.read(historyProvider.notifier).refresh();
    });
  }

  void _showMovieOptions(MapEntry<String, List<Channel>> entry) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(
              'Tùy chọn: ${entry.key}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.fast_forward, color: Colors.white),
              title: const Text('Cài đặt Bỏ qua giới thiệu', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _showSkipIntroConfig(entry.key);
              },
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.white),
              title: const Text('Cài đặt Bỏ qua quảng cáo', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _showSkipAdConfig(entry.key);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showSkipIntroConfig(String movieName) {
    final settings = ref.read(skipSettingsProvider.notifier).getSkipSettingsForMovie(movieName) ?? 
      MovieSkipSettings(movieId: movieName, movieName: movieName);
      
    final startCtrl = TextEditingController(text: settings.skipIntroStartSeconds.toString());
    final durationCtrl = TextEditingController(text: settings.skipIntroDurationSeconds.toString());
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Bỏ qua giới thiệu: $movieName', style: const TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: startCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Thời gian bắt đầu (giây)',
                labelStyle: TextStyle(color: Colors.white70),
                hintText: 'VD: 0',
                hintStyle: TextStyle(color: Colors.white30),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: durationCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Thời gian tua (giây)',
                labelStyle: TextStyle(color: Colors.white70),
                hintText: 'VD: 90',
                hintStyle: TextStyle(color: Colors.white30),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              settings.skipIntroStartSeconds = int.tryParse(startCtrl.text) ?? 0;
              settings.skipIntroDurationSeconds = int.tryParse(durationCtrl.text) ?? 0;
              ref.read(skipSettingsProvider.notifier).saveSkipSettings(settings);
              Navigator.pop(context);
              context.showToast('Đã lưu cài đặt Bỏ qua giới thiệu');
            },
            child: const Text('Lưu', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  void _showSkipAdConfig(String movieName) {
    final settings = ref.read(skipSettingsProvider.notifier).getSkipSettingsForMovie(movieName) ?? 
      MovieSkipSettings(movieId: movieName, movieName: movieName);
      
    final durationCtrl = TextEditingController(text: settings.skipAdDurationSeconds.toString());
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Bỏ qua quảng cáo: $movieName', style: const TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: durationCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Thời gian tua (giây)',
                labelStyle: TextStyle(color: Colors.white70),
                hintText: 'VD: 30',
                hintStyle: TextStyle(color: Colors.white30),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              settings.skipAdDurationSeconds = int.tryParse(durationCtrl.text) ?? 0;
              ref.read(skipSettingsProvider.notifier).saveSkipSettings(settings);
              Navigator.pop(context);
              context.showToast('Đã lưu cài đặt Bỏ qua quảng cáo');
            },
            child: const Text('Lưu', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );
  }

  void _navigateToCategory(String title, List<MapEntry<String, List<Channel>>> entries, [String? preferredServer]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CategoryScreen(
        title: title,
        entries: entries,
        preferredServerKeyword: preferredServer,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activePlaylist = ref.watch(activePlaylistProvider);
    if (activePlaylist == null) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent));
    }

    final categories = ref.watch(categorisedMoviesProvider);
    final phimMoi = categories['phimMoi']!.take(15).toList();
    final vietsub = categories['vietsub']!.take(15).toList();
    final thuyetMinh = categories['thuyetMinh']!.take(15).toList();
    final longTieng = categories['longTieng']!.take(15).toList();

    // Lịch sử xem
    final historyList = ref.watch(historyProvider);
    final continueWatching = historyList.where((h) => !h.isCompleted).map((h) {
      double? progress;
      if (h.durationSeconds > 0) {
        progress = h.positionSeconds / h.durationSeconds;
        if (progress > 1.0) progress = 1.0;
      }
      return Channel(
        id: h.channelId,
        name: h.channelName,
        logo: h.logo,
        groupLogo: '', 
        groupTitle: h.groupTitle,
        streamUrl: h.streamUrl, 
        playlistId: activePlaylist.id,
        sortOrder: 0,
        progress: progress,
      );
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('HS Stream', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.source_outlined),
            tooltip: 'Đổi nguồn phim',
            onPressed: _showSourceDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới nguồn phim',
            onPressed: () {
              if (activePlaylist != null) {
                context.showToast('Đang làm mới dữ liệu...', isInfo: true);
                ref.read(playlistRepositoryProvider).syncPlaylist(activePlaylist.url, name: activePlaylist.name).then((_) {
                  ref.invalidate(playlistsProvider);
                  ref.invalidate(activePlaylistProvider);
                  ref.invalidate(channelsProvider);
                  if (mounted) context.showToast('Làm mới thành công!');
                }).catchError((e) {
                  if (mounted) context.showToast('Lỗi tải phim: $e', isError: true);
                });
              } else {
                _loadInitialData();
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async {
          if (activePlaylist != null) {
            await ref.read(playlistRepositoryProvider).syncPlaylist(activePlaylist.url, name: activePlaylist.name);
            ref.invalidate(playlistsProvider);
            ref.invalidate(activePlaylistProvider);
            ref.invalidate(channelsProvider);
          } else {
            await _loadInitialData();
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            if (continueWatching.isNotEmpty)
              SliverToBoxAdapter(
                child: HorizontalMovieRow(
                  title: '▶ Xem Tiếp',
                  movies: continueWatching,
                  onMovieTap: _navigateToPlayer,
                  onMovieLongPress: (movie) {
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: AppColors.surface,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                      ),
                      builder: (context) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 16),
                            Text(
                              'Tùy chọn: ${movie.name}',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ListTile(
                              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              title: const Text('Xóa khỏi lịch sử xem', style: TextStyle(color: Colors.redAccent)),
                              onTap: () {
                                ref.read(historyProvider.notifier).deleteHistory(movie.id);
                                Navigator.pop(context);
                                context.showToast('Đã xóa khỏi lịch sử xem', isInfo: true);
                              },
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (phimMoi.isNotEmpty)
              SliverToBoxAdapter(
                child: HorizontalMovieRow(
                  title: '🔥 Phim Mới Cập Nhật',
                  entries: phimMoi,
                  onEntryTap: _navigateToDetail,
                  onEntryLongPress: _showMovieOptions,
                  onViewAll: () => _navigateToCategory('🔥 Phim Mới Cập Nhật', categories['phimMoi']!),
                  autofocus: true,
                ),
              ),
            if (vietsub.isNotEmpty)
              SliverToBoxAdapter(
                child: HorizontalMovieRow(
                  title: 'Vietsub / Phụ đề',
                  entries: vietsub,
                  onEntryTap: (e) => _navigateToDetail(e, 'vietsub'),
                  onEntryLongPress: _showMovieOptions,
                  onViewAll: () => _navigateToCategory('Vietsub / Phụ đề', categories['vietsub']!, 'vietsub'),
                ),
              ),
            if (thuyetMinh.isNotEmpty)
              SliverToBoxAdapter(
                child: HorizontalMovieRow(
                  title: '🎙️ Thuyết minh',
                  entries: thuyetMinh,
                  onEntryTap: (e) => _navigateToDetail(e, 'thuyết minh'),
                  onEntryLongPress: _showMovieOptions,
                  onViewAll: () => _navigateToCategory('🎙️ Thuyết minh', categories['thuyetMinh']!, 'thuyết minh'),
                ),
              ),
            if (longTieng.isNotEmpty)
              SliverToBoxAdapter(
                child: HorizontalMovieRow(
                  title: 'Lồng tiếng',
                  entries: longTieng,
                  onEntryTap: (e) => _navigateToDetail(e, 'lồng tiếng'),
                  onEntryLongPress: _showMovieOptions,
                  onViewAll: () => _navigateToCategory('Lồng tiếng', categories['longTieng']!, 'lồng tiếng'),
                ),
              ),
            if (phimMoi.isEmpty && vietsub.isEmpty && thuyetMinh.isEmpty && longTieng.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.movie_filter_outlined, size: 64, color: AppColors.textSecondary),
                      const SizedBox(height: 16),
                      const Text('Chưa có dữ liệu phim', style: TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadInitialData,
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
                        child: const Text('Tải lại nguồn phim'),
                      )
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

