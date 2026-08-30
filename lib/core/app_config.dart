import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'SI PARIK BANGKA';
  static const String regionName = 'Kabupaten Bangka';

  static const String _r2ProxyPath = '/api/uploads/r2';
  static const String _defaultR2Prefix = 'appekraf';

  // Public Development URL R2 yang memang pernah tersimpan pada data SI PARIK.
  // Dipakai hanya sebagai fallback apabila proxy Next.js/Vercel gagal dimuat
  // oleh Image.network di perangkat Flutter. Tidak mengandung credential/secret.
  static const String _legacyR2PublicBaseUrl =
      'https://pub-42413f4e4d54427ea9c35210b03f3539.r2.dev';
  static const Set<String> _managedR2ImageResources = {
    'berita',
    'acara',
    'tempat-wisata',
    'hotel',
    'kuliner',
    'satwa-endemik',
    'deteksi',
  };

  /// Database utama tetap dibaca/ditulis langsung memakai Firebase SDK.
  /// URL web hanya dipakai untuk operasi server-side yang tidak aman dilakukan
  /// langsung dari APK, seperti login berbasis node `pengguna`, penerbitan
  /// Firebase custom token, upload/delete file Cloudflare R2, proxy baca R2,
  /// dan endpoint administrasi yang membutuhkan secret server.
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
  /// Nilai ini BUKAN secret dan menggunakan nama variabel yang sama dengan
  /// GOOGLE_CLIENT_ID di Vercel.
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

  /// URL publik untuk gambar direktori yang berasal dari file pengajuan.
  /// Endpoint web akan memverifikasi bahwa record sudah Disetujui sebelum
  /// mengembalikan file R2, sehingga aman dipakai di beranda tanpa login.
  static String publicDirectoryImageUrl(String type, Object? id) {
    final normalizedType = type.trim().toLowerCase();
    final numericId = int.tryParse('${id ?? ''}');
    if (!{'ekraf', 'sdm', 'komunitas'}.contains(normalizedType) ||
        numericId == null ||
        numericId <= 0) {
      return '';
    }
    return Uri.parse('$secureWebBaseUrl/api/public/direktori/image')
        .replace(queryParameters: {
          'type': normalizedType,
          'id': '$numericId',
        })
        .toString();
  }

  /// Mendeteksi referensi file yang berasal dari storage pengajuan privat.
  /// Public directory tidak boleh memakai /api/uploads/r2/submission secara
  /// langsung karena endpoint tersebut memang membutuhkan sesi login.
  static bool isSubmissionR2Reference(String value) {
    final v = value.trim();
    if (v.isEmpty) return false;
    String decoded = v;
    try {
      decoded = Uri.decodeComponent(v);
    } on FormatException {
      // Tetap gunakan string asli.
    }
    return decoded.contains('/api/uploads/r2/submission') ||
        decoded.contains('appekraf/pengajuan/') ||
        decoded.contains('/pengajuan/ekraf/') ||
        decoded.contains('/pengajuan/sdm/') ||
        decoded.contains('/pengajuan/komunitas/');
  }

  /// Menghasilkan URL yang aman dipakai oleh Image.network().
  ///
  /// Bentuk referensi gambar R2 yang didukung:
  /// - /api/uploads/r2?key=appekraf%2Fberita%2F...
  /// - https://xxxx.r2.dev/appekraf/berita/...
  /// - https://xxxx.r2.cloudflarestorage.com/.../appekraf/berita/...
  /// - appekraf/berita/2026/08/file.jpg
  ///
  /// Semua referensi R2 terkelola diubah menjadi proxy web SI PARIK supaya
  /// Flutter tidak perlu mengakses endpoint development/private R2 secara
  /// langsung. URL HTTPS biasa (Google avatar/CDN lain) tetap dipakai apa adanya.
  static String absoluteWebUrl(String value) {
    final v = value.trim();
    if (v.isEmpty || v.toLowerCase() == 'null') return '';

    final r2Key = _managedR2ImageKeyFromReference(v);
    if (r2Key != null) return r2ImageProxyUrl(r2Key);

    final parsed = Uri.tryParse(v);
    if (parsed != null && parsed.hasScheme &&
        (parsed.scheme == 'http' || parsed.scheme == 'https')) {
      return v;
    }

    final base = secureWebBaseUrl;
    if (v.startsWith('/')) return '$base$v';
    return '$base/$v';
  }

  /// Daftar kandidat URL untuk gambar. Untuk object R2, aplikasi mencoba
  /// proxy web SI PARIK terlebih dahulu lalu Public Development URL R2.
  /// Ini membuat gambar tetap tampil bila salah satu jalur mengalami masalah
  /// TLS, redirect, atau respons gateway pada perangkat tertentu.
  static List<String> imageCandidates(String value) {
    final v = value.trim();
    if (v.isEmpty || v.toLowerCase() == 'null') return const [];

    final candidates = <String>[];
    void add(String candidate) {
      final c = candidate.trim();
      if (c.isNotEmpty && !candidates.contains(c)) candidates.add(c);
    }

    final key = _managedR2ImageKeyFromReference(v);
    if (key != null) {
      add(r2ImageProxyUrl(key));

      // Bila database masih menyimpan r2.dev, pertahankan URL aslinya sebagai
      // fallback sebelum menggunakan hostname legacy yang diketahui project.
      final uri = Uri.tryParse(v);
      final host = uri?.host.toLowerCase() ?? '';
      if (uri != null && uri.hasScheme &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          (host == 'r2.dev' || host.endsWith('.r2.dev'))) {
        add(v);
      }

      add(_r2PublicUrlForKey(key));
      return candidates;
    }

    add(absoluteWebUrl(v));
    return candidates;
  }

  static String _r2PublicUrlForKey(String key) {
    final normalized = _normalizeManagedR2Key(key);
    if (normalized == null) return '';
    final encodedPath = normalized
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');
    return '$_legacyR2PublicBaseUrl/$encodedPath';
  }

  /// Membentuk URL absolut ke proxy gambar R2 pada Next.js SI PARIK.
  static String r2ImageProxyUrl(String key) {
    final normalized = _normalizeManagedR2Key(key);
    if (normalized == null) return '';
    final base = secureWebBaseUrl;
    return Uri.parse('$base$_r2ProxyPath')
        .replace(queryParameters: {'key': normalized})
        .toString();
  }

  static String? _managedR2ImageKeyFromReference(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;

    // Raw key atau key dengan leading slash.
    final rawKey = _normalizeManagedR2Key(trimmed);
    if (rawKey != null) return rawKey;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    // Proxy internal aplikasi, baik relatif maupun URL absolut.
    if (uri.path == _r2ProxyPath) {
      final key = uri.queryParameters['key'];
      return key == null ? null : _normalizeManagedR2Key(key);
    }

    final host = uri.host.toLowerCase();
    final isR2Dev = host == 'r2.dev' || host.endsWith('.r2.dev');
    final isR2Storage = host == 'r2.cloudflarestorage.com' ||
        host.endsWith('.r2.cloudflarestorage.com');

    if (isR2Dev || isR2Storage) {
      final decodedPath = _decodePath(uri.path);
      if (decodedPath == null) return null;

      // r2.dev umumnya langsung /appekraf/resource/...
      final direct = _normalizeManagedR2Key(decodedPath);
      if (direct != null) return direct;

      // S3 endpoint dapat memiliki segmen bucket sebelum object key.
      final marker = '$_defaultR2Prefix/';
      final index = decodedPath.indexOf(marker);
      if (index >= 0) {
        return _normalizeManagedR2Key(decodedPath.substring(index));
      }
    }

    return null;
  }

  static String? _normalizeManagedR2Key(String value) {
    final decoded = _decodePath(value);
    if (decoded == null) return null;

    final key = decoded.replaceFirst(RegExp(r'^/+'), '').trim();
    if (key.isEmpty || key.contains('\\')) return null;

    final parts = key.split('/');
    if (parts.length < 3) return null;
    if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      return null;
    }
    if (parts[0] != _defaultR2Prefix) return null;
    if (!_managedR2ImageResources.contains(parts[1])) return null;
    return key;
  }

  static String? _decodePath(String value) {
    try {
      var decoded = value.trim();
      // decodeComponent juga menangani object key yang disimpan sebagai
      // appekraf%2Fberita%2F... tanpa merusak slash yang sudah normal.
      decoded = Uri.decodeComponent(decoded);
      return decoded;
    } on FormatException {
      return null;
    }
  }
}
