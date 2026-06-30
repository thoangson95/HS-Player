import 'package:hive_flutter/hive_flutter.dart';
import '../models/channel.dart';
import '../models/playlist.dart';
import '../models/watch_history.dart';
import '../models/app_settings.dart';
import '../models/movie_skip_settings.dart';

class HiveLocalDataSource {
  final Box<Playlist> playlistBox = Hive.box<Playlist>('playlists');
  final Box<Channel> channelBox = Hive.box<Channel>('channels');
  final Box<WatchHistory> historyBox = Hive.box<WatchHistory>('watch_history');
  final Box<AppSettings> settingsBox = Hive.box<AppSettings>('app_settings');
  final Box<MovieSkipSettings> skipSettingsBox = Hive.box<MovieSkipSettings>('skip_settings');

  // --- SETTINGS ---
  AppSettings getSettings() {
    return settingsBox.get('settings') ?? AppSettings();
  }

  Future<void> saveSettings(AppSettings settings) async {
    await settingsBox.put('settings', settings);
  }


  // --- PLAYLIST ---
  List<Playlist> getPlaylists() => playlistBox.values.toList();
  
  Future<void> savePlaylist(Playlist playlist) async {
    await playlistBox.put(playlist.id, playlist);
  }

  Future<void> deletePlaylist(String playlistId) async {
    await playlistBox.delete(playlistId);
    await clearChannelsByPlaylist(playlistId);
  }

  // --- CHANNEL ---
  List<Channel> getChannelsByPlaylist(String playlistId) {
    return channelBox.values.where((c) => c.playlistId == playlistId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  List<Channel> getAllChannels() {
    return channelBox.values.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
  
  Future<void> saveChannels(List<Channel> channels) async {
    final Map<String, Channel> channelMap = {
      for (var c in channels) c.id: c
    };
    await channelBox.putAll(channelMap);
  }

  Future<void> clearChannelsByPlaylist(String playlistId) async {
    final keysToDelete = channelBox.values
        .where((c) => c.playlistId == playlistId)
        .map((c) => c.id)
        .toList();
    await channelBox.deleteAll(keysToDelete);
  }

  // --- WATCH HISTORY & RESUME ---
  String _getMovieKey(String groupTitle) {
    final gtMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(groupTitle);
    return gtMatch?.group(1)?.trim() ?? groupTitle;
  }

  List<WatchHistory> getHistory() {
    return historyBox.values.toList()
      ..sort((a, b) => b.watchedAt.compareTo(a.watchedAt));
  }

  WatchHistory? getHistoryByChannelId(String channelId) {
    try {
      return historyBox.values.firstWhere((h) => h.channelId == channelId);
    } catch (e) {
      return null;
    }
  }

  Future<void> saveHistory(WatchHistory history) async {
    final key = _getMovieKey(history.groupTitle);
    
    // Clean up old episode records for this movie to avoid duplicates in the UI
    final existingOldRecords = historyBox.values
        .where((h) => _getMovieKey(h.groupTitle) == key || h.channelId == history.channelId)
        .toList();
    
    for (var record in existingOldRecords) {
      // Find the actual key used in Hive to delete it
      final actualKey = historyBox.keys.firstWhere((k) => historyBox.get(k) == record, orElse: () => null);
      if (actualKey != null) {
        await historyBox.delete(actualKey);
      }
    }
    
    await historyBox.put(key, history);
  }

  Future<void> deleteHistory(String channelId) async {
    // Find the history by channelId to get its groupTitle
    final h = getHistoryByChannelId(channelId);
    if (h != null) {
      final key = _getMovieKey(h.groupTitle);
      await historyBox.delete(key);
      await historyBox.delete(channelId); // In case it was saved with old format
    } else {
      await historyBox.delete(channelId);
    }
  }

  // --- SKIP SETTINGS ---
  List<MovieSkipSettings> getAllSkipSettings() {
    return skipSettingsBox.values.toList();
  }

  MovieSkipSettings? getSkipSettings(String movieId) {
    return skipSettingsBox.get(movieId);
  }

  Future<void> saveSkipSettings(MovieSkipSettings settings) async {
    await skipSettingsBox.put(settings.movieId, settings);
  }

  Future<void> deleteSkipSettings(String movieId) async {
    await skipSettingsBox.delete(movieId);
  }
}
