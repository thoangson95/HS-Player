import 'package:dio/dio.dart';

class M3uRemoteDataSource {
  final Dio _dio;

  M3uRemoteDataSource() : _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
    headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/114.0.0.0 Safari/537.36',
    }
  ));

  Future<String> fetchM3uContent(String url) async {
    try {
      final uri = Uri.parse(url);
      final cacheBusterUri = uri.replace(queryParameters: {
        ...uri.queryParameters,
        '_t': DateTime.now().millisecondsSinceEpoch.toString(),
      });

      final response = await _dio.get(cacheBusterUri.toString());
      if (response.statusCode == 200) {
        return response.data.toString();
      } else {
        throw Exception('Lỗi tải playlist: HTTP ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Lỗi mạng khi tải playlist: $e');
    }
  }
}
