import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/datasources/hive_local_datasource.dart';
import '../data/datasources/m3u_remote_datasource.dart';
import '../data/datasources/firebase_datasource.dart';
import '../data/repositories/playlist_repository.dart';
import '../data/models/playlist.dart';
import '../data/models/channel.dart';
import '../data/models/watch_history.dart';
import '../data/models/app_settings.dart';
import '../data/models/movie_skip_settings.dart';
import 'auth_provider.dart';
import '../main.dart';

// --- DEBUG HELPER ---
void showGlobalDebug(String message) {
  print('DEBUG: $message');
}

// --- DATA SOURCES ---
final localDataSourceProvider = Provider((ref) => HiveLocalDataSource());
final remoteDataSourceProvider = Provider((ref) => M3uRemoteDataSource());
final firebaseDataSourceProvider = Provider((ref) => FirebaseDatasource());

// --- REPOSITORIES ---
final playlistRepositoryProvider = Provider((ref) {
  return PlaylistRepository(
    localDS: ref.watch(localDataSourceProvider),
    remoteDS: ref.watch(remoteDataSourceProvider),
  );
});

// --- SETTINGS STATE ---
class SettingsNotifier extends StateNotifier<AppSettings> {
  final PlaylistRepository _repo;
  SettingsNotifier(this._repo) : super(_repo.getSettings());

  Future<void> updateAutoRefreshInterval(int interval) async {
    state.autoRefreshInterval = interval;
    await _repo.saveSettings(state);
    state = _clone(state);
  }

  Future<void> updateSeekStepSeconds(int seconds) async {
    state.seekStepSeconds = seconds;
    await _repo.saveSettings(state);
    state = _clone(state);
  }

  Future<void> updateShowClock(bool show) async {
    state.showClockInPlayer = show;
    await _repo.saveSettings(state);
    state = _clone(state);
  }

  Future<void> updateVideoFitMode(String mode) async {
    state.videoFitMode = mode;
    await _repo.saveSettings(state);
    state = _clone(state);
  }

  Future<void> updateLowPerfMode(bool enabled) async {
    state.lowPerformanceMode = enabled;
    await _repo.saveSettings(state);
    state = _clone(state);
  }

  AppSettings _clone(AppSettings s) {
    return AppSettings(
      playerType: s.playerType,
      autoRefreshInterval: s.autoRefreshInterval,
      seekStepSeconds: s.seekStepSeconds,
      showClockInPlayer: s.showClockInPlayer,
      videoFitMode: s.videoFitMode,
      lowPerformanceMode: s.lowPerformanceMode,
    );
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(ref.watch(playlistRepositoryProvider));
});

// --- PLAYLIST STATE ---
final playlistsProvider = StateProvider<List<Playlist>>((ref) {
  return ref.watch(playlistRepositoryProvider).getPlaylists();
});

final activePlaylistProvider = Provider<Playlist?>((ref) {
  ref.watch(playlistsProvider); // trigger rebuild when playlists change
  return ref.watch(playlistRepositoryProvider).getActivePlaylist();
});

// --- CHANNELS STATE ---
final channelsProvider = Provider<List<Channel>>((ref) {
  final activePlaylist = ref.watch(activePlaylistProvider);
  if (activePlaylist == null) return [];
  return ref.watch(playlistRepositoryProvider).getChannels(activePlaylist.id);
});

Map<String, List<MapEntry<String, List<Channel>>>> _computeCategories(List<Channel> channels) {
  final map = <String, List<Channel>>{};
  
  final regex = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false);

  for (var c in channels) {
    String groupTitle = c.groupTitle;
    final match = regex.firstMatch(groupTitle);
    String baseName = match?.group(1)?.trim() ?? groupTitle;
    if (baseName.isEmpty) baseName = groupTitle;

    if (!map.containsKey(baseName)) {
      map[baseName] = [];
    }
    map[baseName]!.add(c);
  }

  final vietsubList = <MapEntry<String, List<Channel>>>[];
  final thuyetMinhList = <MapEntry<String, List<Channel>>>[];
  final longTiengList = <MapEntry<String, List<Channel>>>[];
  final phimMoiList = <MapEntry<String, List<Channel>>>[];

  for (var entry in map.entries) {
    final episodes = entry.value;
    
    bool hasVietsub = false;
    bool hasThuyetMinh = false;
    bool hasLongTieng = false;
    
    final seenServers = <String>{};
    for (var ep in episodes) {
      final titleLower = ep.groupTitle.toLowerCase();
      if (!hasVietsub && (titleLower.contains('vietsub') || titleLower.contains('thuyết minh') || titleLower.contains('lồng tiếng') || titleLower.contains('phụ đề') || titleLower.contains('sub'))) {
         if (titleLower.contains('vietsub') || titleLower.contains('phụ đề') || titleLower.contains('sub')) hasVietsub = true;
         if (titleLower.contains('thuyết minh')) hasThuyetMinh = true;
         if (titleLower.contains('lồng tiếng')) hasLongTieng = true;
      }
      seenServers.add(ep.groupTitle);
    }
    int serverCount = seenServers.length;
    
    if (serverCount <= 1 && !hasLongTieng && !hasThuyetMinh && !hasVietsub) {
      phimMoiList.add(entry);
    } else if (serverCount <= 1) {
      phimMoiList.add(entry);
    } else {
      if (hasVietsub) vietsubList.add(entry);
      if (hasThuyetMinh) thuyetMinhList.add(entry);
      if (hasLongTieng) longTiengList.add(entry);
    }
  }

  return {
    'vietsub': vietsubList,
    'thuyetMinh': thuyetMinhList,
    'longTieng': longTiengList,
    'phimMoi': phimMoiList,
  };
}

final categorisedMoviesProvider = Provider<Map<String, List<MapEntry<String, List<Channel>>>>>((ref) {
  final channels = ref.watch(channelsProvider);
  if (channels.isEmpty) {
    return {
      'vietsub': [],
      'thuyetMinh': [],
      'longTieng': [],
      'phimMoi': [],
    };
  }
  return _computeCategories(channels);
});

// Pagination State
final pagePhimMoiProvider = StateProvider<int>((ref) => 0);
final pageLongTiengProvider = StateProvider<int>((ref) => 0);
final pageThuyetMinhProvider = StateProvider<int>((ref) => 0);
final pageVietsubProvider = StateProvider<int>((ref) => 0);

const pageSize = 14;

// Phim Mới
final paginatedPhimMoiProvider = Provider<List<MapEntry<String, List<Channel>>>>((ref) {
  final list = ref.watch(categorisedMoviesProvider)['phimMoi']!;
  final page = ref.watch(pagePhimMoiProvider);
  final start = page * pageSize;
  if (start >= list.length) return [];
  return list.sublist(start, (start + pageSize > list.length) ? list.length : start + pageSize);
});
final totalPagesPhimMoiProvider = Provider<int>((ref) => (ref.watch(categorisedMoviesProvider)['phimMoi']!.length / pageSize).ceil());

// Lồng Tiếng
final paginatedLongTiengProvider = Provider<List<MapEntry<String, List<Channel>>>>((ref) {
  final list = ref.watch(categorisedMoviesProvider)['longTieng']!;
  final page = ref.watch(pageLongTiengProvider);
  final start = page * pageSize;
  if (start >= list.length) return [];
  return list.sublist(start, (start + pageSize > list.length) ? list.length : start + pageSize);
});
final totalPagesLongTiengProvider = Provider<int>((ref) => (ref.watch(categorisedMoviesProvider)['longTieng']!.length / pageSize).ceil());

// Thuyết Minh
final paginatedThuyetMinhProvider = Provider<List<MapEntry<String, List<Channel>>>>((ref) {
  final list = ref.watch(categorisedMoviesProvider)['thuyetMinh']!;
  final page = ref.watch(pageThuyetMinhProvider);
  final start = page * pageSize;
  if (start >= list.length) return [];
  return list.sublist(start, (start + pageSize > list.length) ? list.length : start + pageSize);
});
final totalPagesThuyetMinhProvider = Provider<int>((ref) => (ref.watch(categorisedMoviesProvider)['thuyetMinh']!.length / pageSize).ceil());

// Vietsub
final paginatedVietsubProvider = Provider<List<MapEntry<String, List<Channel>>>>((ref) {
  final list = ref.watch(categorisedMoviesProvider)['vietsub']!;
  final page = ref.watch(pageVietsubProvider);
  final start = page * pageSize;
  if (start >= list.length) return [];
  return list.sublist(start, (start + pageSize > list.length) ? list.length : start + pageSize);
});
final totalPagesVietsubProvider = Provider<int>((ref) => (ref.watch(categorisedMoviesProvider)['vietsub']!.length / pageSize).ceil());

// --- SEARCH STATE ---
final searchQueryProvider = StateProvider<String>((ref) => '');
final searchAllSourcesProvider = StateProvider<bool>((ref) => false);

final RegExp _searchRegex = RegExp(r'^(.*?)(?:\s*(?:\((.*)\)|\[(.*)\]))?$');

final searchResultsProvider = Provider<Map<String, List<Channel>>>((ref) {
  final query = ref.watch(searchQueryProvider);
  final searchAll = ref.watch(searchAllSourcesProvider);
  final activePlaylist = ref.watch(activePlaylistProvider);
  final repo = ref.watch(playlistRepositoryProvider);

  if (query.isEmpty) return {};

  final channels = searchAll 
    ? repo.searchChannels(query) 
    : repo.searchChannels(query, playlistId: activePlaylist?.id);

  final map = <String, List<Channel>>{};
  
  for (var c in channels) {
    String groupTitle = c.groupTitle;
    final match = _searchRegex.firstMatch(groupTitle);
    String baseName = match?.group(1)?.trim() ?? groupTitle;
    if (baseName.isEmpty) baseName = groupTitle;

    if (!map.containsKey(baseName)) {
      map[baseName] = [];
    }
    map[baseName]!.add(c);
  }
  return map;
});

// --- HISTORY STATE ---
final historyProvider = StateNotifierProvider<HistoryNotifier, List<WatchHistory>>((ref) {
  final notifier = HistoryNotifier(
    ref.watch(localDataSourceProvider),
    ref.watch(firebaseDataSourceProvider),
    ref,
  );
  
  ref.listen<String?>(effectiveUidProvider, (previous, next) {
    if (next != null) {
      notifier.syncWithCloud();
    }
  });
  
  // Sync ngay lần đầu nếu đã đăng nhập
  if (ref.read(effectiveUidProvider) != null) {
    Future.microtask(() => notifier.syncWithCloud());
  }

  return notifier;
});

class HistoryNotifier extends StateNotifier<List<WatchHistory>> {
  final HiveLocalDataSource _ds;
  final FirebaseDatasource _fbDs;
  final Ref _ref;

  HistoryNotifier(this._ds, this._fbDs, this._ref) : super(_ds.getHistory());

  void addOrUpdateHistory(WatchHistory history) async {
    await _ds.saveHistory(history);
    state = _ds.getHistory();
    _triggerCloudSync();
  }

  Future<void> addOrUpdateHistorySilent(WatchHistory history) async {
    await _ds.saveHistory(history);
    state = _ds.getHistory();
    // Để tránh gửi quá nhiều request lên Firebase khi đang xem, chỉ sync local.
    // Việc sync Firebase sẽ được gọi khi thoát Player (bằng hàm refresh)
  }

  Future<void> deleteHistory(String channelId) async {
    // Lấy thông tin history trước khi xóa local
    final history = _ds.getHistoryByChannelId(channelId);
    
    // Xóa Local
    await _ds.deleteHistory(channelId);
    state = _ds.getHistory();
    
    // Xóa Cloud
    String? uid = _ref.read(effectiveUidProvider);
    if (uid == null) {
      uid = _ref.read(firebaseAuthProvider).currentUser?.uid ?? _ref.read(linkedUidProvider);
    }
    if (uid != null) {
      if (history != null && history.groupTitle.isNotEmpty) {
        await _fbDs.deleteHistoryFromCloudByGroupTitle(uid, history.groupTitle);
      } else {
        await _fbDs.deleteHistoryFromCloud(uid, channelId);
      }
    }
  }

  void refresh() {
    state = _ds.getHistory();
    showGlobalDebug("Refresh: Kéo từ Local Hive được ${state.length} phim để chuẩn bị đẩy Cloud");
    _triggerCloudSync();
  }

  WatchHistory? getHistoryForChannel(String channelId) {
    return _ds.getHistoryByChannelId(channelId);
  }

  Future<int> syncWithCloud() async {
    String? uid = _ref.read(effectiveUidProvider);
    if (uid == null) {
      final fbUser = _ref.read(firebaseAuthProvider).currentUser;
      uid = fbUser?.uid ?? _ref.read(linkedUidProvider);
    }
    if (uid == null) return 0;

    try {
      // 1. Kéo dữ liệu từ Cloud về
      final cloudHistory = await _fbDs.fetchHistoryFromCloud(uid);
      
      // 2. Merge local và cloud (ưu tiên bản nào có watchedAt mới hơn)
      final localHistoryMap = {for (var h in _ds.getHistory()) h.channelId: h};
      
      for (var cloudH in cloudHistory) {
        final localH = localHistoryMap[cloudH.channelId];
        if (localH == null || cloudH.watchedAt.isAfter(localH.watchedAt)) {
          // Cloud mới hơn hoặc chưa có ở Local -> Lưu vào Local
          await _ds.saveHistory(cloudH);
          localHistoryMap[cloudH.channelId] = cloudH;
        }
      }
      
      // 3. Đẩy local (sau khi merge) lên Cloud
      final mergedLocalList = localHistoryMap.values.toList();
      await _fbDs.syncHistoryToCloud(uid, mergedLocalList);
      
      // 4. Cập nhật UI
      state = _ds.getHistory();
      print("Đồng bộ thành công ${cloudHistory.length} phim từ Cloud");
      return cloudHistory.length;
    } catch (e) {
      print("Lỗi đồng bộ Cloud: $e");
      rethrow;
    }
  }

  void _triggerCloudSync() {
    String? uid = _ref.read(effectiveUidProvider);
    if (uid == null) {
      uid = _ref.read(firebaseAuthProvider).currentUser?.uid ?? _ref.read(linkedUidProvider);
    }
    if (uid != null) {
      showGlobalDebug("Trigger Sync UID: $uid - Tống lên Cloud ${state.length} phim");
      _fbDs.syncHistoryToCloud(uid, state).then((_) {
         showGlobalDebug("Đã đẩy xong ${state.length} phim lên Cloud thành công!");
      }).catchError((e) {
         showGlobalDebug("Lỗi đẩy Cloud: $e");
      });
    } else {
      showGlobalDebug("Lỗi: Không tìm thấy UID để đẩy lên Cloud");
    }
  }
}

// --- SKIP SETTINGS STATE ---
class SkipSettingsNotifier extends StateNotifier<List<MovieSkipSettings>> {
  final HiveLocalDataSource _ds;
  final FirebaseDatasource _fbDs;
  final Ref _ref;

  SkipSettingsNotifier(this._ds, this._fbDs, this._ref) : super(_ds.getAllSkipSettings());

  void refresh() {
    state = _ds.getAllSkipSettings();
  }

  MovieSkipSettings? getSkipSettingsForMovie(String movieId) {
    return _ds.getSkipSettings(movieId);
  }

  Future<void> saveSkipSettings(MovieSkipSettings settings) async {
    // Lưu local
    await _ds.saveSkipSettings(settings);
    state = _ds.getAllSkipSettings();

    // Lưu cloud
    String? uid = _ref.read(effectiveUidProvider);
    if (uid == null) {
      uid = _ref.read(firebaseAuthProvider).currentUser?.uid ?? _ref.read(linkedUidProvider);
    }
    if (uid != null) {
      await _fbDs.saveSkipSettingToCloud(uid, settings);
    }
  }

  Future<void> deleteSkipSettings(String movieId) async {
    // Xóa local
    await _ds.deleteSkipSettings(movieId);
    state = _ds.getAllSkipSettings();

    // Xóa cloud
    String? uid = _ref.read(effectiveUidProvider);
    if (uid == null) {
      uid = _ref.read(firebaseAuthProvider).currentUser?.uid ?? _ref.read(linkedUidProvider);
    }
    if (uid != null) {
      await _fbDs.deleteSkipSettingFromCloud(uid, movieId);
    }
  }

  Future<void> syncWithCloud(String uid) async {
    try {
      final cloudSettings = await _fbDs.fetchSkipSettingsFromCloud(uid);
      final localSettings = _ds.getAllSkipSettings();

      if (cloudSettings.isNotEmpty && localSettings.isEmpty) {
        for (var s in cloudSettings) {
          await _ds.saveSkipSettings(s);
        }
      } else if (localSettings.isNotEmpty && cloudSettings.isEmpty) {
        await _fbDs.syncSkipSettingsToCloud(uid, localSettings);
      } else if (localSettings.isNotEmpty && cloudSettings.isNotEmpty) {
        // Merge cloud to local for simplicity
        for (var s in cloudSettings) {
          await _ds.saveSkipSettings(s);
        }
      }
      state = _ds.getAllSkipSettings();
    } catch (e) {
      print('syncSkipSettings error: $e');
    }
  }
}

final skipSettingsProvider = StateNotifierProvider<SkipSettingsNotifier, List<MovieSkipSettings>>((ref) {
  final notifier = SkipSettingsNotifier(
    ref.watch(localDataSourceProvider),
    ref.watch(firebaseDataSourceProvider),
    ref,
  );

  ref.listen<String?>(effectiveUidProvider, (previous, next) {
    if (next != null) {
      notifier.syncWithCloud(next);
    }
  });

  if (ref.read(effectiveUidProvider) != null) {
    Future.microtask(() => notifier.syncWithCloud(ref.read(effectiveUidProvider)!));
  }

  return notifier;
});
