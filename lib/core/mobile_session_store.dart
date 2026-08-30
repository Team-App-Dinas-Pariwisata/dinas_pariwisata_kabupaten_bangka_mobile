import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/app_user.dart';

class MobileSessionStore {
  MobileSessionStore._();
  static final MobileSessionStore instance = MobileSessionStore._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'si_parik_web_session_token';
  static const _userKey = 'si_parik_app_user';

  String? webSessionToken;
  AppUser? user;

  Future<void> restore() async {
    webSessionToken = await _storage.read(key: _tokenKey);
    final rawUser = await _storage.read(key: _userKey);
    if (rawUser == null || rawUser.trim().isEmpty) {
      user = null;
      return;
    }
    try {
      final decoded = jsonDecode(rawUser);
      user = decoded is Map ? AppUser.fromJson(Map<String, dynamic>.from(decoded)) : null;
    } catch (_) {
      user = null;
    }
  }

  Future<void> save({required String sessionToken, required AppUser appUser}) async {
    webSessionToken = sessionToken;
    user = appUser;
    await _storage.write(key: _tokenKey, value: sessionToken);
    await _storage.write(
      key: _userKey,
      value: jsonEncode({
        'id': appUser.id,
        'role': appUser.role,
        'name': appUser.name,
        'email': appUser.email,
        'phone': appUser.phone,
        'avatar_url': appUser.avatarUrl,
      }),
    );
  }

  Future<void> updateUser(AppUser appUser) async {
    user = appUser;
    final token = webSessionToken;
    if (token != null && token.isNotEmpty) {
      await save(sessionToken: token, appUser: appUser);
    }
  }

  Future<void> clear() async {
    webSessionToken = null;
    user = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
