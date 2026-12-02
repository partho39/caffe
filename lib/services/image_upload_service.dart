import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/upload_config.dart';

class UploadResult {
  final String url;
  final String key;

  UploadResult({required this.url, required this.key});

  factory UploadResult.fromJson(Map<String, dynamic> json) {
    return UploadResult(
      url: json['url'] ?? '',
      key: json['key'] ?? '',
    );
  }
}

class UnauthorizedException implements Exception {
  final String message;
  UnauthorizedException([this.message = 'অননুমোদিত অ্যাক্সেস (401)']);
  @override
  String toString() => message;
}

class TooLargeException implements Exception {
  final String message;
  TooLargeException([this.message = 'ছবি অনেক বড়']);
  @override
  String toString() => message;
}

class NetworkException implements Exception {
  final String message;
  NetworkException([this.message = 'ইন্টারনেট সংযোগ পরীক্ষা করুন']);
  @override
  String toString() => message;
}

class ImageUploadService {
  final http.Client _client = http.Client();

  Future<UploadResult> uploadMenuImage(Uint8List webpBytes, String cafeId) async {
    try {
      final uri = Uri.parse('${UploadConfig.uploadEndpoint}?cafeId=$cafeId');
      final response = await _client.post(
        uri,
        headers: {
          'Authorization': 'Bearer ${UploadConfig.uploadToken}',
          'Content-Type': 'image/webp',
        },
        body: webpBytes,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return UploadResult.fromJson(data);
      } else if (response.statusCode == 401) {
        throw UnauthorizedException('অননুমোদিত অ্যাক্সেস');
      } else if (response.statusCode == 413) {
        throw TooLargeException('ছবি অনেক বড়');
      } else {
        throw Exception('আপলোড ব্যর্থ হয়েছে');
      }
    } on UnauthorizedException {
      rethrow;
    } on TooLargeException {
      rethrow;
    } catch (e) {
      if (e is TimeoutException ||
          e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        throw NetworkException('ইন্টারনেট সংযোগ পরীক্ষা করুন');
      }
      throw NetworkException('ইন্টারনেট সংযোগ পরীক্ষা করুন');
    }
  }

  Future<void> deleteImage(String key) async {
    if (key.isEmpty || !key.startsWith('menu/')) return;
    try {
      final uri = Uri.parse('${UploadConfig.uploadEndpoint}?key=$key');
      await _client.delete(
        uri,
        headers: {
          'Authorization': 'Bearer ${UploadConfig.uploadToken}',
        },
      ).timeout(const Duration(seconds: 30));
    } catch (e) {
      // Ignore delete errors or log quietly
    }
  }
}
