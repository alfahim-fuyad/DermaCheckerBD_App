/// Prediction-domain models matching the backend serializers exactly:
/// PredictionRecordSerializer, ImageQualityReport.as_dict(),
/// ReliabilityReport.as_dict(), WrongInputReport.as_dict().
library;

import '../core/constants/app_constants.dart';
import '../core/utils/parse.dart';

class ClassInfo {
  const ClassInfo({required this.code, required this.name, this.category});

  final String code;
  final String name;
  final String? category;

  String get resolvedCategory => category ?? kHamClassCategory[code] ?? '';

  factory ClassInfo.fromJson(dynamic json) {
    if (json is! Map) return const ClassInfo(code: '', name: '');
    return ClassInfo(
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: json['category']?.toString(),
    );
  }
}

/// One quality check row (resolution, blur, brightness, exposure, aspect,
/// skin_plausibility).
class QualityCheck {
  const QualityCheck({
    required this.name,
    required this.label,
    required this.passed,
    this.value,
    this.message = '',
    this.suggestion = '',
  });

  final String name;
  final String label;
  final bool passed;
  final dynamic value;
  final String message;
  final String suggestion;

  factory QualityCheck.fromJson(dynamic json) {
    if (json is! Map) {
      return const QualityCheck(name: '', label: '', passed: false);
    }
    return QualityCheck(
      name: (json['name'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      passed: json['passed'] == true,
      value: json['value'],
      message: (json['message'] ?? '').toString(),
      suggestion: (json['suggestion'] ?? '').toString(),
    );
  }
}

class QualityReport {
  const QualityReport({
    this.overallScore = 0,
    this.suitable = false,
    this.checks = const [],
    this.suggestions = const [],
    this.imageSize = const [0, 0],
  });

  final double overallScore;
  final bool suitable;
  final List<QualityCheck> checks;
  final List<String> suggestions;
  final List<int> imageSize;

  bool get isEmpty => checks.isEmpty && overallScore == 0;

  factory QualityReport.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) return const QualityReport();
    return QualityReport(
      overallScore: (json['overall_score'] is num)
          ? (json['overall_score'] as num).toDouble()
          : 0,
      suitable: json['suitable'] == true,
      checks: (json['checks'] as List? ?? [])
          .map(QualityCheck.fromJson)
          .toList(growable: false),
      suggestions: (json['suggestions'] as List? ?? [])
          .map((e) => e.toString())
          .toList(growable: false),
      imageSize: (json['image_size'] as List? ?? const [])
          .map((e) => e is int ? e : 0)
          .toList(growable: false),
    );
  }
}

/// Prediction dict embedded in reliability variants + multi-image rows.
class ReliabilityPrediction {
  const ReliabilityPrediction({
    required this.predictedClass,
    required this.predictedName,
    required this.category,
    required this.confidence,
    this.probabilities = const {},
    this.backend = '',
    this.inputSize,
  });

  final String predictedClass;
  final String predictedName;
  final String category;
  final double confidence;
  final Map<String, double> probabilities;
  final String backend;
  final int? inputSize;

  factory ReliabilityPrediction.fromJson(dynamic json) {
    if (json is! Map) return const ReliabilityPrediction(predictedClass: '', predictedName: '', category: '', confidence: 0);
    final probs = <String, double>{};
    if (json['probabilities'] is Map) {
      (json['probabilities'] as Map).forEach((k, v) {
        if (v is num) probs[k.toString()] = v.toDouble();
      });
    }
    return ReliabilityPrediction(
      predictedClass: (json['predicted_class'] ?? '').toString(),
      predictedName: (json['predicted_name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      confidence: (json['confidence'] is num)
          ? (json['confidence'] as num).toDouble()
          : 0,
      probabilities: probs,
      backend: (json['backend'] ?? '').toString(),
      inputSize: json['input_size'] is int ? json['input_size'] as int : null,
    );
  }
}

class ReliabilityVariant {
  const ReliabilityVariant({
    required this.transform,
    required this.description,
    required this.prediction,
  });

  final String transform;
  final String description;
  final ReliabilityPrediction prediction;

  factory ReliabilityVariant.fromJson(dynamic json) {
    if (json is! Map) {
      return const ReliabilityVariant(
          transform: '', description: '', prediction: empty);
    }
    return ReliabilityVariant(
      transform: (json['transform'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      prediction: ReliabilityPrediction.fromJson(json['prediction']),
    );
  }

  static const empty = ReliabilityPrediction(
      predictedClass: '', predictedName: '', category: '', confidence: 0);
}

class ClassFlip {
  const ClassFlip({required this.transform, required this.className});

  final String transform;
  final String className;

  factory ClassFlip.fromJson(dynamic json) {
    if (json is! Map) return const ClassFlip(transform: '', className: '');
    return ClassFlip(
      transform: (json['transform'] ?? '').toString(),
      className: (json['class'] ?? '').toString(),
    );
  }
}

class ReliabilityReport {
  const ReliabilityReport({
    this.original = ReliabilityVariant.empty,
    this.variants = const [],
    this.agreementPct = 0,
    this.stable = false,
    this.stabilityThreshold = kStabilityThreshold,
    this.flippedClasses = const [],
    this.confidenceSpread = 0,
  });

  final ReliabilityPrediction original;
  final List<ReliabilityVariant> variants;
  final double agreementPct;
  final bool stable;
  final double stabilityThreshold;
  final List<ClassFlip> flippedClasses;
  final double confidenceSpread;

  bool get isEmpty => variants.isEmpty && agreementPct == 0;

  factory ReliabilityReport.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) {
      return const ReliabilityReport();
    }
    return ReliabilityReport(
      original: ReliabilityPrediction.fromJson(json['original']),
      variants: (json['variants'] as List? ?? const [])
          .map(ReliabilityVariant.fromJson)
          .toList(growable: false),
      agreementPct: (json['agreement_pct'] is num)
          ? (json['agreement_pct'] as num).toDouble()
          : 0,
      stable: json['stable'] == true,
      stabilityThreshold: (json['stability_threshold'] is num)
          ? (json['stability_threshold'] as num).toDouble()
          : kStabilityThreshold,
      flippedClasses: (json['flipped_classes'] as List? ?? const [])
          .map(ClassFlip.fromJson)
          .toList(growable: false),
      confidenceSpread: (json['confidence_spread'] is num)
          ? (json['confidence_spread'] as num).toDouble()
          : 0,
    );
  }
}

class WrongInputReport {
  const WrongInputReport({
    this.isValidImage = true,
    this.looksLikeSkin = true,
    this.inDistribution,
    this.warning = '',
    this.details = '',
    this.suggestions = const [],
  });

  final bool isValidImage;
  final bool looksLikeSkin;
  final bool? inDistribution;
  final String warning;
  final String details;
  final List<String> suggestions;

  factory WrongInputReport.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) return const WrongInputReport();
    return WrongInputReport(
      isValidImage: json['is_valid_image'] != false,
      looksLikeSkin: json['looks_like_skin'] != false,
      inDistribution: json['in_distribution'] is bool
          ? json['in_distribution'] as bool
          : null,
      warning: (json['warning'] ?? '').toString(),
      details: (json['details'] ?? '').toString(),
      suggestions: (json['suggestions'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }
}

/// The full prediction record — the object every screen renders.
///
/// In Guest Mode the backend extension returns the same shape but saves
/// nothing (`temporary: true`, no `image_url`/`pdf_url`). The app attaches
/// the local picked-file path via [localImagePath] so the result screen can
/// still show the analyzed photo without any server-side storage.
class PredictionRecord {
  const PredictionRecord({
    required this.referenceId,
    this.imageName = '',
    this.patientName = '',
    this.predictedClass = '',
    this.predictedName = '',
    this.category = '',
    this.confidence = 0,
    this.confidencePercent = 0,
    this.probabilities = const {},
    this.backend = '',
    this.qualityReport = const QualityReport(),
    this.reliabilityReport = const ReliabilityReport(),
    this.wrongInputReport = const WrongInputReport(),
    this.reviewStatus = 'pending',
    this.reviewDate,
    this.imageUrl = '',
    this.pdfUrl = '',
    this.createdAt = '',
    this.temporary = false,
    this.localImagePath,
  });

  final String referenceId;
  final String imageName;
  final String patientName;
  final String predictedClass;
  final String predictedName;
  final String category;
  final double confidence;
  final double confidencePercent;
  final Map<String, double> probabilities;
  final String backend;
  final QualityReport qualityReport;
  final ReliabilityReport reliabilityReport;
  final WrongInputReport wrongInputReport;
  final String reviewStatus;
  final String? reviewDate;
  final String imageUrl;
  final String pdfUrl;
  final String createdAt;

  /// True for Guest Mode analyses — the record exists only in the app's
  /// in-memory guest session and was never written to the database.
  final bool temporary;

  /// Local device path of the analyzed image (Guest Mode only — logged-in
  /// records render the server-stored [imageUrl] instead).
  final String? localImagePath;

  /// True when this record is neither saved on the server nor backed by a
  /// local preview image — i.e. it cannot be rendered at all.
  bool get isGuestTemporary => temporary;

  PredictionRecord copyWith({
    String? referenceId,
    String? imageName,
    String? predictedClass,
    String? predictedName,
    String? category,
    double? confidence,
    double? confidencePercent,
    String? createdAt,
    bool? temporary,
    String? localImagePath,
  }) {
    return PredictionRecord(
      referenceId: referenceId ?? this.referenceId,
      imageName: imageName ?? this.imageName,
      patientName: patientName,
      predictedClass: predictedClass ?? this.predictedClass,
      predictedName: predictedName ?? this.predictedName,
      category: category ?? this.category,
      confidence: confidence ?? this.confidence,
      confidencePercent: confidencePercent ?? this.confidencePercent,
      probabilities: probabilities,
      backend: backend,
      qualityReport: qualityReport,
      reliabilityReport: reliabilityReport,
      wrongInputReport: wrongInputReport,
      reviewStatus: reviewStatus,
      reviewDate: reviewDate,
      imageUrl: imageUrl,
      pdfUrl: pdfUrl,
      createdAt: createdAt ?? this.createdAt,
      temporary: temporary ?? this.temporary,
      localImagePath: localImagePath ?? this.localImagePath,
    );
  }

  factory PredictionRecord.fromJson(dynamic json) {
    if (json is! Map) {
      return const PredictionRecord(referenceId: '');
    }
    final probs = <String, double>{};
    if (json['probabilities'] is Map) {
      (json['probabilities'] as Map).forEach((k, v) {
        if (v is num) probs[k.toString()] = v.toDouble();
      });
    }
    return PredictionRecord(
      referenceId: (json['reference_id'] ?? '').toString(),
      imageName: (json['image_name'] ?? '').toString(),
      patientName: (json['patient_name'] ?? '').toString(),
      predictedClass: (json['predicted_class'] ?? '').toString(),
      predictedName: (json['predicted_name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      confidence: (json['confidence'] is num)
          ? (json['confidence'] as num).toDouble()
          : 0,
      confidencePercent: (json['confidence_percent'] is num)
          ? (json['confidence_percent'] as num).toDouble()
          : 0,
      probabilities: probs,
      backend: (json['backend'] ?? '').toString(),
      qualityReport: QualityReport.fromJson(json['quality_report']),
      reliabilityReport: ReliabilityReport.fromJson(json['reliability_report']),
      wrongInputReport: WrongInputReport.fromJson(json['wrong_input_report']),
      reviewStatus: (json['review_status'] ?? 'pending').toString(),
      reviewDate: json['review_date']?.toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      pdfUrl: (json['pdf_url'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      temporary: json['temporary'] == true,
      localImagePath: json['local_image_path']?.toString(),
    );
  }
}

/// Response of GET /api/predictions/.
class PredictionHistory {
  const PredictionHistory({
    this.count = 0,
    this.records = const [],
    this.classFilterOptions = const [],
  });

  final int count;
  final List<PredictionRecord> records;
  final List<ClassInfo> classFilterOptions;

  factory PredictionHistory.fromJson(dynamic json) {
    if (json is! Map) return const PredictionHistory();
    return PredictionHistory(
      count: asInt(json['count']),
      records: (json['records'] as List? ?? const [])
          .map(PredictionRecord.fromJson)
          .toList(growable: false),
      classFilterOptions: (json['class_filter_options'] as List? ?? const [])
          .map(ClassInfo.fromJson)
          .toList(growable: false),
    );
  }
}
