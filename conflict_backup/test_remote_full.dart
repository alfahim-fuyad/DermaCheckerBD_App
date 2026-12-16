/// Regression tests for the website HTML-flow fallback parsers
/// (web_flow_service.dart) against REAL page markup captured from the live
/// DermaCheckerBD site (test/fixtures/*.html — base64 previews stripped).
///
/// These prove the app can read the site's own /predict/, /reliability/ and
/// /multi/ report pages — the fallback used when the optional backend
/// extension (/api/ext/…) is not deployed on the host.
///
///   flutter test test/web_flow_service_test.dart
import 'dart:io';

import 'package:derma_checker_bd/core/constants/app_constants.dart';
import 'package:derma_checker_bd/services/web_flow_service.dart';

import 'package:flutter_test/flutter_test.dart';

String _fixture(String name) =>
    File('test/fixtures/$name').readAsStringSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('predict result page (guest analysis)', () {
    final html = _fixture('guest_result.html');

    test('parses the prediction, probabilities and metadata', () {
      final r = WebFlowService.parsePredictResult(html, 'BBAC144641FE88BC');

      expect(r['reference_id'], 'BBAC144641FE88BC');
      expect(r['predicted_class'], 'nv');
      expect(r['predicted_name'], 'Melanocytic Nevi');
      expect(r['category'], 'benign');
      expect(r['confidence'], closeTo(0.7816, 0.0001));
      expect(r['confidence_percent'], closeTo(78.16, 0.001));
      expect(r['image_name'], 'guest_probe3');
      expect(r['backend'], 'keras');
      expect(r['temporary'], isTrue, reason: 'guest record stays temporary');
      expect(r['guest_mode'], isTrue);

      final probs = r['probabilities'] as Map<String, double>;
      expect(probs.keys, containsAll(kSevenClasses));
      expect(probs['nv'], closeTo(0.7816, 0.0001));
      expect(probs['mel'], closeTo(0.1268, 0.0001));

      final createdAt = r['created_at'] as String;
      expect(createdAt, startsWith('2026-12-16'), reason: 'report date parsed');
    });

    test('parses all six quality checks with pass/fail + suggestion', () {
      final r = WebFlowService.parsePredictResult(html, 'X');
      final q = r['quality_report'] as Map<String, dynamic>;
      final checks = (q['checks'] as List).cast<Map<String, dynamic>>();

      expect(q['overall_score'], 85.0);
      expect(checks.length, 6);
      expect(
        {for (final c in checks) c['name']: c['passed']},
        containsPair('exposure', isFalse),
      );
      final exposure = checks.firstWhere((c) => c['name'] == 'exposure');
      expect(exposure['suggestion'], isNotEmpty,
          reason: 'failed checks carry the server suggestion');
      expect(q['suitable'], isFalse,
          reason: 'a failed check marks the image not suitable');
      expect(q['image_size'], [1300, 956]);
    });
  });

  group('reliability page (standalone check + reference report)', () {
    final html = _fixture('reliability_ref.html');

    test('parses agreement, original prediction and the variant table', () {
      final rep = WebFlowService.parseReliabilityPage(html)!;

      expect(rep['agreement_pct'], 100.0);
      expect(rep['stable'], isTrue);
      expect(rep['stability_threshold'], kStabilityThreshold);

      final original = rep['original'] as Map<String, dynamic>;
      expect(original['predicted_class'], 'nv');
      expect(original['predicted_name'], 'Melanocytic Nevi');
      expect(original['category'], 'benign');
      expect(original['confidence'], closeTo(0.78, 0.0001));

      final variants = (rep['variants'] as List).cast<Map<String, dynamic>>();
      expect(variants.length, 5, reason: 'five documented transforms');
      for (final v in variants) {
        expect((v['prediction'] as Map)['predicted_class'], 'nv');
      }
      expect(
        variants.map((v) => v['description']),
        containsAll(<String>['Brightness +15%', 'Rotate 5°']),
      );

      final flips = (rep['flipped_classes'] as List);
      expect(flips, isEmpty);
      expect(rep['confidence_spread'], greaterThan(0));
    });

    test('returns null for a page without a report (form only)', () {
      final bare = _fixture('predict_rejected.html');
      expect(WebFlowService.parseReliabilityPage(bare), isNull);
    });
  });

  group('multi-image page', () {
    final html = _fixture('multi_result.html');

    test('parses stats, per-image rows and the recommendation', () {
      final m = WebFlowService.parseMultiPage(html);

      expect(m['agreement_pct'], 67.0);
      expect(m['modal_class'], 'nv');
      expect(m['modal_category'], 'benign');

      final rows = (m['images'] as List).cast<Map<String, dynamic>>();
      expect(rows.length, 3);
      // Row shape matches MultiImageReport.fromJson: prediction is nested.
      final first = rows[0]['prediction'] as Map<String, dynamic>;
      expect(first['predicted_class'], 'nv');
      expect(first['predicted_name'], 'Melanocytic Nevi');
      expect(first['confidence'], closeTo(0.783, 0.0001));
      expect(rows[0]['agrees'], isTrue);
      final third = rows[2]['prediction'] as Map<String, dynamic>;
      expect(third['predicted_class'], 'bcc');
      expect(rows[2]['agrees'], isFalse,
          reason: 'the disagreeing image is flagged');

      expect(m['significant_disagreement'], isFalse,
          reason: '67% is above the 66% threshold');
      expect(m['recommendation'], isNotEmpty);
    });
  });

  group('upload rejection markers', () {
    test('rejected page is detected with the server message', () {
      final html = _fixture('predict_rejected.html');
      expect(WebFlowService.isRejected(html), isTrue);
      expect(
        WebFlowService.serverMessage(html),
        'This image was classified as non-skin. Please upload a clear photo '
        'of a skin lesion to continue.',
      );
    });

<<<<<<< HEAD
=======
    test('multi page rejection marker (common.upload_rejected) is detected',
        () {
      final html = _fixture('multi_rejected.html');
      expect(WebFlowService.isRejected(html), isTrue,
          reason: 'the /multi/ page uses common.upload_rejected, not '
              'upload.rejected');
      expect(
        WebFlowService.serverMessage(html),
        'test_lesion.jpg: this image was classified as non-skin.',
      );
    });

>>>>>>> 89412ed (update version 1.2)
    test('successful pages are not flagged as rejections', () {
      expect(WebFlowService.isRejected(_fixture('guest_result.html')), isFalse);
      expect(WebFlowService.isRejected(_fixture('multi_result.html')), isFalse);
    });
  });
<<<<<<< HEAD
=======

  group('warning-signs questionnaire result', () {
    test('parses the full-answer result (moderate, 4/14)', () {
      final html = _fixture('warning_signs_result.html');
      final answers = {
        'asymmetry': 'yes',
        'border': 'no',
        'colour': 'yes',
        'diameter': 'no',
        'evolving': 'unsure',
        'ugly_duckling': 'no',
        'bleeding': 'no',
        'pain_itch': 'no',
        'non_healing': 'no',
        'new_after_40': 'no',
      };
      final r = WebFlowService.parseQuestionnaireResult(html, answers)!;

      expect(r['concern_level'], 'moderate');
      expect(r['total_score'], 4);
      expect(r['max_score'], 14);
      expect(r['red_flags_triggered'], isEmpty);
      final recs = (r['recommendations'] as List).cast<String>();
      expect(recs, isNotEmpty, reason: 'recommendations list is parsed');
      expect(recs.first, contains('dermatologist'));
      expect((r['answered_yes'] as List), ['asymmetry', 'colour']);
    });

    test('parses the red-flag result (high, flags derived from answers)',
        () {
      final html = _fixture('warning_signs_flags.html');
      final answers = {
        'asymmetry': 'yes',
        'bleeding': 'yes',
        'non_healing': 'yes',
      };
      final r = WebFlowService.parseQuestionnaireResult(html, answers)!;

      expect(r['concern_level'], 'high');
      expect(r['red_flags_triggered'], containsAll(['bleeding', 'non_healing']),
          reason: 'RF questions answered yes are the triggered flags');
    });

    test('partial answers (only ABCD) still evaluate', () {
      final html = _fixture('warning_signs_result.html');
      final answers = {
        'asymmetry': 'yes',
        'border': 'no',
        'colour': 'yes',
        'diameter': 'no',
      };
      final r = WebFlowService.parseQuestionnaireResult(html, answers)!;
      expect(r['concern_level'], 'moderate');
      expect(r['total_score'], 4);
    });

    test('returns null for a page without a result (form only)', () {
      expect(
        WebFlowService.parseQuestionnaireResult(
            _fixture('multi_rejected.html'), {}),
        isNull,
      );
    });
  });
>>>>>>> 89412ed (update version 1.2)
}

/// The 7 HAM10000 class codes (order of the probability list on the report).
const List<String> kSevenClasses = [
  'akiec', 'bcc', 'bkl', 'df', 'mel', 'nv', 'vasc',
];
