/// Typed API errors mapped from the backend's documented error responses
/// (`{"error": "<code>", "message": "<text>"}`, DRF field errors, 401/403…).
library;

class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    this.code,
    this.message,
    this.fieldErrors = const {},
  });

  final int statusCode;
  final String? code;
  final String? message;

  /// DRF-style validation errors: {"username": ["..."], "password": [...]}.
  final Map<String, List<String>> fieldErrors;

  bool get isAuthError => statusCode == 401 || statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isServerError => statusCode >= 500;
  bool get isNetworkError => statusCode == 0;

  String get userMessage {
    if (message != null && message!.isNotEmpty) return message!;
    if (fieldErrors.isNotEmpty) {
      return fieldErrors.values.expand((e) => e).join('\n');
    }
    return switch (statusCode) {
      401 => 'Authentication credentials were not provided.',
      403 => 'You do not have permission to perform this action.',
      404 => 'Not found.',
      >= 500 => 'The server had a problem. Please try again later.',
      0 => 'No internet connection. Check your network and try again.',
      _ => 'Something went wrong. Please try again.',
    };
  }

  factory ApiException.fromDio(Object error) {
    if (error is DioErrorAdapter) return error.toException();
    return ApiException(statusCode: 0, code: 'network', message: null);
  }

  @override
  String toString() => userMessage;
}

/// Indirection so this file does not need to import dio directly
/// (the api_client converts dio errors into this adapter).
class DioErrorAdapter {
  DioErrorAdapter({
    required this.statusCode,
    this.code,
    this.data,
  });

  final int statusCode;
  final String? code;
  final dynamic data;

  ApiException toException() {
    final (message, fields) = _parseData(data);
    return ApiException(
      statusCode: statusCode,
      code: code ?? _codeFromData(data),
      message: message,
      fieldErrors: fields,
    );
  }

  String? _codeFromData(dynamic data) {
    if (data is Map && data['error'] is String) return data['error'] as String;
    return null;
  }

  (String?, Map<String, List<String>>) _parseData(dynamic data) {
    if (data is! Map) return (null, const {});
    // App-style error envelope.
    if (data['message'] is String) return (data['message'] as String, const {});
    // DRF detail.
    if (data['detail'] is String) {
      return (data['detail'] as String, const {});
    }
    // DRF field errors.
    final fields = <String, List<String>>{};
    data.forEach((key, value) {
      if (value is List && value.isNotEmpty && key != 'error') {
        fields[key.toString()] =
            value.map((e) => e.toString()).toList(growable: false);
      }
    });
    if (fields.isNotEmpty) {
      final nonField = fields.remove('non_field_errors');
      return (nonField?.join(' '), fields);
    }
    return (null, const {});
  }
}
