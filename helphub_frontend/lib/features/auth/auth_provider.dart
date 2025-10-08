import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

// Defines the state for our authentication provider
class AuthState {
  final bool isLoading;
  final String? errorMessage;

  AuthState({
    required this.isLoading,
    this.errorMessage,
  });
}

// StateNotifier to handle authentication logic
class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState(isLoading: false));

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Future<void> signInWithEmail(String email, String password) async {
    state = AuthState(isLoading: true);
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      state = AuthState(isLoading: false);
    } on FirebaseAuthException catch (e) {
      // If user not found, create a new one
      if (e.code == 'user-not-found' || e.code == 'wrong-password') {
        try {
          await _auth.createUserWithEmailAndPassword(email: email, password: password);
          state = AuthState(isLoading: false);
        } on FirebaseAuthException catch (createError) {
          state = AuthState(isLoading: false, errorMessage: createError.message);
        }
      } else {
        state = AuthState(isLoading: false, errorMessage: e.message);
      }
    }
  }

  Future<void> signInWithGoogle() async {
    state = AuthState(isLoading: true);
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        state = AuthState(isLoading: false);
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
      state = AuthState(isLoading: false);
    } on FirebaseAuthException catch (e) {
      state = AuthState(isLoading: false, errorMessage: e.message);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}

// Riverpod provider for the AuthNotifier
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

// A stream provider to listen for changes in the authentication state
final authStateChangesProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});