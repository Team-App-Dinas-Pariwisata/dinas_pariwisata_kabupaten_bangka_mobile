import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/app_user.dart';
import 'app_config.dart';
import 'mobile_session_store.dart';

class SecureWebServiceException implements Exception {
  final String message;
  const SecureWebServiceException(this.message);
  @override
  String toString() => message;
}

class SecureLoginResult {
  final String sessionToken;
  final String firebaseCustomToken;
  final AppUser user;

  const SecureLoginResult({
    required this.sessionToken,
    required this.firebaseCustomToken,
    required this.user,
  });
}


class R2UploadReference {
  final String key;
  final String url;

  const R2UploadReference({required this.key, required this.url});
}

class SecureWebService {
  SecureWebService._();
  static final SecureWebService instance = SecureWebService._();

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = AppConfig.secureWebBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      throw const SecureWebServiceException(
        'SI_PARIK_WEB_URL belum diisi pada file .env. Isi URL web/Vercel SI PARIK untuk login dan upload Cloudflare R2.',
      );
    }
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Map<String, String> _headers({bool json = false}) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (json) headers['Content-Type'] = 'application/json';
    final token = MobileSessionStore.instance.webSessionToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
      headers['Cookie'] = '${AppConfig.sessionCookieName}=$token';
    }
    return headers;
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) body = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SecureWebServiceException(
        '${body['message'] ?? 'Permintaan ke layanan SI PARIK gagal (${response.statusCode}).'}',
      );
    }
    return body;
  }

  Future<SecureLoginResult> loginStaff(String email, String password, String role) async {
    final response = await http.post(
      _uri('/api/mobile/auth/login'),
      headers: _headers(json: true),
      body: jsonEncode({'email': email.trim(), 'password': password, 'role': role}),
    );
    final body = _decode(response);
    final userMap = body['user'] is Map ? Map<String, dynamic>.from(body['user'] as Map) : <String, dynamic>{};
    final sessionToken = '${body['token'] ?? ''}';
    final firebaseCustomToken = '${body['firebaseCustomToken'] ?? ''}';
    if (sessionToken.isEmpty || firebaseCustomToken.isEmpty || userMap.isEmpty) {
      throw const SecureWebServiceException('Respons login belum memuat token sesi Firebase yang diperlukan. Pastikan web Next.js sudah menggunakan paket terbaru dan sudah dideploy.');
    }
    return SecureLoginResult(
      sessionToken: sessionToken,
      firebaseCustomToken: firebaseCustomToken,
      user: AppUser.fromJson(userMap),
    );
  }

  Future<SecureLoginResult> loginGoogle(String idToken) async {
    final response = await http.post(
      _uri('/api/mobile/auth/google'),
      headers: _headers(json: true),
      body: jsonEncode({'idToken': idToken}),
    );
    final body = _decode(response);
    final userMap = body['user'] is Map ? Map<String, dynamic>.from(body['user'] as Map) : <String, dynamic>{};
    final sessionToken = '${body['token'] ?? ''}';
    final firebaseCustomToken = '${body['firebaseCustomToken'] ?? ''}';
    if (sessionToken.isEmpty || firebaseCustomToken.isEmpty || userMap.isEmpty) {
      throw const SecureWebServiceException('Respons Google login belum memuat token sesi Firebase yang diperlukan. Pastikan web Next.js sudah menggunakan paket terbaru dan sudah dideploy.');
    }
    return SecureLoginResult(
      sessionToken: sessionToken,
      firebaseCustomToken: firebaseCustomToken,
      user: AppUser.fromJson(userMap),
    );
  }

  Future<R2UploadReference> uploadImageToR2Detailed(File file, String resource) async {
    if (!await file.exists()) throw const SecureWebServiceException('File yang dipilih tidak ditemukan.');
    final endpoint = _uri('/api/mobile/uploads/r2');
    final request = http.MultipartRequest('POST', endpoint);
    request.headers.addAll(_headers());
    request.fields['resource'] = resource;
    request.files.add(await http.MultipartFile.fromPath(
      'image',
      file.path,
      contentType: _mediaType(file.path),
    ));
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 404) {
      throw SecureWebServiceException(
        'Endpoint upload R2 belum tersedia di server: $endpoint. '
        'Deploy paket Next.js terbaru yang menyertakan route /api/mobile/uploads/r2.',
      );
    }
    final body = _decode(response);
    final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : <String, dynamic>{};
    final url = '${data['storageUrl'] ?? data['url'] ?? ''}'.trim();
    final key = '${data['key'] ?? ''}'.trim();
    if (url.isEmpty) throw const SecureWebServiceException('Cloudflare R2 tidak mengembalikan URL file.');
    return R2UploadReference(key: key, url: url);
  }

  Future<String> uploadImageToR2(File file, String resource) async {
    return (await uploadImageToR2Detailed(file, resource)).url;
  }

  Future<String> uploadSubmissionToR2(File file, String type, String field) async {
    if (!await file.exists()) throw const SecureWebServiceException('File pengajuan tidak ditemukan.');
    final request = http.MultipartRequest('POST', _uri('/api/mobile/uploads/r2/submission'));
    request.headers.addAll(_headers());
    request.fields['type'] = type;
    request.fields['field'] = field;
    request.files.add(await http.MultipartFile.fromPath(
      'file',
      file.path,
      contentType: _mediaType(file.path),
    ));
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response);
    final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : <String, dynamic>{};
    final url = '${data['storageUrl'] ?? data['url'] ?? ''}'.trim();
    if (url.isEmpty) throw const SecureWebServiceException('Cloudflare R2 tidak mengembalikan URL file pengajuan.');
    return url;
  }

  Future<Map<String, dynamic>> deleteSubmissionWithFiles(String type, dynamic id) async {
    final response = await http.delete(
      _uri('/api/mobile/submissions'),
      headers: _headers(json: true),
      body: jsonEncode({'type': type, 'id': id}),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> deleteDetectionWithImage(dynamic id) async {
    final response = await http.delete(
      _uri('/api/mobile/detections'),
      headers: _headers(json: true),
      body: jsonEncode({'id': id}),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String phone,
    String currentPassword = '',
    String newPassword = '',
  }) async {
    final response = await http.patch(
      _uri('/api/account'),
      headers: _headers(json: true),
      body: jsonEncode({
        'name': name.trim(),
        'phone': phone.trim(),
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );
    return _decode(response);
  }

  Future<List<Map<String, dynamic>>> adminUsers() async {
    final response = await http.get(_uri('/api/admin/users'), headers: _headers());
    final body = _decode(response);
    final rows = body['data'] is List ? body['data'] as List : const [];
    return rows.whereType<Map>().map((x) => Map<String, dynamic>.from(x)).toList();
  }

  Future<Map<String, dynamic>> createStaff({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String status,
  }) async {
    final response = await http.post(
      _uri('/api/admin/users'),
      headers: _headers(json: true),
      body: jsonEncode({'name': name, 'email': email, 'phone': phone, 'password': password, 'status': status}),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> updateStaff({
    required int id,
    required String name,
    required String email,
    required String phone,
    required String status,
    String password = '',
  }) async {
    final response = await http.patch(
      _uri('/api/admin/users'),
      headers: _headers(json: true),
      body: jsonEncode({'id': id, 'name': name, 'email': email, 'phone': phone, 'password': password, 'status': status}),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> deleteStaff(int id) async {
    final response = await http.delete(
      _uri('/api/admin/users'),
      headers: _headers(json: true),
      body: jsonEncode({'id': id}),
    );
    return _decode(response);
  }

  MediaType _mediaType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    if (lower.endsWith('.gif')) return MediaType('image', 'gif');
    if (lower.endsWith('.avif')) return MediaType('image', 'avif');
    if (lower.endsWith('.pdf')) return MediaType('application', 'pdf');
    return MediaType('image', 'jpeg');
  }
}
