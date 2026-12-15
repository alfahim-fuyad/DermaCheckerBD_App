/// Prediction service — GET/POST /api/predictions/… (history, upload,
/// detail, PDF, delete, clear) + GET /api/classes/.
library;

import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/utils/parse.dart';
import '../models/prediction_models.dart';

class PredictionService {
  PredictionService(this._client);

  final ApiClient _client;

  /// GET /api/predictions/ — filters: q, class, since, until.
  Future<PredictionHistory> history({
    required String token,
    String? query,
    String? classCode,
    String? since,
    String? until,
  }) async {
    final data = await _client.get(
      '/api/predictions/',
      token: token,
      query: {
        if (query != null && query.isNotEmpty) 'q': query,
        if (classCode != null && classCode.isNotEmpty) 'class': classCode,
        if (since != null && since.isNotEmpty) 'since': since,
        if (until != null && until.isNotEmpty) 'until': until,
      },
    );
    return PredictionHistory.fromJson(data);
  }

  /// GET /api/predictions/<reference_id>/.
  Future<PredictionRecord> detail({
    required String token,
    required String referenceId,
  }) async {
    final data = await _client.get(
      '/api/predictions/$referenceId/',
      token: token,
    );
    return PredictionRecord.fromJson(data);
  }

  /// POST /api/predictions/upload/ — multipart `image` + optional
  /// `image_name`. Runs the full real pipeline server-side:
  /// skin gate → wrong-input validation → image quality → ResNet50
  /// prediction → reliability check. Returns the saved record.
  Future<PredictionRecord> upload({
    required String token,
    required String filePath,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    final data = await _client.upload(
      '/api/predictions/upload/',
      token: token,
      filePath: filePath,
      field: 'image',
      fields: {if (imageName != null && imageName.isNotEmpty) 'image_name': imageName},
      onProgress: onProgress,
    );
    return PredictionRecord.fromJson(data);
  }

  /// GET /api/predictions/<ref>/pdf/ → binary PDF bytes.
  Future<List<int>> pdfBytes({
    required String token,
    required String referenceId,
    String language = 'en',
  }) async {
    final resp = await _client.dio.get(
      '/api/predictions/$referenceId/pdf/',
      options: Options(
        responseType: ResponseType.bytes,
        headers: {
          'Authorization': 'Token $token',
          'Accept-Language': language,
        },
      ),
    );
    return (resp.data as List).cast<int>();
  }

  /// DELETE /api/predictions/<ref>/delete/.
  Future<void> delete({
    required String token,
    required String referenceId,
  }) async {
    await _client.delete(
      '/api/predictions/$referenceId/delete/',
      token: token,
    );
  }

  /// POST /api/predictions/clear/ → deletes every record of the user.
  Future<int> clearAll({required String token}) async {
    final data = await _client.post('/api/predictions/clear/', token: token);
    return asInt((data as Map)['count']);
  }

  /// GET /api/classes/ — the 7 classes (public).
  Future<List<ClassInfo>> classes() async {
    final data = await _client.get('/api/classes/');
    return (data['classes'] as List? ?? const [])
        .map(ClassInfo.fromJson)
        .toList(growable: false);
  }
}
