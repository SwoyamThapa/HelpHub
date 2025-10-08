import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class ApiClient {
  ApiClient._();

  // Pick the right base URL for emulator / simulator / web
  static final String baseUrl = () {
    if (kIsWeb) return 'http://localhost:5050';
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android emulator can reach host machine via 10.0.2.2
      return 'http://10.0.2.2:5050';
    }
    return 'http://localhost:5050'; // iOS simulator / desktop
  }();

  static Future<Map<String, String>> _headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Uri _u(String path, [Map<String, dynamic>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final res = await http.get(_u(path, query), headers: await _headers());
    return _handle(res);
  }

  static Future<dynamic> post(String path, {Object? body}) async {
    final res = await http.post(
      _u(path),
      headers: await _headers(),
      body: body is String ? body : jsonEncode(body),
    );
    return _handle(res);
  }

  static dynamic _handle(http.Response res) {
    final data = res.body.isNotEmpty ? jsonDecode(res.body) : null;
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw ApiException(res.statusCode, data is Map ? (data['error'] ?? '$data') : res.body);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}
