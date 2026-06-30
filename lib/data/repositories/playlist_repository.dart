import 'package:uuid/uuid.dart';
import '../../core/utils/m3u_parser.dart';
import '../../core/utils/string_utils.dart';
import '../datasources/hive_local_datasource.dart';
import '../datasources/m3u_remote_datasource.dart';
import '../models/channel.dart';
import '../models/playlist.dart';
import '../models/app_settings.dart';

class PlaylistRepository {
  final HiveLocalDataSource localDS;
  final M3uRemoteDataSource remoteDS;

  PlaylistRepository({required this.localDS, required this.remoteDS});

  Future<void> syncPlaylist(String url, {String name = 'Danh sách phát'}) async {
    // Check if playlist exists by URL
    Playlist? playlist;
    try {
      playlist = localDS.getPlaylists().firstWhere((p) => p.url == url);
    } catch (e) {
      final isFirst = localDS.getPlaylists().isEmpty;
      playlist = Playlist(
        id: const Uuid().v4(),
        name: name,
        url: url,
        addedAt: DateTime.now(),
        updatedAt: DateTime.now(),
        isActive: isFirst,
      );
      await localDS.savePlaylist(playlist);
    }

    // Tải M3U mới từ mạng
    final content = await remoteDS.fetchM3uContent(url);
    
    // Parse
    final channels = M3uParser.parse(content, playlist.id);

    // Xóa kênh cũ của playlist này và lưu kênh mới (để tránh rác)
    await localDS.clearChannelsByPlaylist(playlist.id);
    await localDS.saveChannels(channels);

    // Cập nhật thời gian
    playlist.updatedAt = DateTime.now();
    await localDS.savePlaylist(playlist);
  }

  Future<void> removePlaylist(String id) async {
    await localDS.deletePlaylist(id);
    final playlists = localDS.getPlaylists();
    if (playlists.isNotEmpty) {
       final hasActive = playlists.any((p) => p.isActive);
       if (!hasActive) {
          await setActivePlaylist(playlists.first.id);
       }
    }
  }

  Future<void> setActivePlaylist(String id) async {
    final playlists = localDS.getPlaylists();
    for (var p in playlists) {
      if (p.id == id && !p.isActive) {
        p.isActive = true;
        await localDS.savePlaylist(p);
      } else if (p.id != id && p.isActive) {
        p.isActive = false;
        await localDS.savePlaylist(p);
      }
    }
  }

  List<Playlist> getPlaylists() {
    return localDS.getPlaylists();
  }

  Playlist? getActivePlaylist() {
    try {
      return localDS.getPlaylists().firstWhere((p) => p.isActive);
    } catch (e) {
      final playlists = localDS.getPlaylists();
      return playlists.isNotEmpty ? playlists.first : null;
    }
  }

  List<Channel> getChannels(String playlistId) {
    return localDS.getChannelsByPlaylist(playlistId);
  }

  List<Channel> getAllChannels() {
    return localDS.getAllChannels();
  }

  List<Channel> searchChannels(String query, {String? playlistId}) {
    final channels = playlistId != null 
        ? localDS.getChannelsByPlaylist(playlistId)
        : localDS.getAllChannels();
        
    final lowerQuery = StringUtils.removeDiacritics(query.toLowerCase());
    return channels.where((c) {
      final nameStr = StringUtils.removeDiacritics(c.name.toLowerCase());
      final groupStr = StringUtils.removeDiacritics(c.groupTitle.toLowerCase());
      return nameStr.contains(lowerQuery) || groupStr.contains(lowerQuery);
    }).toList();
  }

  AppSettings getSettings() => localDS.getSettings();
  
  Future<void> saveSettings(AppSettings settings) => localDS.saveSettings(settings);
}
