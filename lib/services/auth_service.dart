import 'package:firebase_auth/firebase_auth.dart';

/// Handles Firebase Anonymous Authentication.
///
/// Each device gets a persistent anonymous UID, which is used to enforce
/// the one-vote-per-day constraint.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Signs in anonymously and returns the persistent UID.
  ///
  /// If the user is already signed in, returns the existing UID without
  /// creating a new account.
  Future<String> signInAnonymously() async {
    User? user = _auth.currentUser;
    if (user != null) {
      return user.uid;
    }
    final credential = await _auth.signInAnonymously();
    return credential.user!.uid;
  }

  /// Returns the current user's UID, or null if not signed in.
  String? get currentUid => _auth.currentUser?.uid;
}
