import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:helphub_frontend/app/services/api_client.dart';

class RequestItem {
  final String id;
  final String ownerUid;
  final String title;
  final String description;
  final String? category;
  final num? reward;
  final String status; // active | in_progress | complete
  final String? acceptedByUid;
  final DateTime? acceptedAt;
  final List<String> pendingHelpers;

  RequestItem({
    required this.id,
    required this.ownerUid,
    required this.title,
    required this.description,
    this.category,
    this.reward,
    required this.status,
    this.acceptedByUid,
    this.acceptedAt,
    required this.pendingHelpers,
  });

  factory RequestItem.fromJson(Map<String, dynamic> json) {
    return RequestItem(
      id: json['_id']?.toString() ?? '',
      ownerUid: json['ownerUid']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category'] as String?,
      reward: json['reward'] as num?,
      status: json['status'] as String? ?? 'active',
      acceptedByUid: json['acceptedByUid'] as String?,
      acceptedAt: json['acceptedAt'] != null
          ? DateTime.tryParse(json['acceptedAt'].toString())
          : null,
      pendingHelpers: (json['pendingHelpers'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  RequestItem copyWith({
    String? status,
    String? acceptedByUid,
    DateTime? acceptedAt,
    List<String>? pendingHelpers,
  }) {
    return RequestItem(
      id: id,
      ownerUid: ownerUid,
      title: title,
      description: description,
      category: category,
      reward: reward,
      status: status ?? this.status,
      acceptedByUid: acceptedByUid ?? this.acceptedByUid,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      pendingHelpers: pendingHelpers ?? this.pendingHelpers,
    );
  }
}

/// Used for the popup list of helpers with names.
class PendingHelper {
  final String uid;
  final String name;
  final String? email;

  PendingHelper({
    required this.uid,
    required this.name,
    this.email,
  });

  factory PendingHelper.fromJson(Map<String, dynamic> json) {
    return PendingHelper(
      uid: json['uid']?.toString() ?? '',
      name: (json['name']?.toString().isNotEmpty ?? false)
          ? json['name'].toString()
          : 'Unnamed',
      email: json['email']?.toString(),
    );
  }
}

class RequestsProvider extends ChangeNotifier {
  RequestsProvider()
      : _api = ApiClient(
          baseUrl: const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://10.0.2.2:5050',
          ),
        );

  final ApiClient _api;

  bool loading = false;
  String? error;

  /// Discover / Home feed
  List<RequestItem> items = [];

  /// Current user’s posts (My Posts)
  List<RequestItem> myItems = [];

  /// Requests where I'm a participant (owner or accepted helper) – for Messages tab
  List<RequestItem> chatItems = [];

  Future<void> syncMe() async {
    await _api.syncMe();
  }

  Future<void> fetchRequests({
    bool mine = false,
    bool includeCompleted = false,
  }) async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final user = FirebaseAuth.instance.currentUser;
      final raw = await _api.fetchRequests(
        ownerUid: mine ? user?.uid : null,
        includeCompleted: includeCompleted,
      );
      final mapped = raw
          .map((e) => RequestItem.fromJson(e as Map<String, dynamic>))
          .toList();

      if (mine) {
        myItems = mapped;
      } else {
        items = mapped;
      }
      loading = false;
      notifyListeners();
    } catch (e, st) {
      debugPrint('fetchRequests error: $e\n$st');
      loading = false;
      error = e.toString();
      notifyListeners();
    }
  }

  Future<RequestItem?> createRequest({
    required String title,
    required String description,
    String? category,
    num? reward,
  }) async {
    try {
      final raw = await _api.createRequest(
        title: title,
        description: description,
        category: category,
        reward: reward,
      );
      final created = RequestItem.fromJson(raw);

      // add to myItems
      myItems = [created, ...myItems];

      // add to discover if not complete
      if (created.status != 'complete') {
        items = [created, ...items];
      }

      notifyListeners();
      return created;
    } catch (e, st) {
      debugPrint('createRequest error: $e\n$st');
      return null;
    }
  }

  Future<bool> updateStatus({
    required String requestId,
    required String status,
  }) async {
    try {
      final updatedJson =
          await _api.updateStatus(requestId: requestId, status: status);
      final updated = RequestItem.fromJson(updatedJson);

      void _updateList(List<RequestItem> list) {
        final idx = list.indexWhere((r) => r.id == requestId);
        if (idx != -1) list[idx] = updated;
      }

      _updateList(items);
      _updateList(myItems);
      _updateList(chatItems);

      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('updateStatus error: $e\n$st');
      return false;
    }
  }

  // ---------- Helper acceptance ----------

  /// Called by non-owner user on Discover to request to help
  Future<bool> requestHelp(String requestId) async {
    try {
      await _api.requestHelp(requestId);
      // refresh Discover to reflect pendingHelpers
      await fetchRequests(mine: false);
      return true;
    } catch (e, st) {
      debugPrint('requestHelp error: $e\n$st');
      return false;
    }
  }

  /// Owner fetches pending helpers with names + emails for a given request.
  Future<List<PendingHelper>> fetchPendingHelpers(String requestId) async {
    try {
      final rawList = await _api.fetchPendingHelpers(requestId);
      return rawList
          .map((e) => PendingHelper.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, st) {
      debugPrint('fetchPendingHelpers error: $e\n$st');
      return const [];
    }
  }

  /// Owner approves a helper
  Future<bool> approveHelper({
    required String requestId,
    required String helperUid,
  }) async {
    try {
      await _api.approveHelper(requestId: requestId, helperUid: helperUid);

      // refresh both views
      await fetchRequests(mine: true, includeCompleted: true);
      await fetchRequests(mine: false);

      // chats will be refreshed when user opens Messages tab
      return true;
    } catch (e, st) {
      debugPrint('approveHelper error: $e\n$st');
      return false;
    }
  }

  // ---------- Chats for Messages tab ----------

  /// Requests where I'm either the owner or the accepted helper.
  Future<void> fetchChatRequests() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final raw = await _api.fetchMyChats();
      final mapped = raw
          .map((e) => RequestItem.fromJson(e as Map<String, dynamic>))
          .toList();

      chatItems = mapped;
      loading = false;
      notifyListeners();
    } catch (e, st) {
      debugPrint('fetchChatRequests error: $e\n$st');
      loading = false;
      error = e.toString();
      notifyListeners();
    }
  }
}
