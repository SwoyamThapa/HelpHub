// lib/features/messages/messages_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../main.dart'; // for requestsProvider
import '../requests/requests_provider.dart';

class MessagesPage extends ConsumerStatefulWidget {
  const MessagesPage({super.key});

  @override
  ConsumerState<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends ConsumerState<MessagesPage> {
  @override
  void initState() {
    super.initState();
    // Load chat requests when the page is first opened
    Future.microtask(() {
      debugPrint('MessagesPage.initState -> fetchChatRequests()');
      ref.read(requestsProvider).fetchChatRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);
    final chats = reqs.chatItems;

    debugPrint(
        'MessagesPage.build: loading=${reqs.loading}, chatItems=${chats.length}');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () {
              debugPrint('MessagesPage: refresh tapped');
              ref.read(requestsProvider).fetchChatRequests();
            },
          ),
        ],
      ),
      body: reqs.loading && chats.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : chats.isEmpty
              ? const Center(child: Text('No chats yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: chats.length,
                  itemBuilder: (context, i) {
                    final r = chats[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(r.title),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              r.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _statusLabel(r.status),
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        // ONLY place where chat opens
                        onTap: () {
                          context.push(
                            '/messages/chat/${r.id}',
                            extra: r.title,
                          );
                        },
                      ),
                    );
                  },
                ),
    );
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'in_progress':
        return 'Ongoing';
      case 'complete':
        return 'Complete';
      case 'active':
      default:
        return 'Active';
    }
  }
}
