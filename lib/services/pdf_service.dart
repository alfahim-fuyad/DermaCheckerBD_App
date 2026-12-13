/// PDF download + viewing: saves reports from the backend to the app's
/// documents directory and opens the in-app viewer screen.
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';

class PdfService {
  PdfService(this._client);

  final ApiClient _client;

  /// Downloads `path` (already prefixed, e.g. /api/predictions/<ref>/pdf/)
  /// into the documents dir and returns the local file path.
  Future<String> download({
    required String token,
    required String path,
    required String fileName,
    void Function(int received, int total)? onProgress,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final savePath = '${dir.path}/$fileName';
    await _client.dio.download(
      AppConfig.baseUrl + path,
      savePath,
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Authorization': 'Token $token'},
      ),
      onReceiveProgress: onProgress,
    );
    return savePath;
  }

  /// Saves raw bytes (e.g. from ext tracker PDF) and returns the path.
  Future<String> saveBytes(List<int> bytes, String fileName) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
