import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../requests/requests_provider.dart';
import '../../main.dart'; // for requestsProvider definition

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(requestsProvider).syncMe();
      await ref.read(requestsProvider).fetchRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);
    final uid = FirebaseAuth.instance.currentUser?.uid;

    String labelFor(String s) =>
        s == 'in_progress' ? 'Ongoing' : s == 'complete' ? 'Complete' : 'Active';

    return Scaffold(
      appBar: AppBar(
        title: const Text('HelpHub Requests'),
        actions: [
          IconButton(
            onPressed: () => ref.read(requestsProvider).fetchRequests(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (reqs.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (reqs.error != null) {
            return Center(child: Text('Error: ${reqs.error}'));
          }
          if (reqs.items.isEmpty) {
            return const Center(child: Text('No requests yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: reqs.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = reqs.items[i];
              final isOwner = r.ownerUid == uid;
              final isHelper = r.acceptedByUid == uid;
              final canChat = isOwner || isHelper;

              return Card(
                child: ListTile(
                  title: Text(r.title),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      r.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceVariant,
                        ),
                        child: Text(
                          labelFor(r.status),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (isOwner)
                        const Text(
                          '(yours)',
                          style: TextStyle(fontSize: 11),
                        )
                      else if (isHelper)
                        const Text(
                          'Helper',
                          style: TextStyle(fontSize: 11),
                        )
                      else
                        const Text(
                          'Tap to help',
                          style: TextStyle(fontSize: 11),
                        ),
                    ],
                  ),

                  // Tap behavior:
                  // - Owner / helper: open chat
                  // - Others: ask to "Request to Help"
                  onTap: () async {
                    if (canChat) {
                      context.push('/my/chat/${r.id}', extra: r.title);
                    } else {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Request to Help'),
                          content: const Text(
                            'Do you want to ask the owner to let you help with this request?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Request'),
                            ),
                          ],
                        ),
                      );

                      if (ok == true) {
                        final success = await ref
                            .read(requestsProvider)
                            .requestHelp(r.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                success
                                    ? 'Help request sent to owner.'
                                    : 'Failed to send help request.',
                              ),
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
