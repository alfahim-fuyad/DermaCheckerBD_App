/// Education (Skin Health Library), doctors finder, dashboard and
/// questionnaire services — public/mobile-API surfaces.
library;

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/app_models.dart';
import 'web_flow_service.dart';

class EducationService {
  EducationService(this._client);

  final ApiClient _client;

  /// GET /api/education/ — full library (classes + articles).
  Future<EducationIndex> index() async {
    final data = await _client.get('/api/education/');
    return EducationIndex.fromJson(data);
  }

  /// GET /api/education/classes/<code>/.
  Future<EducationClass> classDetail(String code) async {
    final data = await _client.get('/api/education/classes/$code/');
    return EducationClass.fromJson((data as Map)['info']);
  }

  /// GET /api/education/articles/<slug>/.
  Future<EducationArticle> article(String slug) async {
    final data = await _client.get('/api/education/articles/$slug/');
    return EducationArticle.fromJson((data as Map)['article']);
  }
}

class DoctorsService {
  DoctorsService(this._client);

  final ApiClient _client;

  /// POST /api/doctors/search/ — Geoapify-backed, server-side key.
  Future<DoctorSearchResult> search({
    required double latitude,
    required double longitude,
    int radiusKm = 5,
    bool dermatologistsOnly = false,
  }) async {
    final data = await _client.post('/api/doctors/search/', data: {
      'latitude': latitude,
      'longitude': longitude,
      'radius_km': radiusKm,
      'dermatologists_only': dermatologistsOnly,
    });
    return DoctorSearchResult.fromJson(data);
  }

  /// POST /api/doctors/geocode/ — manual location lookup ("Dhaka").
  Future<List<GeocodeMatch>> geocode(String query) async {
    final data = await _client.post('/api/doctors/geocode/', data: {
      'query': query,
    });
    return ((data as Map)['matches'] as List? ?? const [])
        .map(GeocodeMatch.fromJson)
        .toList(growable: false);
  }
}

class DashboardService {
  DashboardService(this._client);

  final ApiClient _client;

  /// GET /api/dashboard/ — real stats, 7-day counts, class distribution,
  /// recent predictions.
  Future<DashboardData> load({required String token}) async {
    final data = await _client.get('/api/dashboard/', token: token);
    return DashboardData.fromJson(data);
  }
}

class QuestionnaireService {
  QuestionnaireService(this._client);

  final ApiClient _client;

  final WebFlowService _web = WebFlowService();

  /// POST /api/questionnaire/ — the ABCDE + ugly-duckling self-assessment.
  /// Body: any subset of the 10 question ids with "yes"|"no"|"unsure".
  Future<({List<QuestionnaireQuestion> questions, QuestionnaireResult result})>
      evaluate({
    required Map<String, String> answers,
    String language = 'en',
  }) async {
    try {
      final data = await _client.post(
        '/api/questionnaire/',
        data: answers,
        headers: {
          'Accept-Language': language == 'bn' ? 'bn' : 'en',
        },
      );
      final map = data as Map;
      return (
        questions: (map['questions'] as List? ?? const [])
            .map(QuestionnaireQuestion.fromJson)
            .toList(growable: false),
        result: QuestionnaireResult.fromJson(map['result']),
      );
    } on ApiException catch (e) {
      if (e.isServerError || e.isNotFound) {
        // The JSON endpoint currently answers 500 server-side (verified
        // live — every payload shape crashes it). The website's own
        // /warning-signs/ form runs the SAME scoring, so drive that and
        // parse its result block. The screen supplies its own question
        // texts, so `questions` staying empty is invisible.
        final map = await _web.questionnaireEvaluateRaw(
          answers: answers,
          language: language,
        );
        return (
          questions: const <QuestionnaireQuestion>[],
          result: QuestionnaireResult.fromJson(map),
        );
      }
      rethrow;
    }
  }
}
