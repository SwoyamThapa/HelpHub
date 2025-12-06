import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

// ---------------------------
//  Authentication State
// ---------------------------
class AuthState {
  final bool isLoading;
  final String? errorMessage;

  AuthState({
    required this.isLoading,
    this.errorMessage,
  });
}

// ---------------------------
//  Authentication Notifier
// ---------------------------
class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState(isLoading: false));

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // GoogleSignIn instance
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
  );

  // ---------------------------
  //  Email Sign In / Register
  // ---------------------------
  Future<void> signInWithEmail(String email, String password) async {
    state = AuthState(isLoading: true);

    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      state = AuthState(isLoading: false);
    } on FirebaseAuthException catch (e) {
      // If no user exists, create one automatically
      if (e.code == 'user-not-found' || e.code == 'wrong-password') {
        try {
          await _auth.createUserWithEmailAndPassword(
              email: email, password: password);
          state = AuthState(isLoading: false);
        } on FirebaseAuthException catch (createError) {
          state = AuthState(
              isLoading: false, errorMessage: createError.message);
        }
      } else {
        state = AuthState(isLoading: false, errorMessage: e.message);
      }
    }
  }

  // ---------------------------
  //  Google Sign-In
  // ---------------------------
  Future<void> signInWithGoogle() async {
    state = AuthState(isLoading: true);

    try {
      // IMPORTANT:
      // Always force the Google account chooser to appear
      await _googleSignIn.signOut();

      // Start Google sign-in flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        state = AuthState(isLoading: false); // user cancelled
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase
      await _auth.signInWithCredential(credential);

      state = AuthState(isLoading: false);
    } catch (e) {
      state = AuthState(isLoading: false, errorMessage: e.toString());
    }
  }

  // ---------------------------
  //  Sign Out (Firebase + Google)
  // ---------------------------
  Future<void> signOut() async {
    try {
      // Log out of Google (so next login shows chooser)
      await _googleSignIn.signOut();
    } catch (_) {
      // ignore if GoogleSignIn isn't initialized
    }

    await _auth.signOut();
  }
}

// ---------------------------
//  Riverpod Providers
// ---------------------------
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

// Stream provider that listens to Firebase auth changes
final authStateChangesProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});
