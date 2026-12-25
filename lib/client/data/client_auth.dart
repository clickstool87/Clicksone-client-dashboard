import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'client_models.dart';

/// The account exists but its email is not verified yet.
class VerifyEmailFirst implements Exception {
  const VerifyEmailFirst(this.email);

  final String email;

  @override
  String toString() =>
      'Please verify your email first. We sent a link to $email: open it, '
      'then log in again.';
}

/// Logs clients in with the same accounts as the Clicksone app and website
/// (Firebase). There is no sign-up here: new clients sign up on the website,
/// which then opens this dashboard already logged in.
abstract class ClientAuth {
  /// The logged-in client, or null when nobody is logged in here.
  Future<ClientUser?> current();
  Future<ClientUser> logIn(String email, String password);
  Future<ClientUser> logInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> logOut();
}

class FirebaseClientAuth implements ClientAuth {
  FirebaseClientAuth(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  /// Reads the client's profile; makes it once when it is missing (the team
  /// sees the name and email in the CSR dashboard).
  Future<ClientUser> _client(User user) async {
    final email = user.email ?? '';
    final ref = db.collection('users').doc(user.uid);
    var name = user.displayName?.trim() ?? '';
    DateTime? joined;
    try {
      final data = await db.runTransaction((transaction) async {
        final existing = await transaction.get(ref);
        if (existing.exists) return existing.data();
        final fallback = name.isNotEmpty ? name : email.split('@').first;
        transaction.set(ref, {
          'name': fallback.length > 80 ? fallback.substring(0, 80) : fallback,
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return null;
      });
      if (data != null) {
        final saved = (data['name'] as String?)?.trim() ?? '';
        if (saved.isNotEmpty) name = saved;
        joined = dateFrom(data['createdAt']);
      }
    } on FirebaseException {
      // The profile is a nicety; the dashboard works without it.
    }
    if (name.isEmpty) name = email.split('@').first;
    return ClientUser(
      uid: user.uid,
      email: email,
      name: name,
      joinedAt: joined,
    );
  }

  @override
  Future<ClientUser?> current() async {
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    if (user == null || !user.emailVerified) return null;
    return _client(user);
  }

  @override
  Future<ClientUser> logIn(String email, String password) async {
    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _verifiedClient(credential.user!);
  }

  Future<ClientUser> _verifiedClient(User user) async {
    if (!user.emailVerified) {
      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        // A previous request may already have sent the verification email.
      }
      await auth.signOut();
      throw VerifyEmailFirst(user.email ?? '');
    }
    return _client(user);
  }

  @override
  Future<ClientUser> logInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    final credential = await auth.signInWithPopup(provider);
    return _verifiedClient(credential.user!);
  }

  @override
  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  @override
  Future<void> logOut() => auth.signOut();
}

/// Friendly text for a login problem.
String clientAuthError(Object error) {
  if (error is VerifyEmailFirst) return error.toString();
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-login-credentials' => 'Email or password is incorrect.',
      'invalid-email' => 'Enter a valid email address.',
      'too-many-requests' => 'Too many tries. Please wait a minute.',
      'network-request-failed' => 'No internet connection.',
      'user-disabled' => 'This account has been disabled.',
      'popup-closed-by-user' ||
      'cancelled-popup-request' => 'Google login was closed. Please try again.',
      'popup-blocked' =>
        'The browser blocked the Google window. Allow pop-ups for this site.',
      _ => 'Could not log in. Please try again.',
    };
  }
  return 'Could not log in. Please try again.';
}
