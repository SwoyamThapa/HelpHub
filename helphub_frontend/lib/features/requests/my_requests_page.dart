import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../main.dart'; // for requestsProvider
import 'requests_provider.dart';

class MyRequestsPage extends ConsumerStatefulWidget {
  const MyRequestsPage({super.key});

  @override
  ConsumerState<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends ConsumerState<MyRequestsPage> {
  String _filter = 'all'; // all | active | in_progress | complete

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref
          .read(requestsProvider)
          .fetchRequests(mine: true, includeCompleted: true),
    );
  }

  void _setFilter(String value) {
    setState(() => _filter = value);
  }

  String _labelFor(String s) => s == 'in_progress'
      ? 'Ongoing'
      : s == 'complete'
          ? 'Complete'
          : 'Active';

  Future<void> _showApproveHelperDialog(RequestItem r) async {
    if (r.pendingHelpers.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pending helpers to approve yet.'),
        ),
      );
      return;
    }

    final chosenUid = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve helper'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select a helper to approve for this request:',
              ),
              const SizedBox(height: 12),
              for (final uid in r.pendingHelpers)
                ListTile(
                  title: Text(uid),
                  subtitle: const Text('Helper UID'),
                  onTap: () => Navigator.pop(context, uid),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (chosenUid == null) return;

    final ok = await ref.read(requestsProvider).approveHelper(
          requestId: r.id,
          helperUid: chosenUid,
        );

    if (!mounted) return;

    if (ok) {
      await ref
          .read(requestsProvider)
          .fetchRequests(mine: true, includeCompleted: true);

      // After approving, go to Messages list (NOT chat)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Helper approved. Opening Messages…'),
        ),
      );

      // This matches router.dart: '/messages' shows MessagesPage
      context.go('/messages');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to approve helper'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);

    final filtered = reqs.myItems.where((r) {
      if (_filter == 'all') return true;
      return r.status == _filter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Posts'),
        actions: [
          IconButton(
            onPressed: () => ref
                .read(requestsProvider)
                .fetchRequests(mine: true, includeCompleted: true),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: () => context.go('/messages'),
            icon: const Icon(Icons.message_outlined),
            tooltip: 'Messages',
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _filter == 'all',
                  onTap: () => _setFilter('all'),
                ),
                _FilterChip(
                  label: 'Active',
                  selected: _filter == 'active',
                  onTap: () => _setFilter('active'),
                ),
                _FilterChip(
                  label: 'Ongoing',
                  selected: _filter == 'in_progress',
                  onTap: () => _setFilter('in_progress'),
                ),
                _FilterChip(
                  label: 'Complete',
                  selected: _filter == 'complete',
                  onTap: () => _setFilter('complete'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref
                  .read(requestsProvider)
                  .fetchRequests(mine: true, includeCompleted: true),
              child: Builder(
                builder: (context) {
                  if (reqs.loading && filtered.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (filtered.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('No posts yet.')),
                      ],
                    );
                  }

                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) {
                      final r = filtered[i];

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
                              if (r.pendingHelpers.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Pending helpers: ${r.pendingHelpers.length}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                  ),
                                ),
                              if (r.acceptedByUid != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Accepted helper: ${r.acceptedByUid}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          
                          onTap: () {
                            if (r.pendingHelpers.isNotEmpty) {
                              _showApproveHelperDialog(r);
                            } else if (r.acceptedByUid != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Helper already accepted. '
                                    'Use Messages to chat.',
                                  ),
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No pending helpers or accepted helper yet.',
                                  ),
                                ),
                              );
                            }
                          },
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Actions',
                            onSelected: (value) async {
                              final ok = await ref
                                  .read(requestsProvider)
                                  .updateStatus(
                                    requestId: r.id,
                                    status: value,
                                  );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Updated to ${_labelFor(value)}'
                                        : 'Failed to update',
                                  ),
                                ),
                              );
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'active',
                                child: Text('Mark Active'),
                              ),
                              PopupMenuItem(
                                value: 'in_progress',
                                child: Text('Mark Ongoing'),
                              ),
                              PopupMenuItem(
                                value: 'complete',
                                child: Text('Mark Complete'),
                              ),
                            ],
                            child: Column(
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
                                    _labelFor(r.status),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Icon(Icons.more_vert, size: 18),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
