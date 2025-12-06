// lib/features/messages/messages_provider.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/config.dart';
import '../../app/services/api_client.dart';

/// Riverpod provider you can use in widgets:
/// final msgs = ref.watch(messagesProvider);
final messagesProvider =
    ChangeNotifierProvider<MessagesProvider>((ref) => MessagesProvider());

class MessageItem {
  final String id;
  final String requestId;
  final String fromUid;
  final String toUid;
  final String body;
  final DateTime createdAt;

  MessageItem({
    required this.id,
    required this.requestId,
    required this.fromUid,
    required this.toUid,
    required this.body,
    required this.createdAt,
  });

  factory MessageItem.fromJson(Map<String, dynamic> j) => MessageItem(
        id: (j['_id'] ?? j['id']).toString(),
        requestId: (j['requestId'] ?? '').toString(),
        fromUid: (j['fromUid'] ?? '').toString(),
        toUid: (j['toUid'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class MessagesProvider extends ChangeNotifier {
  final _api = ApiClient(baseUrl: AppConfig.baseUrl());

  bool loading = false;
  String? error;

  /// The request whose chat is currently loaded
  String? currentRequestId;

  /// Messages for the current request (oldest -> newest)
  final List<MessageItem> items = [];

  /// Load messages for a given request
  Future<void> loadMessages(String requestId) async {
    try {
      loading = true;
      error = null;
      currentRequestId = requestId;
      items.clear();
      notifyListeners();

      final raw = await _api.fetchMessages(requestId);
      final mapped = raw
          .map((e) => MessageItem.fromJson(e as Map<String, dynamic>))
          .toList();

      items.addAll(mapped);
      loading = false;
      notifyListeners();
    } catch (e) {
      loading = false;
      error = e.toString();
      notifyListeners();
    }
  }

  /// Send a new message and append it to the list if it's for the same request
  Future<bool> sendMessage(String requestId, String text) async {
    if (text.trim().isEmpty) return false;
    try {
      final json = await _api.sendMessage(requestId: requestId, text: text);
      final msg = MessageItem.fromJson(json);

      if (currentRequestId == requestId) {
        items.add(msg);
      }
      notifyListeners();
      return true;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
