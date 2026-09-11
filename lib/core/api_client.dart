import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'app_config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final Dio dio = Dio(BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 25),
    sendTimeout: const Duration(seconds: 25),
    headers: const {'Accept': 'application/json'},
    validateStatus: (status) => status != null && status < 600,
  ))..interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'session_token');
        if (token != null && token.isNotEmpty) {
          options.headers['Cookie'] = 'appekraf_session=$token';
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        if ((response.statusCode ?? 500) >= 400) {
          final data = response.data;
          final message = data is Map
              ? '${data['message'] ?? data['error'] ?? 'Permintaan gagal.'}'
              : 'Permintaan gagal.';
          return handler.reject(
            DioException(
              requestOptions: response.requestOptions,
              response: response,
              error: ApiException(message, statusCode: response.statusCode),
              type: DioExceptionType.badResponse,
            ),
          );
        }
        handler.next(response);
      },
    ));

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await dio.get(path, queryParameters: query);
      return response.data;
    } on DioException catch (e) {
      throw _asApiException(e);
    }
  }

  Future<dynamic> post(String path, {dynamic data}) async {
    try {
      final response = await dio.post(path, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _asApiException(e);
    }
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    try {
      final response = await dio.patch(path, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _asApiException(e);
    }
  }

  Future<dynamic> delete(String path, {dynamic data, Map<String, dynamic>? query}) async {
    try {
      final response = await dio.delete(path, data: data, queryParameters: query);
      return response.data;
    } on DioException catch (e) {
      throw _asApiException(e);
    }
  }

  Future<dynamic> multipart(String path, FormData formData, {bool patchMethod = false}) async {
    try {
      final response = patchMethod
          ? await dio.patch(path, data: formData)
          : await dio.post(path, data: formData);
      return response.data;
    } on DioException catch (e) {
      throw _asApiException(e);
    }
  }

  ApiException _asApiException(DioException e) {
    if (e.error is ApiException) return e.error as ApiException;
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      return ApiException('${data['message']}', statusCode: e.response?.statusCode);
    }
    return ApiException(
      e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout
          ? 'Tidak dapat terhubung ke server ${AppConfig.apiBaseUrl}.'
          : 'Terjadi kesalahan jaringan.',
      statusCode: e.response?.statusCode,
    );
  }
}
