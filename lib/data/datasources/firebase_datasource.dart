import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/watch_history.dart';
import '../models/app_settings.dart';
import '../models/movie_skip_settings.dart';

class FirebaseDatasource {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _getMovieKey(String groupTitle) {
    final gtMatch = RegExp(r'^(.*?)(?:\s*(?:\((.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\)|\[(.*?(?:vietsub|thuyết minh|lồng tiếng|phụ đề|sub).*?)\]))?$', caseSensitive: false).firstMatch(groupTitle);
    return gtMatch?.group(1)?.trim() ?? groupTitle;
  }

  // --- WATCH HISTORY SYNC ---

  Future<void> syncHistoryToCloud(String uid, List<WatchHistory> localHistory) async {
    try {
      if (localHistory.isEmpty) return;

      // Dùng REST API thay vì SDK
      final url = Uri.parse('$_firestoreRestUrl:commit');
      
      final writes = [];
      for (var history in localHistory) {
        final key = _getMovieKey(history.groupTitle);
        final safeDocId = key.replaceAll('/', '_').replaceAll('\\', '_');
        final docPath = 'projects/$_projectId/databases/(default)/documents/users/$uid/watch_history/$safeDocId';
        
        writes.add({
          'update': {
            'name': docPath,
            'fields': {
              'channelId': {'stringValue': history.channelId},
              'channelName': {'stringValue': history.channelName},
              'groupTitle': {'stringValue': history.groupTitle},
              'logo': {'stringValue': history.logo},
              'watchedAt': {'integerValue': history.watchedAt.millisecondsSinceEpoch},
              'positionSeconds': {'integerValue': history.positionSeconds},
              'durationSeconds': {'integerValue': history.durationSeconds},
              'isCompleted': {'booleanValue': history.isCompleted},
              'streamUrl': {'stringValue': history.streamUrl},
            }
          }
        });
      }

      final body = jsonEncode({
        'writes': writes
      });

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw Exception('REST API Commit Error: ${response.statusCode}');
      }
      
      print('Firebase REST: Đẩy ${localHistory.length} phim lên Cloud UID: $uid');
    } catch (e) {
      print('syncHistoryToCloud REST error: $e');
      // Dự phòng SDK nếu có lỗi
      try {
        final batch = _firestore.batch();
        final collection = _firestore.collection('users').doc(uid).collection('watch_history');
        for (var history in localHistory) {
          final key = _getMovieKey(history.groupTitle);
          final safeDocId = key.replaceAll('/', '_').replaceAll('\\', '_');
          final docRef = collection.doc(safeDocId);
          batch.set(docRef, history.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
        print('Firebase SDK: Đẩy ${localHistory.length} phim lên Cloud UID: $uid');
      } catch (sdkError) {
        rethrow;
      }
    }
  }

  Future<void> deleteHistoryFromCloud(String uid, String channelId) async {
    try {
      await _firestore.collection('users').doc(uid).collection('watch_history').doc(channelId).delete();
      print('Firebase: Đã xóa phim $channelId khỏi Cloud UID: $uid');
    } catch (e) {
      print('deleteHistoryFromCloud error: $e');
      rethrow;
    }
  }

  Future<void> deleteHistoryFromCloudByGroupTitle(String uid, String groupTitle) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('watch_history')
          .where('groupTitle', isEqualTo: groupTitle)
          .get();
      
      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      print('Firebase: Đã xóa ${snapshot.docs.length} tập phim của $groupTitle khỏi Cloud UID: $uid');
    } catch (e) {
      print('deleteHistoryFromCloudByGroupTitle error: $e');
      rethrow;
    }
  }

  Future<List<WatchHistory>> fetchHistoryFromCloud(String uid) async {
    try {
      final url = Uri.parse('$_firestoreRestUrl/users/$uid/watch_history');
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      
      final List<WatchHistory> list = [];
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['documents'] != null) {
          for (var doc in data['documents']) {
            try {
              final fields = doc['fields'] as Map<String, dynamic>;
              
              int watchedAtMs = 0;
              if (fields['watchedAt']?['integerValue'] != null) {
                watchedAtMs = int.parse(fields['watchedAt']['integerValue'].toString());
              }

              list.add(WatchHistory(
                channelId: fields['channelId']?['stringValue'] ?? doc['name'].split('/').last,
                channelName: fields['channelName']?['stringValue'] ?? '',
                groupTitle: fields['groupTitle']?['stringValue'] ?? '',
                logo: fields['logo']?['stringValue'] ?? '',
                watchedAt: DateTime.fromMillisecondsSinceEpoch(watchedAtMs),
                positionSeconds: int.tryParse(fields['positionSeconds']?['integerValue']?.toString() ?? '0') ?? 0,
                durationSeconds: int.tryParse(fields['durationSeconds']?['integerValue']?.toString() ?? '0') ?? 0,
                isCompleted: fields['isCompleted']?['booleanValue'] == true,
                streamUrl: fields['streamUrl']?['stringValue'] ?? '',
              ));
            } catch (e) {
              print('Parse error for doc REST: $e');
            }
          }
        }
      }
      return list;
    } catch (e) {
      print('Fetch history REST error: $e');
      // Thử dùng SDK dự phòng nếu REST lỗi
      try {
        final snapshot = await _firestore.collection('users').doc(uid).collection('watch_history').get();
        final List<WatchHistory> list = [];
        for (var doc in snapshot.docs) {
          try {
            final map = doc.data();
            int watchedAtMs = 0;
            if (map['watchedAt'] is int) {
              watchedAtMs = map['watchedAt'];
            } else if (map['watchedAt'] != null) {
              watchedAtMs = (map['watchedAt'] as dynamic).millisecondsSinceEpoch ?? 0;
            }
            list.add(WatchHistory(
              channelId: map['channelId']?.toString() ?? doc.id,
              channelName: map['channelName']?.toString() ?? '',
              groupTitle: map['groupTitle']?.toString() ?? '',
              logo: map['logo']?.toString() ?? '',
              watchedAt: DateTime.fromMillisecondsSinceEpoch(watchedAtMs),
              positionSeconds: map['positionSeconds']?.toInt() ?? 0,
              durationSeconds: map['durationSeconds']?.toInt() ?? 0,
              isCompleted: map['isCompleted'] == true,
              streamUrl: map['streamUrl']?.toString() ?? '',
            ));
          } catch (e) {
            print('Parse error for doc SDK: $e');
          }
        }
        return list;
      } catch (sdkError) {
        rethrow;
      }
    }
  }

  // --- SKIP SETTINGS SYNC ---

  Future<void> syncSkipSettingsToCloud(String uid, List<MovieSkipSettings> localSettings) async {
    try {
      final batch = _firestore.batch();
      final collection = _firestore.collection('users').doc(uid).collection('skip_settings');

      for (var setting in localSettings) {
        final safeDocId = setting.movieId.replaceAll('/', '_').replaceAll('\\', '_');
        final docRef = collection.doc(safeDocId);
        batch.set(docRef, setting.toMap(), SetOptions(merge: true));
      }
      await batch.commit();
      print('Firebase: Đẩy ${localSettings.length} skip settings lên Cloud UID: $uid');
    } catch (e) {
      print('syncSkipSettingsToCloud error: $e');
      rethrow;
    }
  }

  Future<List<MovieSkipSettings>> fetchSkipSettingsFromCloud(String uid) async {
    try {
      final snapshot = await _firestore.collection('users').doc(uid).collection('skip_settings').get();
      final List<MovieSkipSettings> list = [];
      for (var doc in snapshot.docs) {
        try {
          final map = doc.data();
          list.add(MovieSkipSettings.fromMap(map));
        } catch (e) {
          print('Parse skip setting error for doc ${doc.id}: $e');
        }
      }
      return list;
    } catch (e) {
      print('Fetch skip settings error: $e');
      rethrow;
    }
  }

  Future<void> saveSkipSettingToCloud(String uid, MovieSkipSettings setting) async {
    try {
      final safeDocId = setting.movieId.replaceAll('/', '_').replaceAll('\\', '_');
      await _firestore.collection('users').doc(uid).collection('skip_settings').doc(safeDocId).set(setting.toMap(), SetOptions(merge: true));
    } catch (e) {
      print('saveSkipSettingToCloud error: $e');
      rethrow;
    }
  }

  Future<void> deleteSkipSettingFromCloud(String uid, String movieId) async {
    try {
      final safeDocId = movieId.replaceAll('/', '_').replaceAll('\\', '_');
      await _firestore.collection('users').doc(uid).collection('skip_settings').doc(safeDocId).delete();
    } catch (e) {
      print('deleteSkipSettingFromCloud error: $e');
      rethrow;
    }
  }

  // --- TV PAIRING ---
  
  static const String _projectId = 'hs-stream';
  static const String _firestoreRestUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents';

  String _generatePairingCode() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString(); // 6 digits
  }

  Future<String> createPairingCode(String deviceName) async {
    final code = _generatePairingCode();
    
    // Sử dụng REST API thay vì SDK để tránh lỗi gRPC/GMS trên máy chiếu
    final url = Uri.parse('$_firestoreRestUrl/pairing_codes?documentId=$code');
    final body = jsonEncode({
      'fields': {
        'status': {'stringValue': 'pending'},
        'deviceName': {'stringValue': deviceName},
        'createdAt': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
        'uid': {'nullValue': null},
        'email': {'nullValue': null},
        'displayName': {'nullValue': null},
      }
    });

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return code;
      } else {
        print('REST API Error: ${response.body}');
        throw Exception('Lỗi tạo mã: ${response.statusCode}');
      }
    } catch (e) {
      print('REST API Exception: $e');
      rethrow;
    }
  }

  // Polling bằng REST API (do SDK stream có thể bị kẹt trên TV)
  Stream<Map<String, dynamic>?> listenToPairingCodeRest(String code) async* {
    final url = Uri.parse('$_firestoreRestUrl/pairing_codes/$code');
    while (true) {
      await Future.delayed(const Duration(seconds: 3));
      try {
        final response = await http.get(url).timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['fields'] != null) {
            final fields = data['fields'];
            final status = fields['status']?['stringValue'];
            final uid = fields['uid']?['stringValue'];
            yield {
              'status': status,
              'uid': uid,
            };
            if (status == 'linked') {
              break;
            }
          }
        } else if (response.statusCode == 404) {
          yield null; // Bị xóa
          break;
        }
      } catch (e) {
        print('Polling error: $e');
      }
    }
  }

  // Fallback SDK stream cho các trường hợp khác
  Stream<DocumentSnapshot> listenToPairingCode(String code) {
    return _firestore.collection('pairing_codes').doc(code).snapshots();
  }

  Future<bool> linkDeviceWithCode(String code, String uid, String email, String displayName) async {
    final docRef = _firestore.collection('pairing_codes').doc(code);
    final doc = await docRef.get();
    
    if (!doc.exists) return false;
    
    final data = doc.data() as Map<String, dynamic>;
    if (data['status'] != 'pending') return false;
    
    await docRef.update({
      'status': 'linked',
      'uid': uid,
      'email': email,
      'displayName': displayName,
    });
    return true;
  }
}
