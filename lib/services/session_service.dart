import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chef_account.dart';

/// Represents a persistent authenticated chef session using a refresh token.
class ChefSession {
  final String token;
  final String chefId;
  final String phone;
  final DateTime createdAt;

  const ChefSession({
    required this.token,
    required this.chefId,
    required this.phone,
    required this.createdAt,
  });
}

/// Service responsible for managing cryptographic refresh tokens and
/// persistent device sessions for Chefs.
class SessionService {
  static const String _keyToken = 'chef_refresh_token';
  static const String _keyChefId = 'chef_session_id';
  static const String _keyPhone = 'chef_session_phone';
  static const String _keyCreatedAt = 'chef_session_created_at';

  /// Generates a cryptographically secure, high-entropy refresh token.
  String generateRefreshToken(String chefId) {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (i) => random.nextInt(256));
    final randomString = base64UrlEncode(bytes).replaceAll('=', '');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'rft_${chefId}_${timestamp}_$randomString';
  }

  /// Creates and securely saves a new refresh token session on this device.
  Future<String> createAndSaveSession(ChefAccount chef) async {
    final token = generateRefreshToken(chef.id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyChefId, chef.id);
    await prefs.setString(_keyPhone, chef.phone);
    await prefs.setString(_keyCreatedAt, DateTime.now().toIso8601String());
    return token;
  }

  /// Retrieves the saved session if a valid refresh token exists on the device.
  Future<ChefSession?> getSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_keyToken);
      final chefId = prefs.getString(_keyChefId);
      final phone = prefs.getString(_keyPhone);
      final createdAtStr = prefs.getString(_keyCreatedAt);

      if (token == null || token.isEmpty || chefId == null || chefId.isEmpty) {
        return null;
      }

      DateTime createdAt = DateTime.now();
      if (createdAtStr != null) {
        createdAt = DateTime.tryParse(createdAtStr) ?? DateTime.now();
      }

      return ChefSession(
        token: token,
        chefId: chefId,
        phone: phone ?? '',
        createdAt: createdAt,
      );
    } catch (_) {
      return null;
    }
  }

  /// Validates if a refresh token is currently saved.
  Future<bool> hasValidRefreshToken() async {
    final session = await getSavedSession();
    return session != null && session.token.isNotEmpty;
  }

  /// Clears the saved refresh token and session when the chef logs out or switches accounts.
  Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyToken);
      await prefs.remove(_keyChefId);
      await prefs.remove(_keyPhone);
      await prefs.remove(_keyCreatedAt);
    } catch (_) {}
  }
}
