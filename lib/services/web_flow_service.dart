/// Website HTML-flow service — drives the site's OWN /predict/, /reliability/
/// and /multi/ pages (session + CSRF, the exact mechanism the forgot-password
/// flow already uses) and parses their report markup into the same models the
/// /api/ext/… JSON endpoints produce.
///
/// WHY THIS EXISTS: those JSON endpoints live in the optional backend
/// extension module (backend_extensions/mobile_ext). When that module is not
/// deployed on the host (404/501), the pages below STILL run the full real
/// pipeline (skin gate → wrong-input → image quality → ResNet50 model →
/// reliability) for every visitor — the same pages every website guest uses —
/// so the app falls back to them instead of reporting the feature as
/// temporarily unavailable. All parsing anchors on data-i18n attribute NAMES,
/// data-* attributes and CSS classes, never on translated text, so the parser
/// works in every language the site serves.
library;

import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:meta/meta.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_constants.dart';
import '../core/network/api_exception.dart';

class WebFlowService {
  String get _base => AppConfig.baseUrl;

  Dio? _dio;

  /// Dedicated session client — cookie jar (anonymous session + csrftoken),
  /// generous timeouts (free-tier hosts cold-start slowly).
  Dio _flow() {
    if (_dio != null) return _dio!;
    final dio = Dio(BaseOptions(
      baseUrl: _base,
      followRedirects: true,
      // Every handler inspects the status code itself.
      validateStatus: (_) => true,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 240),
      sendTimeout: const Duration(seconds: 120),
      headers: {'Accept': 'text/html, */*', 'Accept-Language': 'en'},
    ));
    dio.interceptors.add(CookieManager(CookieJar()));
    _dio = dio;
    return dio;
  }

  // ------------------------------------------------------------- http core

  /// One warm-up retry on 5xx / transient network errors — the free-tier
  /// host frequently 500s or stalls on the very first request after idle.
  Future<Response<dynamic>> _send(
      Future<Response<dynamic>> Function() fn) async {
    Object? last;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final resp = await fn();
        final status = resp.statusCode ?? 0;
        if (status >= 500 && attempt == 0) {
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        return resp;
      } on DioException catch (e) {
        last = e;
        final retriable = e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError;
        if (!retriable || attempt == 1) break;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    if (last is DioException) {
      throw ApiException(
        statusCode: 0,
        code: 'network',
        message: 'No internet connection. Check your network and try again.',
      );
    }
    throw ApiException(
      statusCode: 502,
      message: 'The server had a problem. Please try again later.',
    );
  }

  static final RegExp _csrfInput = RegExp(
    'name=["\']csrfmiddlewaretoken["\'] value=["\']([^"\']+)["\']',
    multiLine: true,
  );

  /// GET a page and return (csrf token, html).
  Future<(String, String)> _getForm(String path,
      {Map<String, dynamic>? query}) async {
    final resp = await _send(
      () => _flow().get(path, queryParameters: query),
    );
    final status = resp.statusCode ?? 0;
    final html = resp.data?.toString() ?? '';
    if (status < 200 || status >= 300) {
      throw ApiException(
        statusCode: status <= 0 ? 502 : status,
        message: 'Could not reach the analysis service. Please try again later.',
      );
    }
    final csrf = _csrfInput.firstMatch(html)?.group(1);
    if (csrf == null || csrf.isEmpty) {
      throw ApiException(
        statusCode: 502,
        message:
            'Could not start the analysis session. Please try again later.',
      );
    }
    return (csrf, html);
  }

  /// POST the multipart form (CSRF + Referer exactly like the browser) and
  /// return the final response (redirects already followed).
  Future<Response<dynamic>> _postForm({
    required String path,
    required String csrf,
    required String fileField,
    required List<String> filePaths,
    Map<String, String> fields = const {},
  }) async {
    final form = FormData();
    form.fields.add(MapEntry('csrfmiddlewaretoken', csrf));
    fields.forEach((k, v) => form.fields.add(MapEntry(k, v)));
    for (final p in filePaths) {
      form.files.add(MapEntry(fileField, await MultipartFile.fromFile(p)));
    }
    final resp = await _send(
      () => _flow().post(
            path,
            data: form,
            options: Options(headers: {'Referer': _base + path}),
          ),
    );
    final status = resp.statusCode ?? 0;
    final html = resp.data?.toString() ?? '';
    if (status < 200 || status >= 400) {
      throw ApiException(
        statusCode: status <= 0 ? 502 : status,
        message: 'The analysis could not be started right now. Please try again.',
      );
    }
    // The pages render an "Upload rejected" block with the server's own
    // message when the skin gate / upload validation stops the pipeline.
    if (isRejected(html)) {
      throw ApiException(
        statusCode: 400,
        code: 'non_skin_image',
        message: serverMessage(html) ??
            'This image could not be analyzed. Please upload a clear photo of a skin lesion.',
      );
    }
    return resp;
  }

  // ------------------------------------------------------------ feature API

  /// Guest analysis through the site's own /predict/ page. The response is
  /// the same PredictionRecord-shaped data the /api/ext/guest/predict/
  /// endpoint builds (temporary: nothing reaches the user's account; the
  /// site stores it under the anonymous session exactly like it does for
  /// every website guest).
  Future<dynamic> guestPredictRaw({
    required String filePath,
    String? imageName,
  }) async {
    final (csrf, _) = await _getForm('/predict/');
    final fields = <String, String>{
      if ((imageName ?? '').trim().isNotEmpty)
        'image_name': imageName!.trim(),
    };
    final resp = await _postForm(
      path: '/predict/',
      csrf: csrf,
      fileField: 'image',
      filePaths: [filePath],
      fields: fields,
    );
    final html = resp.data?.toString() ?? '';
    final ref = _refFromUrl.firstMatch(resp.realUri.path)?.group(1) ??
        _refFromUrl.firstMatch(html)?.group(1) ??
        '';
    if (ref.isEmpty) {
      throw ApiException(
        statusCode: 502,
        message:
            'The analysis finished but its report could not be opened. Please try again.',
      );
    }
    final map = parsePredictResult(html, ref);
    // Attach the full per-variant reliability report from the reliability
    // page of the SAME saved analysis (the site links it as
    // /reliability/?reference_id=<ref>). Falls back to the summary the
    // result page itself shows when that page cannot be read.
    map['reliability_report'] = await _reliabilityReportFor(
      ref,
      fallbackHtml: html,
      record: map,
    );
    return map;
  }

  /// Standalone reliability check through the site's own /reliability/ page
  /// — the exact ReliabilityService the extension endpoint would reuse.
  Future<Map<String, dynamic>> reliabilityCheckRaw(
      {required String filePath}) async {
    final (csrf, _) = await _getForm('/reliability/');
    final resp = await _postForm(
      path: '/reliability/',
      csrf: csrf,
      fileField: 'image',
      filePaths: [filePath],
    );
    final rep = parseReliabilityPage(resp.data?.toString() ?? '');
    if (rep == null) {
      throw ApiException(
        statusCode: 502,
        message:
            'The reliability check could not be read. Please try again.',
      );
    }
    return rep;
  }

  /// Multi-image comparison through the site's own /multi/ page — the exact
  /// MultiImageService logic (modal class, agreement, disagreeing images).
  Future<Map<String, dynamic>> multiCompareRaw(
      {required List<String> filePaths}) async {
    final (csrf, _) = await _getForm('/multi/');
    final resp = await _postForm(
      path: '/multi/',
      csrf: csrf,
      fileField: 'images',
      filePaths: filePaths,
    );
    final data = parseMultiPage(resp.data?.toString() ?? '');
    if (data['images'] is! List || (data['images'] as List).isEmpty) {
      throw ApiException(
        statusCode: 502,
        message:
            'The comparison finished but its report could not be read. Please try again.',
      );
    }
    return data;
  }

<<<<<<< HEAD
  // --------------------------------------------------------------- markers

  /// The pages render this marker (with the server message) when the upload
  /// is rejected by the skin gate / validation.
  @visibleForTesting
  static bool isRejected(String html) =>
      html.contains('data-i18n="upload.rejected"');
=======
  /// Warning-signs questionnaire through the site's own /warning-signs/
  /// page — the same scoring the /api/questionnaire/ endpoint would return.
  /// Unanswered questions are simply omitted (radios send nothing), exactly
  /// like the browser form, so partial answers (e.g. only ABCD) evaluate.
  Future<Map<String, dynamic>> questionnaireEvaluateRaw(
      {required Map<String, String> answers,
      String language = 'en'}) async {
    final (csrf, _) = await _getForm('/warning-signs/');
    final resp = await _send(
      () => _flow().post(
            '/warning-signs/',
            data: {'csrfmiddlewaretoken': csrf, ...answers},
            options: Options(
              headers: {
                'Referer': '$_base/warning-signs/',
                'Accept-Language': language == 'bn' ? 'bn' : 'en',
              },
              contentType: 'application/x-www-form-urlencoded',
            ),
          ),
    );
    final status = resp.statusCode ?? 0;
    if (status < 200 || status >= 400) {
      throw ApiException(
        statusCode: status <= 0 ? 502 : status,
        message:
            'The evaluation could not be started right now. Please try again.',
      );
    }
    final map = parseQuestionnaireResult(
      resp.data?.toString() ?? '',
      answers,
    );
    if (map == null) {
      throw ApiException(
        statusCode: 502,
        message:
            'The evaluation finished but its result could not be read. Please try again.',
      );
    }
    return map;
  }

  // --------------------------------------------------------------- markers

  /// The pages render this marker (with the server message) when the upload
  /// is rejected by the skin gate / validation. The predict + reliability
  /// pages use `upload.rejected`; the multi page uses
  /// `common.upload_rejected` — both carry the server message under
  /// `data-i18n-server`.
  @visibleForTesting
  static bool isRejected(String html) =>
      html.contains('data-i18n="upload.rejected"') ||
      html.contains('data-i18n="common.upload_rejected"');
>>>>>>> 89412ed (update version 1.2)

  /// The server's own message under the rejection marker (null when absent).
  @visibleForTesting
  static String? serverMessage(String html) {
    final m =
        RegExp(r'data-i18n-server[^>]*>([^<]+)<').firstMatch(html);
    final text = _unescape(m?.group(1) ?? '').trim();
    return text.isEmpty ? null : text;
  }

  static final RegExp _refFromUrl =
      RegExp(r'/predict/result/([A-Za-z0-9]{6,})/');

  // ------------------------------------------------- predict result parsing

  /// Parses the predict result page (the report the site serves at
  /// `/predict/result/REF/`) into the PredictionRecord JSON shape.
  @visibleForTesting
  static Map<String, dynamic> parsePredictResult(String html, String ref) {
    final text = _text(html);

    // Probabilities — ordered high → low; the first row is the prediction.
    final probs = <String, double>{};
    String topCode = '';
    String topName = '';
    double topConf = 0;
    for (final chunk in html.split('class="probability-row"').skip(1)) {
      final code = RegExp(r'<code>([A-Za-z]+)</code>').firstMatch(chunk)?.group(1);
      final value = RegExp(r'class="probability-value">([\d.]+)\s*%')
          .firstMatch(chunk)
          ?.group(1);
      if (code == null || value == null) continue;
      final pct = double.tryParse(value) ?? 0;
      probs[code.toLowerCase()] = pct / 100;
      if (topCode.isEmpty) {
        topCode = code.toLowerCase();
        topConf = pct / 100;
        final name = RegExp(
                r'data-i18n="class-name\.[a-z]+"[^>]*>([^<]+)<')
            .firstMatch(chunk)
            ?.group(1);
        topName = _unescape(name ?? '').trim();
      }
    }

    // Report header fallbacks (report-class-code / confidence).
    final headerCode =
        RegExp(r'class="report-class-code">([^<]+)<').firstMatch(html)?.group(1);
    if (topCode.isEmpty && headerCode != null) {
      topCode = headerCode.trim().toLowerCase();
      topConf = double.tryParse(
              RegExp(r'class="report-confidence">\s*<strong>([\d.]+)\s*%')
                      .firstMatch(html)
                      ?.group(1) ??
                  '') ??
          0;
    }

    // Category (report-category category-benign / data-i18n-category).
    final category = (RegExp(r'data-i18n-category="([a-z ]+)"').firstMatch(html)
                ?.group(1) ??
            RegExp(r'report-category\s+category-([a-z ]+)"')
                .firstMatch(html)
                ?.group(1) ??
            '')
        .trim();

    // Image quality report.
    final score = double.tryParse(
            RegExp(r'data-i18n-param-score="([\d.]+)"').firstMatch(html)?.group(1) ??
                RegExp(r'--quality-score:\s*([\d.]+)\s*%')
                    .firstMatch(html)
                    ?.group(1) ??
                '') ??
        0;
    final checks = <Map<String, dynamic>>[];
    List<int> imageSize = const [];
    // Split on the check container only — never on quality-check-icon /
    // quality-check-list which share the class prefix.
    for (final chunk in html.split(RegExp('class="quality-check[ "]')).skip(1)) {
      final failed = chunk.trimLeft().startsWith('is-failed');
      final name =
          RegExp(r'data-quality-name="(\w+)"').firstMatch(chunk)?.group(1) ?? '';
      final label = RegExp(r'data-i18n="quality\.label\.(\w+)"[^>]*>([^<]+)<')
          .firstMatch(chunk)
          ?.group(2);
      final message =
          RegExp(r'data-quality-message="([^"]*)"').firstMatch(chunk)?.group(1);
      final suggestion = RegExp(r'data-quality-suggestion="([^"]*)"')
          .firstMatch(chunk)
          ?.group(1);
      if (name.isEmpty) continue;
      if (name == 'resolution' && imageSize.isEmpty) {
        final size =
            RegExp(r'(\d{2,5})x(\d{2,5})').firstMatch(_text(message ?? ''));
        if (size != null) {
          imageSize = [
            int.tryParse(size.group(1) ?? '') ?? 0,
            int.tryParse(size.group(2) ?? '') ?? 0,
          ];
        }
      }
      checks.add({
        'name': name,
        'label': _unescape(label ?? name),
        'passed': !failed,
        'value': null,
        'message': _unescape(message ?? ''),
        'suggestion': _unescape(suggestion ?? ''),
      });
    }

    // Image name (report caption) — fallback to what was submitted.
    final imageName = _unescape(
            RegExp(r'class="report-image-caption">\s*<span>([^<]+)</span>')
                    .firstMatch(html)
                    ?.group(1) ??
                '')
        .trim();

    // Backend line on the report ("Inference backend keras").
    final backend =
        RegExp(r'Inference backend\s+([A-Za-z0-9_.\-]+)').firstMatch(text)?.group(1) ?? '';

    return {
      'reference_id': ref,
      'image_name': imageName,
      'patient_name': '',
      'predicted_class': topCode,
      'predicted_name': topName,
      'category': category,
      'confidence': topConf,
      'confidence_percent': double.parse((topConf * 100).toStringAsFixed(2)),
      'probabilities': probs,
      'backend': backend,
      'quality_report': {
        'overall_score': score,
        'suitable': checks.isNotEmpty && checks.every((c) => c['passed'] == true),
        'checks': checks,
        'suggestions': checks
            .map((c) => c['suggestion'] as String)
            .where((s) => s.isNotEmpty)
            .toList(),
        'image_size': imageSize,
      },
      'wrong_input_report': {
        // The pipeline accepted the upload (skin gate + validation passed),
        // which is what these fields assert.
        'is_valid_image': true,
        'looks_like_skin': true,
        'warning': '',
        'details': '',
        'suggestions': [],
      },
      'review_status': 'pending',
      'review_date': null,
      'image_url': '',
      'pdf_url': '',
      'created_at': _parseReportDate(text),
      // Guest Mode markers — nothing about this analysis reaches the
      // signed-in data of any account.
      'temporary': true,
      'guest_mode': true,
    };
  }

  /// "Reference BBAC144641FE88BC · Dec 16, 2026 · 09:34" → ISO datetime.
  static String _parseReportDate(String text) {
    final m = RegExp(
            r'Reference\s+[A-Z0-9]{6,}\s*·\s*([A-Za-z]{3})\s+(\d{1,2}),\s+(\d{4})\s*·\s*(\d{1,2}):(\d{2})')
        .firstMatch(text);
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    if (m != null) {
      final month = months[m.group(1)!.toLowerCase()];
      final day = int.tryParse(m.group(2) ?? '') ?? 1;
      final year = int.tryParse(m.group(3) ?? '') ?? 0;
      final hour = int.tryParse(m.group(4) ?? '') ?? 0;
      final minute = int.tryParse(m.group(5) ?? '') ?? 0;
      if (month != null && year > 2000) {
        return DateTime(year, month, day, hour, minute).toIso8601String();
      }
    }
    return DateTime.now().toIso8601String();
  }

  // ------------------------------------------------------ reliability pages

  /// Full reliability report from /reliability/ (POST result or
  /// `?reference_id=REF`): stat blocks + original banner + variant table.
  /// Returns null when the page carries no report (form only).
  @visibleForTesting
  static Map<String, dynamic>? parseReliabilityPage(String html) {
    double agreement = -1;
    double originalConf = -1;
    int flippedCount = -1;
    for (final chunk in html.split('class="stat-block').skip(1)) {
      // stat-value may nest a badge span (modal class) — capture the raw
      // block and strip tags instead of requiring flat text.
      final valueHtml = RegExp(r'class="stat-value">(.*?)</div>', dotAll: true)
          .firstMatch(chunk)
          ?.group(1);
      final valueText = valueHtml == null ? '' : _text(valueHtml);
      final label = RegExp(r'data-i18n="(rel\.stability|rel\.original_confidence|rel\.flipped_variants)"')
          .firstMatch(chunk)
          ?.group(1);
      if (label == 'rel.stability') {
        agreement = double.tryParse(valueText.replaceAll('%', '').trim()) ?? -1;
      } else if (label == 'rel.original_confidence') {
        originalConf = double.tryParse(valueText.trim()) ?? -1;
      } else if (label == 'rel.flipped_variants') {
        flippedCount = int.tryParse(valueText.trim()) ?? -1;
      }
    }
    if (agreement < 0) return null; // no report on this page

    // Original prediction banner.
    String code = '';
    String name = '';
    String category =
        RegExp(r'class="result-banner\s+([a-z ]+)"').firstMatch(html)?.group(1) ?? '';
    final bannerTitle =
        RegExp(r'class="banner-title">([^<]+)<').firstMatch(html)?.group(1);
    if (bannerTitle != null) {
      final parts = bannerTitle.split(RegExp(r'\s+—\s+|\s+-\s+'));
      if (parts.isNotEmpty) code = parts.first.trim().toLowerCase();
      if (parts.length > 1) name = _unescape(parts.sublist(1).join(' - ')).trim();
    }
    if (originalConf < 0) {
      originalConf = double.tryParse(RegExp(
              r'Confidence:</span>\s*([\d.]+)')
          .firstMatch(html)
          ?.group(1) ??
          '') ??
      0;
    }

    // Variant table.
    final variants = <Map<String, dynamic>>[];
    final flips = <Map<String, dynamic>>[];
    final confs = <double>[];
    final tableStart = html.indexOf('rel.transform_results');
    if (tableStart >= 0) {
      final tableEnd = html.indexOf('</table>', tableStart);
      final table = html.substring(
          tableStart, tableEnd < 0 ? html.length : tableEnd);
      for (final row in table.split('<tr').skip(1)) {
        final tds = RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true)
            .allMatches(row)
            .map((m) => m.group(1) ?? '')
            .toList();
        if (tds.length < 3) continue;
        final isOriginalRow = row.contains('data-i18n="rel.original"');
        final rowCode = RegExp(r'<code>([A-Za-z]+)</code>')
                .firstMatch(tds.length > 1 ? tds[1] : '')
                ?.group(1)
                ?.toLowerCase() ??
            '';
        final rowConf =
            double.tryParse(_text(tds.length > 2 ? tds[2] : '')) ?? -1;
        final matches = tds.length > 3 && tds[3].contains('bg-success');
        if (isOriginalRow) {
          if (code.isEmpty && rowCode.isNotEmpty) code = rowCode;
          if (originalConf < 0 && rowConf >= 0) originalConf = rowConf;
          if (rowConf >= 0) confs.add(rowConf);
          continue;
        }
        final label = _unescape(_text(tds.first)).trim();
        if (label.isEmpty || rowCode.isEmpty || rowConf < 0) continue;
        confs.add(rowConf);
        variants.add({
          'transform': _machineTransform(label),
          'description': label,
          'prediction': {
            'predicted_class': rowCode,
            'predicted_name': _classNameFromRow(row),
            'category': '',
            'confidence': rowConf,
          },
        });
        if (!matches) {
          flips.add({'transform': _machineTransform(label), 'class': rowCode});
        }
      }
    }
    if (flippedCount > 0 && flips.isEmpty) {
      // Degraded page (no per-variant rows) — keep the reported count.
      for (var i = 0; i < flippedCount; i++) {
        flips.add({'transform': '', 'class': ''});
      }
    }

    return {
      'original': {
        'predicted_class': code,
        'predicted_name': name,
        'category': category.trim(),
        'confidence': originalConf < 0 ? 0 : originalConf,
        'probabilities': <String, double>{},
        'backend': '',
      },
      'variants': variants,
      'agreement_pct': agreement,
      'stable': agreement >= kStabilityThreshold,
      'stability_threshold': kStabilityThreshold,
      'flipped_classes': flips,
      'confidence_spread':
          confs.isEmpty ? 0.0 : confs.reduce((a, b) => a > b ? a : b) - confs.reduce((a, b) => a < b ? a : b),
    };
  }

  /// Reliability summary when only the /predict/ result page is available
  /// (the reference report could not be fetched). [record] is the parsed
  /// prediction itself — its header data fills the original-prediction card.
  @visibleForTesting
  static Map<String, dynamic> reliabilitySummaryFromResultPage(String html,
      {Map<String, dynamic>? record}) {
    double agreement = double.tryParse(RegExp(
            r'class="reliability-score">([\d.]+)\s*%')
        .firstMatch(html)
        ?.group(1) ??
        '') ??
        double.tryParse(RegExp(r'aria-valuenow="([\d.]+)"').firstMatch(html)?.group(1) ?? '') ??
        0;
    final origConfPct = double.tryParse(RegExp(
            r'<strong>([\d.]+)\s*%</strong>\s*<span data-i18n="result\.original_confidence"')
        .firstMatch(html)
        ?.group(1) ??
        '');
    final variantsTested = int.tryParse(RegExp(
            r'<strong>(\d+)</strong>\s*<span data-i18n="result\.variants_tested"')
        .firstMatch(html)
        ?.group(1) ??
        '') ??
        kReliabilityTransforms.length;
    final classChanges = int.tryParse(RegExp(
            r'<strong>(\d+)</strong>\s*<span data-i18n="result\.class_changes"')
        .firstMatch(html)
        ?.group(1) ??
        '') ??
        0;
    final isPass = html.contains('reliability-status is-pass');
    final isFail = html.contains('reliability-status is-fail');
    final variants = <Map<String, dynamic>>[];
    for (final t in kReliabilityTransforms.take(variantsTested)) {
      variants.add({
        'transform': t,
        'description': _transformLabel(t),
        // The result page reports the counts, not per-variant predictions.
        'prediction': <String, dynamic>{},
      });
    }
    return {
      'original': {
        'predicted_class': record?['predicted_class'] ?? '',
        'predicted_name': record?['predicted_name'] ?? '',
        'category': record?['category'] ?? '',
        'confidence': origConfPct != null ? origConfPct / 100 : record?['confidence'] ?? 0,
        'probabilities': const {},
        'backend': record?['backend'] ?? '',
      },
      'variants': variants,
      'agreement_pct': agreement,
      'stable': isPass ? true : (isFail ? false : agreement >= kStabilityThreshold),
      'stability_threshold': kStabilityThreshold,
      'flipped_classes': const [],
      'confidence_spread': 0.0,
      'class_changes': classChanges,
    };
  }

  /// Reliability report for a saved analysis: full table from
  /// `/reliability/?reference_id=REF`, else the result-page summary.
  Future<Map<String, dynamic>> _reliabilityReportFor(String ref,
      {required String fallbackHtml, Map<String, dynamic>? record}) async {
    try {
      final resp = await _send(
        () => _flow().get('/reliability/', queryParameters: {'reference_id': ref}),
      );
      final html = resp.data?.toString() ?? '';
      if ((resp.statusCode ?? 0) == 200 && !isRejected(html)) {
        final rep = parseReliabilityPage(html);
        if (rep != null) return rep;
      }
    } on ApiException {
      // fall through to the result-page summary
    }
    return reliabilitySummaryFromResultPage(fallbackHtml, record: record);
  }

  // ------------------------------------------------------------ multi page

  /// Parses the /multi/ result into the MultiImageReport JSON shape.
  @visibleForTesting
  static Map<String, dynamic> parseMultiPage(String html) {
    double agreement = 0;
    String modal = '';
    String modalCategory = '';
    int disagreeing = -1;
    for (final chunk in html.split('class="stat-block').skip(1)) {
      // stat-value may nest a badge span (modal class) — capture the raw
      // block and strip tags instead of requiring flat text.
      final valueHtml = RegExp(r'class="stat-value">(.*?)</div>', dotAll: true)
          .firstMatch(chunk)
          ?.group(1);
      final valueText = valueHtml == null ? '' : _text(valueHtml);
      final label = RegExp(
              r'data-i18n="(mi\.agreement|mi\.modal_class|mi\.disagreeing)"')
          .firstMatch(chunk)
          ?.group(1);
      if (label == 'mi.agreement') {
        agreement = double.tryParse(valueText.replaceAll('%', '').trim()) ?? 0;
      } else if (label == 'mi.modal_class') {
        modal = RegExp(r'class-code-badge[^>]*>([A-Za-z]+)<')
                .firstMatch(chunk)
                ?.group(1)
                ?.toLowerCase() ??
            '';
        modalCategory = RegExp(r'class-code-badge--([a-z ]+)"')
                .firstMatch(chunk)
                ?.group(1) ??
            '';
      } else if (label == 'mi.disagreeing') {
        disagreeing = int.tryParse(valueText.trim()) ?? -1;
      }
    }

    // Per-image prediction cards.
    final rows = <Map<String, dynamic>>[];
    final perImageStart = html.indexOf('mi.per_image');
    if (perImageStart >= 0) {
      final segment = html.substring(perImageStart);
      final sectionEnd = segment.indexOf('mi.recommendation');
      final cards = segment
          .substring(0, sectionEnd < 0 ? segment.length : sectionEnd)
          .split('class="app-card p-3"')
          .skip(1);
      for (final chunk in cards) {
        final index = int.tryParse(RegExp(
                r'mi\.image_num">Image #</span>\s*(\d+)')
            .firstMatch(chunk)
            ?.group(1) ?? '') ??
            0;
        final code = RegExp(r'class-code-badge[^>]*>([A-Za-z]+)<')
            .firstMatch(chunk)
            ?.group(1)
            ?.toLowerCase() ??
            '';
        final name = RegExp(r'data-i18n="class-name\.[a-z]+"[^>]*>([^<]+)<')
            .firstMatch(chunk)
            ?.group(1);
        final conf = double.tryParse(RegExp(
                r'Confidence:</span>\s*([\d.]+)')
            .firstMatch(chunk)
            ?.group(1) ?? '') ??
            0;
        if (code.isEmpty) continue;
        rows.add({
          'index': index > 0 ? index - 1 : rows.length,
          'image_id': '',
          'prediction': {
            'predicted_class': code,
            'predicted_name': _unescape(name ?? '').trim(),
            'category': '',
            'confidence': conf,
          },
          'agrees': !chunk.contains('mi.disagrees'),
          'file_name': '',
        });
      }
    }

    // Recommendation line.
    final recommendation = _unescape(RegExp(
            r'mi\.recommendation">[^<]*</strong>\s*<p[^>]*>([^<]+)<')
        .firstMatch(html)
        ?.group(1) ?? '')
        .trim();

    final disagreeCount = disagreeing >= 0
        ? disagreeing
        : rows.where((r) => r['agrees'] == false).length;

    return {
      'images': rows,
      'modal_class': modal,
      'modal_name': _classNameFromText(html, modal),
      'agreement_pct': agreement,
      'disagreeing_images': rows
          .where((r) => r['agrees'] == false)
          .take(disagreeCount)
          .toList(),
      'significant_disagreement':
          rows.length >= 2 && agreement < kMultiImageDisagreementThreshold,
      'recommendation': recommendation,
      'modal_category': modalCategory,
    };
  }

<<<<<<< HEAD
=======
  // ------------------------------------------------- questionnaire parsing

  /// Red-flag question ids of the backend questionnaire (the 'RF' group).
  static const _redFlagIds = [
    'bleeding',
    'pain_itch',
    'non_healing',
    'new_after_40',
  ];

  /// Parses the /warning-signs/ result block into the
  /// QuestionnaireResult JSON shape. Returns null when the page carries no
  /// result (form only). [answers] supplies the red-flag ids that were
  /// answered "yes" — the web page reports only the count.
  @visibleForTesting
  static Map<String, dynamic>? parseQuestionnaireResult(
      String html, Map<String, String> answers) {
    if (!html.contains('data-i18n="q.result"')) return null;

    // Concern level — semantic risk key with the badge colour as fallback.
    var level = '';
    final risk = RegExp(r'data-i18n="risk\.([a-z_]+)"').firstMatch(html);
    if (risk != null) {
      final key = risk.group(1)!.toLowerCase();
      if (key.contains('high') || key.contains('urgent')) {
        level = 'high';
      } else if (key.contains('moderate') || key.contains('elevated')) {
        level = 'moderate';
      } else if (key.contains('low') || key.contains('minimal')) {
        level = 'low';
      }
    }
    if (level.isEmpty) {
      final badge = RegExp(r'bg-(danger|warning|success)').firstMatch(html);
      level = switch (badge?.group(1)) {
        'danger' => 'high',
        'warning' => 'moderate',
        _ => 'low',
      };
    }

    // Scored line: "Scored 4 / 14 on ABCDE …".
    final score = RegExp(
            r'data-i18n="q\.scored">[^<]*</span>\s*([\d.]+)\s*/\s*([\d.]+)')
        .firstMatch(html);
    final totalScore = double.tryParse(score?.group(1) ?? '') ?? 0;
    final maxScore = double.tryParse(score?.group(2) ?? '') ?? 0;

    // Red-flag count ("· 2 red flag(s) triggered") — the web page reports
    // only the count, so the ids are derived from the red-flag questions
    // answered "yes" (the documented RF group).
    final yesRedFlags = _redFlagIds
        .where((id) => answers[id]?.toLowerCase() == 'yes')
        .toList();
    final flagsShown =
        int.tryParse(RegExp(r'(\d+)\s*<span data-i18n="q\.red_flag_triggered"')
                .firstMatch(html)
                ?.group(1) ??
            '') ??
        0;
    final redFlags = yesRedFlags.isNotEmpty
        ? yesRedFlags
        : List.filled(flagsShown, 'red flag');

    // Recommendations list.
    final recs = <String>[];
    final recStart = html.indexOf('data-i18n="q.recommendations"');
    if (recStart >= 0) {
      final ulStart = html.indexOf('<ul', recStart);
      final ulEnd = html.indexOf('</ul>', recStart);
      if (ulStart >= 0 && ulEnd > ulStart) {
        for (final m in RegExp(r'<li[^>]*>(.*?)</li>', dotAll: true)
            .allMatches(html.substring(ulStart, ulEnd))) {
          final item = _unescape(_text(m.group(1) ?? '')).trim();
          if (item.isNotEmpty) recs.add(item);
        }
      }
    }

    return {
      'concern_level': level,
      'total_score': totalScore.round(),
      'max_score': maxScore.round(),
      'red_flags_triggered': redFlags,
      'recommendations': recs,
      'answered_yes': [
        for (final e in answers.entries)
          if (e.value.toLowerCase() == 'yes') e.key,
      ],
      'answered_no': [
        for (final e in answers.entries)
          if (e.value.toLowerCase() == 'no') e.key,
      ],
    };
  }

>>>>>>> 89412ed (update version 1.2)
  // ------------------------------------------------------------- utilities

  /// Strip tags → single-space text (attributes survive as text).
  static String _text(String html) {
    var s = html
        .replaceAll(RegExp(r'<script.*?</script>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<style.*?</style>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    s = _unescape(s);
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _unescape(String s) {
    var out = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    const named = {
      '&quot;': '"',
      '&lt;': '<',
      '&gt;': '>',
      '&#x27;': "'",
      '&#39;': "'",
      '&nbsp;': ' ',
    };
    named.forEach((k, v) => out = out.replaceAll(k, v));
    return out.replaceAll('&amp;', '&');
  }

  /// "Brightness +15%" → the machine transform name the service uses.
  static String _machineTransform(String label) {
    final l = label.toLowerCase();
    if (l.contains('brightness') && l.contains('-')) return 'brightness_down';
    if (l.contains('brightness')) return 'brightness_up';
    if (l.contains('contrast') && l.contains('-')) return 'contrast_down';
    if (l.contains('contrast')) return 'contrast_up';
    if (l.contains('rotat') || l.contains('°')) return 'slight_rotation';
    if (l.contains('mirror') || l.contains('flip')) return 'mirror';
    return label;
  }

  /// Machine transform → the site's display label.
  static String _transformLabel(String machine) {
    switch (machine) {
      case 'brightness_up':
        return 'Brightness +15%';
      case 'brightness_down':
        return 'Brightness -15%';
      case 'contrast_up':
        return 'Contrast +15%';
      case 'contrast_down':
        return 'Contrast -15%';
      case 'slight_rotation':
        return 'Rotate 5°';
      case 'mirror':
        return 'Mirror';
    }
    return machine;
  }

  /// Class name for a code from the page's class-name spans (fallback: '').
  static String _classNameFromRow(String row) =>
      _unescape(RegExp(r'data-i18n="class-name\.[a-z]+"[^>]*>([^<]+)<')
              .firstMatch(row)
              ?.group(1) ?? '')
          .trim();

  static String _classNameFromText(String html, String code) {
    if (code.isEmpty) return '';
    return _unescape(RegExp('data-i18n="class-name\\.$code"[^>]*>([^<]+)<')
            .firstMatch(html)
            ?.group(1) ?? '')
        .trim();
  }
}
