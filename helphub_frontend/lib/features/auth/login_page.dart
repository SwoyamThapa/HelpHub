import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final email = TextEditingController();
  final pass = TextEditingController();

  @override
  Widget build(BuildContext context) {
    // Watch the authProvider to get its current state (isLoading, errorMessage)
    final authState = ref.watch(authProvider);

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('HelpHub Login', style: TextStyle(fontSize: 24)),
            const SizedBox(height: 12),
            TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
            const SizedBox(height: 12),
            if (authState.errorMessage != null)
              Text(authState.errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: authState.isLoading ? null : () => ref.read(authProvider.notifier).signInWithEmail(email.text, pass.text),
              child: const Text('Continue'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: authState.isLoading ? null : () => ref.read(authProvider.notifier).signInWithGoogle(),
              child: const Text('Sign in with Google'),
            ),
          ]),
        ),
      ),
    );
  }
}