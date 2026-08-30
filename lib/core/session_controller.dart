import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import 'app_config.dart';
import 'firebase_data_service.dart';
import 'mobile_session_store.dart';

class SessionController extends ChangeNotifier {
  final _firebase = FirebaseDataService.instance;
  final _store = MobileSessionStore.instance;

  AppUser? user;
  bool initialized = false;
  bool busy = false;
  String? error;
  bool _googleInitialized = false;

  bool get isLoggedIn => user != null;

  Future<void> restore() async {
    try {
      await _store.restore();
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (_store.user != null && firebaseUser != null && !firebaseUser.isAnonymous) {
        user = await _firebase.currentAppUser();
      } else {
        user = null;
      }
    } catch (_) {
      user = null;
      await _store.clear();
    }

    if (user == null) {
      try {
        if (FirebaseAuth.instance.currentUser != null && !FirebaseAuth.instance.currentUser!.isAnonymous) {
          await FirebaseAuth.instance.signOut();
        }
        await _firebase.ensureAnonymousSession();
      } catch (_) {}
    }

    initialized = true;
    notifyListeners();
  }

  Future<bool> loginStaff(String email, String password, String role) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      user = await _firebase.loginStaff(email, password, role);
      return true;
    } catch (e) {
      error = e.toString();
      try {
        await FirebaseAuth.instance.signOut();
        await _firebase.ensureAnonymousSession();
      } catch (_) {}
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> loginGoogle() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final signIn = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await signIn.initialize();
        _googleInitialized = true;
      }
      final account = await signIn.authenticate();
      final authentication = account.authentication;
      final idToken = authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const FirebaseDataException(
          'Google tidak mengembalikan ID token. Periksa konfigurasi SHA-1/SHA-256 dan OAuth Android.',
        );
      }

      // Google ID token diverifikasi oleh backend. Akun sumber tetap node `pengguna`.
      // Backend kemudian menerbitkan custom token agar Firebase Rules mengenali role/db_id.
      user = await _firebase.loginGoogleIdToken(idToken);
      if (user == null || user!.role != 'pengaju') {
        throw const FirebaseDataException('Akun Google ini bukan akun pengaju.');
      }
      return true;
    } catch (e) {
      error = e.toString();
      try {
        await FirebaseAuth.instance.signOut();
        await _firebase.ensureAnonymousSession();
      } catch (_) {}
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfile() async {
    user = await _firebase.currentAppUser();
    if (user != null) await _store.updateUser(user!);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      if (_googleInitialized) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    try { await FirebaseAuth.instance.signOut(); } catch (_) {}
    await _store.clear();
    try { await _firebase.ensureAnonymousSession(); } catch (_) {}
    user = null;
    error = null;
    notifyListeners();
  }
}
