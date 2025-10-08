import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/services/api_client.dart';

/// Minimal request model (you can split this into its own file later)
class HelpRequest {
  final String id;
  final String ownerUid;
  final String title;
  final String description;
  final String? category;
  final num? reward;
  final String status; // open | accepted | completed | cancelled
  final DateTime createdAt;
  final String? acceptedByUid;
  final DateTime? acceptedAt;

  HelpRequest({
    required this.id,
    required this.ownerUid,
    required this.title,
    required this.description,
    this.category,
    this.reward,
    required this.status,
    required this.createdAt,
    this.acceptedByUid,
    this.acceptedAt,
  });

  factory HelpRequest.fromJson(Map<String, dynamic> j) => HelpRequest(
        id: j['_id'] as String,
        ownerUid: j['ownerUid'] as String,
        title: j['title'] as String,
        description: j['description'] as String,
        category: j['category'] as String?,
        reward: j['reward'] as num?,
        status: j['status'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        acceptedByUid: j['acceptedByUid'] as String?,
        acceptedAt:
            j['acceptedAt'] != null ? DateTime.parse(j['acceptedAt']) : null,
      );

  Map<String, dynamic> toJson() => {
        'ownerUid': ownerUid,
        'title': title,
        'description': description,
        'category': category,
        'reward': reward,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
        'acceptedByUid': acceptedByUid,
        'acceptedAt': acceptedAt?.toIso8601String(),
      };
}

class RequestsProvider extends ChangeNotifier {
  final List<HelpRequest> _items = [];
  bool _loading = false;
  String? _error;

  List<HelpRequest> get items => List.unmodifiable(_items);
  bool get loading => _loading;
  String? get error => _error;

  void _setLoading(bool v) {
    _loading = v;
    notifyListeners();
  }

  void _setError(String? e) {
    _error = e;
    notifyListeners();
  }

  /// Call this after Firebase login once, to ensure a user doc exists in Mongo.
  Future<void> syncMe() async {
    try {
      await ApiClient.post('/me/sync');
    } catch (e) {
      // keep non-fatal; but log for debugging
      _setError(e.toString());
    }
  }

  Future<void> fetchRequests() async {
    _setLoading(true);
    _setError(null);
    try {
      final data = await ApiClient.get('/requests') as List<dynamic>;
      _items
        ..clear()
        ..addAll(
            data.map((e) => HelpRequest.fromJson(e as Map<String, dynamic>)));
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  Future<HelpRequest?> createRequest({
    required String title,
    required String description,
    String? category,
    num? reward,
  }) async {
    _setError(null);
    try {
      final created = await ApiClient.post('/requests', body: {
        'title': title,
        'description': description,
        'category': category,
        'reward': reward,
      }) as Map<String, dynamic>;
      final req = HelpRequest.fromJson(created);
      _items.insert(0, req);
      notifyListeners();
      return req;
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  Future<bool> acceptRequest(String id) async {
    _setError(null);
    try {
      final updated =
          await ApiClient.post('/requests/$id/accept') as Map<String, dynamic>;
      final req = HelpRequest.fromJson(updated);
      final idx = _items.indexWhere((r) => r.id == id);
      if (idx != -1) {
        _items[idx] = req;
        notifyListeners();
      }
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  Future<bool> completeRequest(String id) async {
    _setError(null);
    try {
      final updated = await ApiClient.post('/requests/$id/complete')
          as Map<String, dynamic>;
      final req = HelpRequest.fromJson(updated);
      final idx = _items.indexWhere((r) => r.id == id);
      if (idx != -1) {
        _items[idx] = req;
        notifyListeners();
      }
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }
}

/// 👇 expose this as a Riverpod provider
final requestsProvider =
    ChangeNotifierProvider<RequestsProvider>((ref) => RequestsProvider());
