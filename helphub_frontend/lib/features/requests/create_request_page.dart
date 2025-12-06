// lib/features/requests/create_request_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart'; // for requestsProvider
import 'requests_provider.dart';

class CreateRequestPage extends ConsumerStatefulWidget {
  const CreateRequestPage({super.key});

  @override
  ConsumerState<CreateRequestPage> createState() =>
      _CreateRequestPageState();
}

class _CreateRequestPageState extends ConsumerState<CreateRequestPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _category = TextEditingController();
  final _reward = TextEditingController();
  bool _submitting = false;

  // Filter for "My Posts"
  String _myFilter = 'all'; // all | active | in_progress | complete

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref
          .read(requestsProvider)
          .fetchRequests(mine: true, includeCompleted: true),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _category.dispose();
    _reward.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final rewardVal = num.tryParse(_reward.text.trim());
    final created = await ref.read(requestsProvider).createRequest(
          title: _title.text.trim(),
          description: _desc.text.trim(),
          category:
              _category.text.trim().isEmpty ? null : _category.text.trim(),
          reward: rewardVal,
        );

    setState(() => _submitting = false);
    if (!mounted) return;

    if (created != null) {
      _title.clear();
      _desc.clear();
      _category.clear();
      _reward.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request posted')),
      );
      await ref
          .read(requestsProvider)
          .fetchRequests(mine: true, includeCompleted: true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to post')),
      );
    }
  }

  // Map status -> label for UI
  String _labelFor(String s) => s == 'in_progress'
      ? 'Ongoing'
      : s == 'complete'
          ? 'Complete'
          : 'Active';

  Future<void> _showApproveHelperDialog(RequestItem r) async {
    // If a helper is already accepted, don't open dialog
    if (r.acceptedByUid != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'A helper has already been approved. Open the Messages tab to chat.',
          ),
        ),
      );
      return;
    }

    // Fetch pending helpers with names from the backend
    final helpers =
        await ref.read(requestsProvider).fetchPendingHelpers(r.id);

    if (!mounted) return;

    if (helpers.isEmpty) {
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
              for (final helper in helpers)
                ListTile(
                  title: Text(helper.name),
                  subtitle: Text(
                    helper.email ?? helper.uid,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => Navigator.pop(context, helper.uid),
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
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Helper approved' : 'Failed to approve helper',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Post'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Create'),
              Tab(text: 'My Posts'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // ---------- Create tab ----------
            Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _title,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        border: OutlineInputBorder(),
                      ),
                      maxLength: 80,
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Enter a title' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _desc,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 5,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter a description'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _reward,
                      decoration: const InputDecoration(
                        labelText: 'Reward (optional)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        icon: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send),
                        label: Text(
                          _submitting ? 'Posting…' : 'Post Request',
                        ),
                        onPressed: _submitting ? null : _submit,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ---------- My Posts tab ----------
            Column(
              children: [
                const SizedBox(height: 8),
                // Filter row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'All',
                        selected: _myFilter == 'all',
                        onTap: () => _applyFilter('all'),
                      ),
                      _FilterChip(
                        label: 'Active',
                        selected: _myFilter == 'active',
                        onTap: () => _applyFilter('active'),
                      ),
                      _FilterChip(
                        label: 'Ongoing',
                        selected: _myFilter == 'in_progress',
                        onTap: () => _applyFilter('in_progress'),
                      ),
                      _FilterChip(
                        label: 'Complete',
                        selected: _myFilter == 'complete',
                        onTap: () => _applyFilter('complete'),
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
                        final filtered = reqs.myItems
                            .where((r) =>
                                _myFilter == 'all' ? true : r.status == _myFilter)
                            .toList();

                        if (filtered.isEmpty) {
                          return ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text('No posts yet.'),
                              ),
                            ],
                          );
                        }

                        return ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding:
                              const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final r = filtered[i];

                            return Card(
                              margin:
                                  const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(r.title),
                                subtitle: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      r.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (r.pendingHelpers.isNotEmpty)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 6),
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
                                        padding:
                                            const EdgeInsets.only(top: 4),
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
                                // 👉 Tapping NEVER opens chat.
                                // If there's an accepted helper -> info message.
                                // Otherwise, show the "choose helper" dialog.
                                onTap: () {
                                  if (r.acceptedByUid != null) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'A helper is already accepted. Open the Messages tab to chat.',
                                        ),
                                      ),
                                    );
                                  } else {
                                    _showApproveHelperDialog(r);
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
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          ok
                                              ? 'Updated to ${_labelFor(value)}'
                                              : 'Failed to update',
                                        ),
                                      ),
                                    );
                                  },
                                  // ONLY lifecycle options now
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
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surfaceVariant,
                                        ),
                                        child: Text(
                                          _labelFor(r.status),
                                          style: const TextStyle(
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Icon(Icons.more_vert,
                                          size: 18),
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
          ],
        ),
      ),
    );
  }

  void _applyFilter(String value) {
    setState(() => _myFilter = value);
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
