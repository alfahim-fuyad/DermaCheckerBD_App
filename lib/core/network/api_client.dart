/// Centralized Dio client for the existing Django `/api/` surface.
///
/// - DRF token auth (`Authorization: Token <key>`) via flutter_secure_storage.
/// - Session-expiration handling: 401 clears credentials and notifies.
/// - Request timeouts, multipart uploads with progress and mapped errors.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

/// Global callback wired by the auth controller so a 401 mid-session logs
/// the user out consistently.
typedef OnUnauthorized = Future<void> Function();

class ApiClient {
  ApiClient() {
    _dio.options
      ..baseUrl = AppConfig.baseUrl
      ..connectTimeout = AppConfig.connectTimeout
      ..receiveTimeout = AppConfig.receiveTimeout
      ..sendTimeout = AppConfig.uploadTimeout
      ..headers['Accept'] = 'application/json'
      ..validateStatus = (status) => status != null && status < 500;
  }

  final Dio _dio = Dio(BaseOptions());
  OnUnauthorized? onUnauthorized;

  /// Riverpod provider — the single Dio client used by every service.
  /// `onUnauthorized` is wired by the auth controller so a mid-session 401
  /// logs the user out consistently.
  static final Provider<ApiClient> provider = Provider<ApiClient>((ref) {
    return ApiClient();
  });

  Dio get dio => _dio;

  void setAuthHeader(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Token $token';
    }
  }

  Options _options({
    String? token,
    Map<String, dynamic>? headers,
  }) {
    final h = <String, dynamic>{...?headers};
    if (token != null && token.isNotEmpty) {
      h['Authorization'] = 'Token $token';
    }
    return Options(headers: h);
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    String? token,
    String? overrideBase,
  }) async {
    return _run(
      () => _dio.get(
        path,
        queryParameters: query,
        options: _options(token: token),
      ),
      overrideBase: overrideBase,
    );
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    String? token,
    String? overrideBase,
    Map<String, dynamic>? headers,
  }) async {
    return _run(
      () => _dio.post(
        path,
        data: data,
        options: _options(token: token, headers: headers),
      ),
      overrideBase: overrideBase,
    );
  }

  Future<dynamic> put(
    String path, {
    Object? data,
    String? token,
  }) async {
    return _run(
      () => _dio.put(path, data: data, options: _options(token: token)),
    );
  }

  Future<dynamic> patch(
    String path, {
    Object? data,
    String? token,
  }) async {
    return _run(
      () => _dio.patch(path, data: data, options: _options(token: token)),
    );
  }

  Future<dynamic> delete(
    String path, {
    Object? data,
    String? token,
  }) async {
    return _run(
      () => _dio.delete(path, data: data, options: _options(token: token)),
    );
  }

  /// Multipart image upload with optional progress callback.
  /// `field` is the multipart field name the backend expects ("image").
  Future<dynamic> upload(
    String path, {
    required String filePath,
    String field = 'image',
    Map<String, String> fields = const {},
    String? token,
    void Function(int sent, int total)? onProgress,
    String? overrideBase,
  }) async {
    final form = FormData();
    form.files.add(
      MapEntry(
        field,
        await MultipartFile.fromFile(filePath),
      ),
    );
    fields.forEach((key, value) => form.fields.add(MapEntry(key, value)));
    return _run(
      () => _dio.post(
        path,
        data: form,
        options: _options(token: token),
      ),
      overrideBase: overrideBase,
      onProgress: onProgress,
    );
  }

  /// Download a binary response (PDF reports) to a file.
  Future<String> downloadTo(
    String path,
    String savePath, {
    String? token,
    String? overrideBase,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      await _dio.download(
        (overrideBase ?? AppConfig.baseUrl) + path,
        savePath,
        options: Options(headers: _options(token: token).headers)
          ..responseType = ResponseType.bytes,
        onReceiveProgress: onProgress,
      );
      return savePath;
    } on DioException catch (e) {
      throw _mapDio(e);
    }
  }

  Future<dynamic> _run(
    Future<Response<dynamic>> Function() fn, {
    String? overrideBase,
    void Function(int, int)? onProgress,
  }) async {
    Response<dynamic>? resp;
    try {
      resp = await fn();
    } on DioException catch (e) {
      final mapped = _mapDio(e, overrideBase: overrideBase);
      if (mapped.statusCode == 401 && onUnauthorized != null) {
        await onUnauthorized!();
      }
      throw mapped;
    }
    final status = resp.statusCode ?? 0;
    if (status >= 200 && status < 300) return resp.data;
    final mapped = _fromResponse(resp);
    if (mapped.statusCode == 401 && onUnauthorized != null) {
      await onUnauthorized!();
    }
    throw mapped;
  }

  ApiException _fromResponse(Response<dynamic> resp) {
    final status = resp.statusCode ?? 0;
    return DioErrorAdapter(statusCode: status, data: resp.data).toException();
  }

  ApiException _mapDio(DioException e, {String? overrideBase}) {
    final resp = e.response;
    if (resp != null) {
      return DioErrorAdapter(
        statusCode: resp.statusCode ?? 0,
        data: resp.data,
      ).toException();
    }
    final network = switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'The request timed out. The server may be waking up — try again.',
      DioExceptionType.connectionError =>
        'No internet connection. Check your network and try again.',
      _ => 'Network error: ${e.message ?? 'unknown'}',
    };
    return ApiException(
      statusCode: 0,
      code: 'network',
      message: network,
    );
  }
}

/// Minimal Ref placeholder (no longer needed but kept out of the public API).

/// Convenience JSON decode for string payloads.
dynamic decodeJson(dynamic data) {
  if (data is String && data.isNotEmpty) {
    try {
      return jsonDecode(data);
    } catch (_) {
      return data;
    }
  }
  return data;
}
