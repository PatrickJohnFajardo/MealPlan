import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// Sends invite emails through the Apps Script in
/// `docs/GMAIL_INVITE_SCRIPT.gs`.
///
/// The URL is safe to publish: the script only sends for admins, identified by
/// the Firebase ID token. It is deliberately not configurable from Firestore,
/// so the token cannot be redirected to another server.
class InviteEmailService {
  static const String _webhookUrl =
      'https://script.google.com/macros/s/AKfycbwhtBiZCYymVL2MU6NsJIKZYGLX_nbKBDxF1J8Bzvb3kVwcO1U3LsJFGEPg8gsflaq-/exec';

  /// Returns null once the script confirms the email was sent, otherwise the
  /// reason it was not.
  static Future<String?> sendInvite({
    required String email,
    required String name,
    required String roleName,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return 'This session is not signed in with Google. Log out and sign in again.';
    }

    try {
      final idToken = await user.getIdToken();
      var response = await http
          .post(
            Uri.parse(_webhookUrl),
            // text/plain keeps the browser from sending a CORS preflight,
            // which Apps Script cannot answer.
            headers: const {'Content-Type': 'text/plain'},
            body: jsonEncode({
              'idToken': idToken,
              'email': email,
              'name': name,
              'role': roleName,
            }),
          )
          .timeout(const Duration(seconds: 20));

      // Apps Script replies through a redirect. Browsers follow it on their
      // own; on Android it has to be followed here.
      final location = response.headers['location'];
      if (response.statusCode == 302 && location != null) {
        response = await http
            .get(Uri.parse(location))
            .timeout(const Duration(seconds: 20));
      }

      final body = jsonDecode(response.body);
      if (body is Map && body['ok'] == true) return null;
      final error = body is Map ? body['error'] : null;
      return '$error (signed in as ${user.email})';
    } catch (e) {
      return 'Could not reach the email script: $e';
    }
  }
}
