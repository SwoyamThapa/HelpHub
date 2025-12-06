import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _signOut(BuildContext context) async {
    // 1) Sign out from Google account picker
    try {
      await GoogleSignIn().signOut();
    } catch (_) {
      // ignore if GoogleSignIn isn't used on this platform
    }

    // 2) Sign out from Firebase
    await FirebaseAuth.instance.signOut();

    // 3) Go back to login screen
    if (context.mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('UID: ${user?.uid ?? "-"}'),
            const SizedBox(height: 8),
            Text('Email: ${user?.email ?? "-"}'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _signOut(context),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
