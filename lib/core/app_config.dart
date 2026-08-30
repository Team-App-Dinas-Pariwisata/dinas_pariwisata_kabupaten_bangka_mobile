import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'SI PARIK BANGKA';
  static const String regionName = 'Kabupaten Bangka';

  /// Database utama tetap dibaca/ditulis langsung memakai Firebase SDK.
  /// URL web hanya dipakai untuk operasi server-side yang tidak aman dilakukan
  /// langsung dari APK, seperti login berbasis node `pengguna`, penerbitan
  /// Firebase custom token, upload/delete file Cloudflare R2, dan endpoint
  /// administrasi yang membutuhkan secret server.
  ///
  /// Nilainya dibaca dari file `.env` yang dimuat di main.dart.
  static String get secureWebBaseUrl {
    final value = (dotenv.env['SI_PARIK_WEB_URL'] ?? '').trim();
    if (value.isEmpty) {
      throw StateError(
        'SI_PARIK_WEB_URL belum diatur pada file .env. '
        'Isi dengan URL web SI PARIK, misalnya https://domain.vercel.app',
      );
    }
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  /// Web OAuth Client ID untuk Google Sign-In Android.
  /// Nilai ini BUKAN secret dan menggunakan nama variabel yang sama dengan GOOGLE_CLIENT_ID di Vercel.
  static String get googleClientId {
    final value = (dotenv.env['GOOGLE_CLIENT_ID'] ?? '').trim();
    if (value.isEmpty) {
      throw StateError(
        'GOOGLE_CLIENT_ID belum diatur pada file .env. '
        'Gunakan Web OAuth Client ID (*.apps.googleusercontent.com), bukan Android Client ID.',
      );
    }
    return value;
  }

  static const String sessionCookieName = 'appekraf_session';

  static String absoluteWebUrl(String value) {
    final v = value.trim();
    if (v.isEmpty) return '';
    if (v.startsWith('http://') || v.startsWith('https://')) return v;
    if (!v.startsWith('/')) return v;
    return '$secureWebBaseUrl$v';
  }
}
