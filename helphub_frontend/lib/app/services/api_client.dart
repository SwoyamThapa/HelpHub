// lib/app/services/api_client.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  ApiClient({required this.baseUrl});
  final String baseUrl;

  Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ------------------- USER -------------------

  Future<void> syncMe() async {
    try {
      final uri = Uri.parse('$baseUrl/api/me/sync');
      final res = await http.post(
        uri,
        headers: await _headers(),
        body: jsonEncode({}),
      );
      debugPrint('POST $uri -> ${res.statusCode}');
    } catch (e) {
      debugPrint('syncMe error (ignored): $e');
    }
  }

  // ------------------- REQUESTS -------------------

  Future<List<dynamic>> fetchRequests({
    String? ownerUid,
    String? status,
    bool includeCompleted = false,
  }) async {
    final qp = <String, String>{};
    if (ownerUid != null) qp['owner'] = ownerUid;
    if (status != null) qp['status'] = status;
    if (includeCompleted) qp['includeCompleted'] = '1';

    final uri = Uri.parse('$baseUrl/api/requests').replace(
      queryParameters: qp.isEmpty ? null : qp,
    );
    final res = await http.get(uri, headers: await _headers());
    debugPrint('GET $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('fetchRequests failed: ${res.statusCode} ${res.body}');
    }

    final body = jsonDecode(res.body);
    return (body is List) ? body : (body['items'] as List<dynamic>? ?? []);
  }

  Future<Map<String, dynamic>> createRequest({
    required String title,
    required String description,
    String? category,
    num? reward,
  }) async {
    final uri = Uri.parse('$baseUrl/api/requests');
    final payload = {
      'title': title,
      'description': description,
      if (category != null) 'category': category,
      if (reward != null) 'reward': reward,
    };
    final res = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode(payload),
    );
    debugPrint('POST $uri -> ${res.statusCode}');
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('createRequest failed: ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateStatus({
    required String requestId,
    required String status,
  }) async {
    final uri = Uri.parse('$baseUrl/api/requests/$requestId/status');
    final res = await http.patch(
      uri,
      headers: await _headers(),
      body: jsonEncode({'status': status}),
    );
    debugPrint('PATCH $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('updateStatus failed: ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // ------------------- MESSAGES -------------------

  Future<List<dynamic>> fetchMessages(String requestId) async {
    final uri = Uri.parse('$baseUrl/api/requests/$requestId/messages');
    final res = await http.get(uri, headers: await _headers());
    debugPrint('GET $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('fetchMessages failed: ${res.statusCode} ${res.body}');
    }
    final body = jsonDecode(res.body);
    return body as List<dynamic>;
  }

  Future<Map<String, dynamic>> sendMessage({
    required String requestId,
    required String text,
  }) async {
    final uri = Uri.parse('$baseUrl/api/requests/$requestId/messages');
    final payload = {'body': text};
    final res = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode(payload),
    );
    debugPrint('POST $uri -> ${res.statusCode}');
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('sendMessage failed: ${res.statusCode} ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // ------------------- HELPER ACCEPTANCE -------------------

  /// Helper requests to help on a request
  Future<bool> requestHelp(String requestId) async {
    final uri = Uri.parse('$baseUrl/api/requests/$requestId/request-help');
    final res = await http.post(uri, headers: await _headers());
    debugPrint('POST $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('requestHelp failed: ${res.statusCode} ${res.body}');
    }
    return true;
  }

  /// Owner fetches pending helpers (uid + name + email from backend)
  ///
  /// Backend returns:
  /// {
  ///   "pendingHelpers": [
  ///     {"uid": "...", "name": "...", "email": "..."},
  ///     ...
  ///   ]
  /// }
  Future<List<dynamic>> fetchPendingHelpers(String requestId) async {
    final uri =
        Uri.parse('$baseUrl/api/requests/$requestId/pending-helpers');
    final res = await http.get(uri, headers: await _headers());
    debugPrint('GET $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception(
          'fetchPendingHelpers failed: ${res.statusCode} ${res.body}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = body['pendingHelpers'] as List<dynamic>? ?? const [];
    return list;
  }

  /// Owner approves a helper
  Future<bool> approveHelper({
    required String requestId,
    required String helperUid,
  }) async {
    final uri =
        Uri.parse('$baseUrl/api/requests/$requestId/approve-helper');
    final res = await http.post(
      uri,
      headers: await _headers(),
      body: jsonEncode({'helperUid': helperUid}),
    );
    debugPrint('POST $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('approveHelper failed: ${res.statusCode} ${res.body}');
    }
    return true;
  }

  // ------------------- CHATS -------------------

  /// Requests where I'm either the owner or the accepted helper
  Future<List<dynamic>> fetchMyChats() async {
    final uri = Uri.parse('$baseUrl/api/my-chats');
    final res = await http.get(uri, headers: await _headers());
    debugPrint('GET $uri -> ${res.statusCode}');
    if (res.statusCode != 200) {
      throw Exception('fetchMyChats failed: ${res.statusCode} ${res.body}');
    }
    final body = jsonDecode(res.body);
    if (body is! List) {
      throw Exception('Unexpected /api/my-chats response: $body');
    }
    return body;
  }
}
