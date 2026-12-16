/// Backend-extension service: JSON endpoints for the website features the
/// mobile API does not expose (multi-image compare, standalone reliability
/// check, standalone photo-quality check, lesion PDF, Google token exchange).
///
/// These endpoints are provided by the OPTIONAL Django extension module
/// shipped in `backend_extensions/` (see docs/BACKEND_EXTENSIONS.md). When it
/// is not deployed the service FALLS BACK to the website's own /predict/,
/// /reliability/ and /multi/ pages (see web_flow_service.dart) — they run the
/// identical pipeline server-side and are open to every visitor, so the
/// features keep working instead of surfacing "temporarily unavailable".
library;

import 'package:dio/dio.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/app_models.dart';
import '../models/prediction_models.dart';
import 'web_flow_service.dart';

/// Raised when neither the backend extension NOR the website fallback can
/// serve the feature.
class ExtensionUnavailable implements Exception {
  ExtensionUnavailable(this.feature);

  final String feature;

  /// User-facing message — deliberately FRIENDLY and free of any technical
  /// details (module names, endpoints, deployment state). Screens translate
  /// via `ext.unavailable` when a BuildContext is available; this English
  /// text is the safety net for places without one.
  String get message =>
      'This feature is temporarily unavailable. Please try again in a little while.';
}

class ExtService {
  ExtService(this._client);

  final ApiClient _client;

  /// Website HTML-flow fallback (same pipeline, session + CSRF).
  final WebFlowService _web = WebFlowService();

  String get _extBase => AppConfig.extBaseUrl;

  ApiException? _unavailable(ApiException e) {
    if (e.isNotFound || e.statusCode == 501 || e.statusCode == 503 && e.code == 'not_implemented') {
      return e;
    }
    return null;
  }

  /// POST /api/ext/multi/compare/ — multipart field `images` (2–6 files).
  Future<MultiImageReport> compare({
    required List<String> filePaths,
    String? token,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final form = FormData();
      for (final path in filePaths) {
        form.files.add(MapEntry('images', await MultipartFile.fromFile(path)));
      }
      final data = await _client.post(
        '/api/ext/multi/compare/',
        data: form,
        token: token,
        overrideBase: _extBase,
      );
      return MultiImageReport.fromJson(data);
    } on ApiException catch (e) {
      if (_unavailable(e) != null) {
        // Extension not deployed — the website's /multi/ page runs the exact
        // same MultiImageService comparison.
        return MultiImageReport.fromJson(
          await _web.multiCompareRaw(filePaths: filePaths),
        );
      }
      rethrow;
    }
  }

  /// POST /api/ext/reliability/check/ — multipart `image`.
  /// Reuses the backend ReliabilityService (skin gate + transforms).
  Future<dynamic> reliabilityCheck({
    required String filePath,
    String? token,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final data = await _client.upload(
        '/api/ext/reliability/check/',
        token: token,
        filePath: filePath,
        field: 'image',
        overrideBase: _extBase,
        onProgress: onProgress,
      );
      return data;
    } on ApiException catch (e) {
      if (_unavailable(e) != null) {
        // Extension not deployed — the website's /reliability/ page runs the
        // exact same ReliabilityService (skin gate + transforms).
        return await _web.reliabilityCheckRaw(filePath: filePath);
      }
      rethrow;
    }
  }

  /// POST /api/ext/quality/check/ — multipart `image`.
  /// Reuses ImageQualityService + optional enhancement, saves nothing.
  Future<dynamic> qualityCheck({
    required String filePath,
    String? token,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final data = await _client.upload(
        '/api/ext/quality/check/',
        token: token,
        filePath: filePath,
        field: 'image',
        overrideBase: _extBase,
        onProgress: onProgress,
      );
      return data;
    } on ApiException catch (e) {
      if (_unavailable(e) != null) throw ExtensionUnavailable('The Smart Photo Guide quality check');
      rethrow;
    }
  }

  /// POST /api/ext/guest/predict/ — multipart `image` (+ optional
  /// `image_name`). Guest Mode pipeline: the SAME real services the
  /// logged-in upload runs (skin gate → wrong-input → quality → model
  /// prediction → reliability), but the backend SAVES NOTHING — no
  /// record, no image file, no tracker row. The returned record is
  /// `temporary: true` and lives only in the app's in-memory guest
  /// session until the app is closed or the user signs in.
  Future<PredictionRecord> guestPredict({
    required String filePath,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final data = await _client.upload(
        '/api/ext/guest/predict/',
        token: null,
        filePath: filePath,
        field: 'image',
        fields: {
          if (imageName != null && imageName.isNotEmpty)
            'image_name': imageName,
        },
        overrideBase: _extBase,
        onProgress: onProgress,
      );
      return PredictionRecord.fromJson(data);
    } on ApiException catch (e) {
      if (_unavailable(e) != null) {
        // Extension not deployed — the website's /predict/ page runs the
        // same real pipeline for every visitor; the record stays temporary
        // (nothing reaches the signed-in account's data).
        return PredictionRecord.fromJson(
          await _web.guestPredictRaw(filePath: filePath, imageName: imageName),
        );
      }
      rethrow;
    }
  }

  /// GET /api/tracker/<lesion_id>/pdf/ — lesion summary PDF (the stub in the
  /// current mobile API returns 501; the extension implements it using the
  /// existing tracker PDF generator).
  Future<List<int>> trackerPdf({
    required String token,
    required String lesionId,
  }) async {
    try {
      final resp = await _client.dio.get(
        '/api/ext/tracker/$lesionId/pdf/',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Authorization': 'Token $token'},
        ),
      );
      return (resp.data as List).cast<int>();
    } on ApiException catch (e) {
      if (e.statusCode == 501 || e.isNotFound) {
        throw ExtensionUnavailable('The lesion PDF summary');
      }
      rethrow;
    }
  }
}
