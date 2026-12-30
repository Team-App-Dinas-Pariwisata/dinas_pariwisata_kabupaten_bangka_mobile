import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/app_user.dart';
import 'api_client.dart';
import 'app_config.dart';

class SessionController extends ChangeNotifier {
  final _storage = const FlutterSecureStorage();
  final _api = ApiClient.instance;
  AppUser? user;
  bool initialized = false;
  bool busy = false;
  String? error;
  bool _googleInitialized = false;

  bool get isLoggedIn => user != null;

  Future<void> restore() async {
    final token = await _storage.read(key: 'session_token');
    if (token == null || token.isEmpty) {
      initialized = true;
      notifyListeners();
      return;
    }
    try {
      final payload = await _api.get('/api/mobile/me');
      user = AppUser.fromJson(Map<String, dynamic>.from(payload['data'] as Map));
    } catch (_) {
      await _storage.delete(key: 'session_token');
    }
    initialized = true;
    notifyListeners();
  }

  Future<bool> loginStaff(String email, String password, String role) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final normalizedRole = (role == 'pengguna') ? 'petugas' : role;
      final payload = await _api.post('/api/mobile/auth/login', data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': normalizedRole,
      });
      await _applyLoginPayload(payload);
      return true;
    } catch (e) {
      error = e.toString();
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
      if (AppConfig.googleServerClientId.isEmpty) {
        throw ApiException('GOOGLE_CLIENT_ID belum diisi. Isi nilainya pada file .env di root project Flutter.');
      }
      final signIn = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await signIn.initialize(serverClientId: AppConfig.googleServerClientId);
        _googleInitialized = true;
      }
      final account = await signIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw ApiException('Google tidak mengembalikan ID token. Periksa konfigurasi OAuth Android/iOS.');
      }
      final payload = await _api.post('/api/mobile/auth/google', data: {'idToken': idToken});
      await _applyLoginPayload(payload);
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        error = 'Login Google dibatalkan.';
      } else {
        error = 'Google Sign-In gagal (${e.code.name}): ${e.description ?? e.toString()}';
      }
      return false;
    } catch (e) {
      error = e.toString();
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _applyLoginPayload(dynamic payload) async {
    if (payload is! Map) {
      throw ApiException('Respons server tidak valid. Pastikan API_BASE_URL menggunakan HTTPS.');
    }
    final token = '${payload['token'] ?? ''}';
    if (token.isEmpty) throw ApiException('Server tidak mengembalikan token sesi mobile.');
    await _storage.write(key: 'session_token', value: token);
    user = AppUser.fromJson(Map<String, dynamic>.from(payload['user'] as Map));
  }

  Future<void> logout() async {
    try {
      await _api.post('/api/auth/logout');
    } catch (_) {}
    try {
      if (_googleInitialized) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _storage.delete(key: 'session_token');
    user = null;
    error = null;
    notifyListeners();
  }
}
