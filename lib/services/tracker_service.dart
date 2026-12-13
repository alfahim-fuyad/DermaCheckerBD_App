/// Tracker service — /api/tracker/… (lesion records + follow-up photos).
library;

import '../core/network/api_client.dart';
import '../models/app_models.dart';

class TrackerService {
  TrackerService(this._client);

  final ApiClient _client;

  /// GET /api/tracker/ — newest first.
  Future<List<LesionRecord>> list({required String token}) async {
    final data = await _client.get('/api/tracker/', token: token);
    return (data as List? ?? const [])
        .map(LesionRecord.fromJson)
        .toList(growable: false);
  }

  /// POST /api/tracker/ — JSON create (optionally multipart with `image`).
  Future<LesionRecord> create({
    required String token,
    String? label,
    String? bodyLocation,
    String? notes,
    String? filePath,
    String? photoNote,
    void Function(int sent, int total)? onProgress,
  }) async {
    dynamic data;
    if (filePath != null) {
      data = await _client.upload(
        '/api/tracker/',
        token: token,
        filePath: filePath,
        field: 'image',
        fields: {
          if (label != null && label.isNotEmpty) 'label': label,
          if (bodyLocation != null && bodyLocation.isNotEmpty)
            'body_location': bodyLocation,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
          if (photoNote != null && photoNote.isNotEmpty) 'note': photoNote,
        },
        onProgress: onProgress,
      );
    } else {
      data = await _client.post(
        '/api/tracker/',
        token: token,
        data: {
          if (label != null && label.isNotEmpty) 'label': label,
          if (bodyLocation != null && bodyLocation.isNotEmpty)
            'body_location': bodyLocation,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
    }
    return LesionRecord.fromJson(data);
  }

  /// GET /api/tracker/<lesion_id>/.
  Future<LesionRecord> detail({
    required String token,
    required String lesionId,
  }) async {
    final data = await _client.get('/api/tracker/$lesionId/', token: token);
    return LesionRecord.fromJson(data);
  }

  /// DELETE /api/tracker/<lesion_id>/.
  Future<void> delete({
    required String token,
    required String lesionId,
  }) async {
    await _client.delete('/api/tracker/$lesionId/', token: token);
  }

  /// POST /api/tracker/<lesion_id>/photos/ — multipart image.
  Future<FollowUpPhoto> addPhoto({
    required String token,
    required String lesionId,
    required String filePath,
    String? capturedAt,
    String? note,
    void Function(int sent, int total)? onProgress,
  }) async {
    final data = await _client.upload(
      '/api/tracker/$lesionId/photos/',
      token: token,
      filePath: filePath,
      field: 'image',
      fields: {
        if (capturedAt != null && capturedAt.isNotEmpty)
          'captured_at': capturedAt,
        if (note != null && note.isNotEmpty) 'note': note,
      },
      onProgress: onProgress,
    );
    return FollowUpPhoto.fromJson(data);
  }

  /// DELETE /api/tracker/<lesion_id>/photos/<photo_id>/delete/.
  Future<void> deletePhoto({
    required String token,
    required String lesionId,
    required int photoId,
  }) async {
    await _client.delete(
      '/api/tracker/$lesionId/photos/$photoId/delete/',
      token: token,
    );
  }
}
