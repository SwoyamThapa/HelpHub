import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../requests/requests_provider.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    // Sync user to backend + load list
    Future.microtask(() async {
      await ref.read(requestsProvider).syncMe();
      await ref.read(requestsProvider).fetchRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reqs = ref.watch(requestsProvider);
    final uid = FirebaseAuth.instance.currentUser?.uid;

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
          if (reqs.loading) return const Center(child: CircularProgressIndicator());
          if (reqs.error != null) return Center(child: Text('Error: ${reqs.error}'));
          if (reqs.items.isEmpty) {
            return const Center(child: Text('No requests yet. Tap + to create one.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: reqs.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = reqs.items[i];
              final isOwner = r.ownerUid == uid;
              return Card(
                child: ListTile(
                  title: Text(r.title),
                  subtitle: Text('${r.description}\nStatus: ${r.status}'),
                  isThreeLine: true,
                  trailing: isOwner ? const Text('(yours)') : const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateDialog(context),
        label: const Text('New'),
        icon: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final catCtrl = TextEditingController();
    final rewardCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create request'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
              TextField(controller: catCtrl,  decoration: const InputDecoration(labelText: 'Category (optional)')),
              TextField(controller: rewardCtrl, decoration: const InputDecoration(labelText: 'Reward (optional)'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok == true) {
      final reward = num.tryParse(rewardCtrl.text.trim());
      final created = await ref.read(requestsProvider).createRequest(
            title: titleCtrl.text.trim(),
            description: descCtrl.text.trim(),
            category: catCtrl.text.trim().isEmpty ? null : catCtrl.text.trim(),
            reward: reward,
          );
      if (created == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to create request')),
        );
      }
    }
  }
}
