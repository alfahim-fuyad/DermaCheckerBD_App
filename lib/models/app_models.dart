/// Dashboard, tracker, chatbot, education, doctors, questionnaire and
/// multi-image models (shapes follow the mobile API audit exactly).
library;

import '../core/utils/parse.dart';
import 'prediction_models.dart';

// ---------------------------------------------------------------- dashboard

class DashboardStats {
  const DashboardStats({
    this.totalPredictions = 0,
    this.trackedLesions = 0,
    this.reportsAvailable = 0,
  });

  final int totalPredictions;
  final int trackedLesions;
  final int reportsAvailable;

  factory DashboardStats.fromJson(dynamic json) {
    if (json is! Map) return const DashboardStats();
    // asInt() tolerates float/string payloads — a hard `as int` cast would
    // throw and the dashboard would report a network error instead.
    return DashboardStats(
      totalPredictions: asInt(json['total_predictions']),
      trackedLesions: asInt(json['tracked_lesions']),
      reportsAvailable: asInt(json['reports_available']),
    );
  }
}

class DailyCount {
  const DailyCount({required this.date, required this.count});

  final String date;
  final int count;

  factory DailyCount.fromJson(dynamic json) {
    if (json is! Map) return const DailyCount(date: '', count: 0);
    return DailyCount(
      date: (json['date'] ?? '').toString(),
      count: asInt(json['count']),
    );
  }
}

class ClassDistribution {
  const ClassDistribution({
    required this.code,
    required this.name,
    required this.category,
    required this.count,
  });

  final String code;
  final String name;
  final String category;
  final int count;

  factory ClassDistribution.fromJson(dynamic json) {
    if (json is! Map) {
      return const ClassDistribution(code: '', name: '', category: '', count: 0);
    }
    return ClassDistribution(
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      count: asInt(json['count']),
    );
  }
}

class DashboardData {
  const DashboardData({
    this.stats = const DashboardStats(),
    this.dailyCounts = const [],
    this.classDistribution = const [],
    this.recentPredictions = const [],
  });

  final DashboardStats stats;
  final List<DailyCount> dailyCounts;
  final List<ClassDistribution> classDistribution;
  final List<PredictionRecord> recentPredictions;

  factory DashboardData.fromJson(dynamic json) {
    if (json is! Map) return const DashboardData();
    return DashboardData(
      stats: DashboardStats.fromJson(json['stats']),
      dailyCounts: (json['daily_counts'] as List? ?? const [])
          .map(DailyCount.fromJson)
          .toList(growable: false),
      classDistribution: (json['class_distribution'] as List? ?? const [])
          .map(ClassDistribution.fromJson)
          .toList(growable: false),
      recentPredictions: (json['recent_predictions'] as List? ?? const [])
          .map(PredictionRecord.fromJson)
          .toList(growable: false),
    );
  }
}

// ------------------------------------------------------------------ tracker

class FollowUpPhoto {
  const FollowUpPhoto({
    required this.id,
    required this.imageUrl,
    required this.capturedAt,
    this.note = '',
    this.createdAt = '',
  });

  final int id;
  final String imageUrl;
  final String capturedAt;
  final String note;
  final String createdAt;

  factory FollowUpPhoto.fromJson(dynamic json) {
    if (json is! Map) {
      return const FollowUpPhoto(id: 0, imageUrl: '', capturedAt: '');
    }
    return FollowUpPhoto(
      id: asInt(json['id']),
      imageUrl: (json['image_url'] ?? '').toString(),
      capturedAt: (json['captured_at'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class LesionRecord {
  const LesionRecord({
    required this.lesionId,
    this.label = 'Untitled lesion',
    this.bodyLocation = '',
    this.notes = '',
    this.photoCount = 0,
    this.photos = const [],
    this.pdfUrl = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  final String lesionId;
  final String label;
  final String bodyLocation;
  final String notes;
  final int photoCount;
  final List<FollowUpPhoto> photos;
  final String pdfUrl;
  final String createdAt;
  final String updatedAt;

  factory LesionRecord.fromJson(dynamic json) {
    if (json is! Map) return const LesionRecord(lesionId: '');
    return LesionRecord(
      lesionId: (json['lesion_id'] ?? '').toString(),
      label: (json['label'] ?? 'Untitled lesion').toString(),
      bodyLocation: (json['body_location'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      photoCount: asInt(json['photo_count']),
      photos: (json['photos'] as List? ?? const [])
          .map(FollowUpPhoto.fromJson)
          .toList(growable: false),
      pdfUrl: (json['pdf_url'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }
}

// ------------------------------------------------------------------ chatbot

class ChatFaq {
  const ChatFaq({required this.id, required this.question});

  final String id;
  final String question;

  factory ChatFaq.fromJson(dynamic json) {
    if (json is! Map) return const ChatFaq(id: '', question: '');
    return ChatFaq(
      id: (json['id'] ?? '').toString(),
      question: (json['question'] ?? '').toString(),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    this.provider = '',
    this.createdAt = '',
  });

  /// "user" | "model".
  final String role;
  final String content;
  final String provider;
  final String createdAt;

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(dynamic json) {
    if (json is! Map) return const ChatMessage(role: 'model', content: '');
    return ChatMessage(
      role: (json['role'] ?? 'model').toString(),
      content: (json['content'] ?? '').toString(),
      provider: (json['provider'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class ChatReply {
  const ChatReply({
    this.reply = '',
    this.offline = false,
    this.scope = 'public',
    this.authed = false,
    this.faqId = '',
    this.provider = '',
    this.faqs = const [],
  });

  final String reply;
  final bool offline;
  final String scope;
  final bool authed;
  final String faqId;
  final String provider;
  final List<ChatFaq> faqs;

  factory ChatReply.fromJson(dynamic json) {
    if (json is! Map) return const ChatReply();
    return ChatReply(
      reply: (json['reply'] ?? '').toString(),
      offline: json['offline'] == true,
      scope: (json['scope'] ?? 'public').toString(),
      authed: json['authed'] == true,
      faqId: (json['faq_id'] ?? '').toString(),
      provider: (json['provider'] ?? '').toString(),
      faqs: (json['faqs'] as List? ?? const [])
          .map(ChatFaq.fromJson)
          .toList(growable: false),
    );
  }
}

// ---------------------------------------------------------------- education

class EducationClass {
  const EducationClass({
    required this.code,
    required this.name,
    this.shortName = '',
    this.banglaName = '',
    this.category = '',
    this.overview = '',
    this.appearance = '',
    this.symptoms = '',
    this.care = '',
    this.whenToSeeDoctor = '',
    this.banglaSummary = '',
    this.references = const [],
  });

  final String code;
  final String name;
  final String shortName;
  final String banglaName;
  final String category;
  final String overview;
  final String appearance;
  final String symptoms;
  final String care;
  final String whenToSeeDoctor;
  final String banglaSummary;
  final List<List<String>> references;

  factory EducationClass.fromJson(dynamic json) {
    if (json is! Map) return const EducationClass(code: '', name: '');
    return EducationClass(
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      shortName: (json['short_name'] ?? '').toString(),
      banglaName: (json['bangla_name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      overview: (json['overview'] ?? '').toString(),
      appearance: (json['appearance'] ?? '').toString(),
      symptoms: (json['symptoms'] ?? '').toString(),
      care: (json['care'] ?? '').toString(),
      whenToSeeDoctor: (json['when_to_see_doctor'] ?? '').toString(),
      banglaSummary: (json['bangla_summary'] ?? '').toString(),
      references: (json['references'] as List? ?? const [])
          .map((pair) => (pair as List).map((e) => e.toString()).toList())
          .toList(growable: false),
    );
  }
}

class ArticleSection {
  const ArticleSection({required this.heading, required this.text});

  final String heading;
  final String text;

  factory ArticleSection.fromJson(dynamic json) {
    if (json is! Map) return const ArticleSection(heading: '', text: '');
    return ArticleSection(
      heading: (json['heading'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class EducationArticle {
  const EducationArticle({
    required this.slug,
    required this.title,
    this.summary = '',
    this.icon = '',
    this.body = const [],
    this.references = const [],
  });

  final String slug;
  final String title;
  final String summary;
  final String icon;
  final List<ArticleSection> body;
  final List<List<String>> references;

  factory EducationArticle.fromJson(dynamic json) {
    if (json is! Map) return const EducationArticle(slug: '', title: '');
    return EducationArticle(
      slug: (json['slug'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      icon: (json['icon'] ?? '').toString(),
      body: (json['body'] as List? ?? const [])
          .map(ArticleSection.fromJson)
          .toList(growable: false),
      references: (json['references'] as List? ?? const [])
          .map((pair) => (pair as List).map((e) => e.toString()).toList())
          .toList(growable: false),
    );
  }
}

class EducationIndex {
  const EducationIndex({
    this.classes = const [],
    this.articles = const [],
    this.language = 'en',
  });

  final List<EducationClass> classes;
  final List<EducationArticle> articles;
  final String language;

  factory EducationIndex.fromJson(dynamic json) {
    if (json is! Map) return const EducationIndex();
    return EducationIndex(
      classes: (json['classes'] as List? ?? const [])
          .map(EducationClass.fromJson)
          .toList(growable: false),
      articles: (json['articles'] as List? ?? const [])
          .map(EducationArticle.fromJson)
          .toList(growable: false),
      language: (json['language'] ?? 'en').toString(),
    );
  }
}

// ------------------------------------------------------------------ doctors

class DoctorFacility {
  const DoctorFacility({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceM,
    this.phone = '',
    this.website = '',
    this.isHospital = false,
    this.isClinic = false,
    this.isDermatologist = false,
    this.directionsUrl = '',
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double distanceM;
  final String phone;
  final String website;
  final bool isHospital;
  final bool isClinic;
  final bool isDermatologist;
  final String directionsUrl;

  factory DoctorFacility.fromJson(dynamic json) {
    if (json is! Map) {
      return const DoctorFacility(
          name: '', address: '', latitude: 0, longitude: 0, distanceM: 0);
    }
    double d(String key) =>
        json[key] is num ? (json[key] as num).toDouble() : 0;
    return DoctorFacility(
      name: (json['name'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      latitude: d('latitude'),
      longitude: d('longitude'),
      distanceM: d('distance_m'),
      phone: (json['phone'] ?? '').toString(),
      website: (json['website'] ?? '').toString(),
      isHospital: json['is_hospital'] == true,
      isClinic: json['is_clinic'] == true,
      isDermatologist: json['is_dermatologist'] == true,
      directionsUrl: (json['directions_url'] ?? '').toString(),
    );
  }
}

class DoctorSearchResult {
  const DoctorSearchResult({
    this.success = false,
    this.latitude = 0,
    this.longitude = 0,
    this.radiusKm = 5,
    this.facilities = const [],
    this.attribution = '',
    this.cached = false,
  });

  final bool success;
  final double latitude;
  final double longitude;
  final int radiusKm;
  final List<DoctorFacility> facilities;
  final String attribution;
  final bool cached;

  factory DoctorSearchResult.fromJson(dynamic json) {
    if (json is! Map) return const DoctorSearchResult();
    final centre = json['centre'];
    double d(String key) =>
        centre is Map && centre[key] is num ? (centre[key] as num).toDouble() : 0;
    return DoctorSearchResult(
      success: json['success'] == true,
      latitude: d('latitude'),
      longitude: d('longitude'),
      radiusKm: centre is Map && centre['radius_km'] is int
          ? centre['radius_km'] as int
          : 5,
      facilities: (json['facilities'] as List? ?? const [])
          .map(DoctorFacility.fromJson)
          .toList(growable: false),
      attribution: (json['attribution'] ?? '').toString(),
      cached: json['cached'] == true,
    );
  }
}

class GeocodeMatch {
  const GeocodeMatch({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;

  factory GeocodeMatch.fromJson(dynamic json) {
    if (json is! Map) {
      return const GeocodeMatch(name: '', latitude: 0, longitude: 0);
    }
    return GeocodeMatch(
      name: (json['name'] ?? '').toString(),
      latitude: json['latitude'] is num ? (json['latitude'] as num).toDouble() : 0,
      longitude:
          json['longitude'] is num ? (json['longitude'] as num).toDouble() : 0,
    );
  }
}

// ------------------------------------------------------------ questionnaire

class QuestionnaireQuestion {
  const QuestionnaireQuestion({
    required this.id,
    required this.label,
    required this.text,
    this.hint = '',
    this.weight = 0,
    this.redFlag = false,
  });

  final String id;
  final String label;
  final String text;
  final String hint;
  final int weight;
  final bool redFlag;

  factory QuestionnaireQuestion.fromJson(dynamic json) {
    if (json is! Map) {
      return const QuestionnaireQuestion(id: '', label: '', text: '');
    }
    return QuestionnaireQuestion(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      hint: (json['hint'] ?? '').toString(),
      weight: asInt(json['weight']),
      redFlag: json['red_flag'] == true,
    );
  }
}

class QuestionnaireResult {
  const QuestionnaireResult({
    this.concernLevel = 'low',
    this.totalScore = 0,
    this.maxScore = 0,
    this.redFlagsTriggered = const [],
    this.recommendations = const [],
    this.answeredYes = const [],
    this.answeredNo = const [],
  });

  final String concernLevel;
  final int totalScore;
  final int maxScore;
  final List<String> redFlagsTriggered;
  final List<String> recommendations;
  final List<String> answeredYes;
  final List<String> answeredNo;

  factory QuestionnaireResult.fromJson(dynamic json) {
    if (json is! Map) return const QuestionnaireResult();
    return QuestionnaireResult(
      concernLevel: (json['concern_level'] ?? 'low').toString(),
      totalScore: asInt(json['total_score']),
      maxScore: asInt(json['max_score']),
      redFlagsTriggered: (json['red_flags_triggered'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      recommendations: (json['recommendations'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      answeredYes: (json['answered_yes'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      answeredNo: (json['answered_no'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }
}

// -------------------------------------------------------------- multi-image

class MultiImageRow {
  const MultiImageRow({
    required this.index,
    this.imageId = '',
    this.className = '',
    this.classNameResolved = '',
    this.category = '',
    this.confidence = 0,
    this.agrees = true,
    this.fileName = '',
  });

  final int index;
  final String imageId;
  final String className;
  final String classNameResolved;
  final String category;
  final double confidence;
  final bool agrees;
  final String fileName;

  factory MultiImageRow.fromJson(dynamic json, {bool agrees = true}) {
    if (json is! Map) {
      return const MultiImageRow(index: 0);
    }
    final pred = json['prediction'];
    String cls = '';
    String name = '';
    String category = '';
    double conf = 0;
    if (pred is Map) {
      cls = (pred['predicted_class'] ?? '').toString();
      name = (pred['predicted_name'] ?? '').toString();
      category = (pred['category'] ?? '').toString();
      conf = pred['confidence'] is num ? (pred['confidence'] as num).toDouble() : 0;
    }
    return MultiImageRow(
      index: json['index'] is int ? json['index'] as int : 0,
      imageId: (json['image_id'] ?? json['image_name'] ?? '').toString(),
      className: cls,
      classNameResolved: name,
      category: category,
      confidence: conf,
      agrees: json['agrees'] is bool ? json['agrees'] as bool : agrees,
      fileName: (json['file_name'] ?? json['image_id'] ?? '').toString(),
    );
  }
}

class MultiImageReport {
  const MultiImageReport({
    this.rows = const [],
    this.modalClass = '',
    this.modalName = '',
    this.agreementPct = 0,
    this.disagreeingImages = const [],
    this.significantDisagreement = false,
    this.recommendation = '',
  });

  final List<MultiImageRow> rows;
  final String modalClass;
  final String modalName;
  final double agreementPct;
  final List<MultiImageRow> disagreeingImages;
  final bool significantDisagreement;
  final String recommendation;

  factory MultiImageReport.fromJson(dynamic json) {
    if (json is! Map) return const MultiImageReport();
    final rows = (json['images'] as List? ?? const [])
        .map((e) => MultiImageRow.fromJson(e))
        .toList(growable: false);
    return MultiImageReport(
      rows: rows,
      modalClass: (json['modal_class'] ?? '').toString(),
      modalName: (json['modal_name'] ?? '').toString(),
      agreementPct: (json['agreement_pct'] is num)
          ? (json['agreement_pct'] as num).toDouble()
          : 0,
      disagreeingImages: (json['disagreeing_images'] as List? ?? const [])
          .map((e) => MultiImageRow.fromJson(e, agrees: false))
          .toList(growable: false),
      significantDisagreement: json['significant_disagreement'] == true,
      recommendation: (json['recommendation'] ?? '').toString(),
    );
  }
}
