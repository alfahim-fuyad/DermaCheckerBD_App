/// Warning Signs Checker — the ABCDE + ugly-duckling questionnaire fed by
/// POST /api/questionnaire/ (the backend supplies question text, weights,
/// red flags and localized recommendations).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/app_models.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../navigation/app_router.dart';

class QuestionnaireScreen extends ConsumerStatefulWidget {
  const QuestionnaireScreen({super.key});

  @override
  ConsumerState<QuestionnaireScreen> createState() =>
      _QuestionnaireScreenState();
}

class _QuestionnaireScreenState extends ConsumerState<QuestionnaireScreen> {
  /// Ordered question ids from the backend (10 items).
  static const _questionIds = [
    ('asymmetry', 'A'),
    ('border', 'B'),
    ('colour', 'C'),
    ('diameter', 'D'),
    ('evolving', 'E'),
    ('ugly_duckling', 'UD'),
    ('bleeding', 'RF'),
    ('pain_itch', 'RF'),
    ('non_healing', 'RF'),
    ('new_after_40', 'RF'),
  ];

  final Map<String, String> _answers = {};
  QuestionnaireResult? _result;

  /// Snapshot of the answers that produced [_result] — lets the UI flag a
  /// stale result once the user changes any answer afterwards.
  Map<String, String>? _evaluatedAnswers;
  final GlobalKey _resultKey = GlobalKey();
  bool _submitting = false;
  String? _error;

  bool get _staleResult => _result != null && !mapEquals(_evaluatedAnswers, _answers);

  Future<void> _evaluate() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final lang = switch (InheritedLang.of(context)) {
        AppLanguage.bn => 'bn',
        _ => 'en',
      };
      final snapshot = Map<String, String>.from(_answers);
      final resp = await ref.read(questionnaireServiceProvider).evaluate(
            answers: _answers,
            language: lang,
          );
      if (!mounted) return;
      setState(() {
        _result = resp.result;
        _evaluatedAnswers = snapshot;
        _submitting = false;
      });
      // The result card renders below the questionnaire — bring it on
      // screen so the user actually sees it appear.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _resultKey.currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
          );
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _submitting = false;
      });
    } catch (_) {
      // Never leave the button stuck on "Evaluating…" when something
      // unexpected fails (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'app.q.evaluate_failed',
            'The evaluation could not be completed right now. Please try again.');
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final result = _result;
    final answered = _answers.length;

    return Scaffold(
      drawer: AppDrawer(current: Routes.warningSigns),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('q.title', 'Warning Signs Checker')),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(
            label: t('q.eyebrow', 'Self-assessment'),
            icon: Icons.assignment_outlined,
          ),
          const SizedBox(height: 12),
          Text(
            t('q.title', 'Skin warning signs checker'),
            style: DcType.h1(),
          ),
          const SizedBox(height: 6),
          Text(
            t('q.subtitle',
                'ABCDE rule + ugly duckling sign. Answer with Yes / No / Unsure — the backend scores your answers.'),
            style: DcType.small(),
          ),
          const SizedBox(height: 14),
          MedicalDisclaimer(
            text: t('q.disclaimer',
                'This questionnaire cannot rule out skin cancer. It is a self-assessment aid only — consult a qualified dermatologist for any concerning lesion.'),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('q.abcde_rule', 'ABCDE rule'), style: DcType.h4()),
                const SizedBox(height: 12),
                for (final (id, letter) in _questionIds)
                  _QuestionRow(
                    id: id,
                    letter: letter,
                    answer: _answers[id],
                    onAnswer: (v) => setState(() => _answers[id] = v),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: answered / _questionIds.length,
                          minHeight: 6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      t('app.q.answered', '{n}/10 answered')
                          .replaceAll('{n}', '$answered'),
                      style: DcType.xs(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DcButton.primary(
                  label: _submitting
                      ? t('app.q.evaluating', 'Evaluating…')
                      : t('q.evaluate', 'Evaluate my answers'),
                  expanded: true,
                  onPressed: _submitting ? null : _evaluate,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: DcType.small(color: DcColors.danger)),
                ],
              ],
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 20),
            if (_staleResult)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        size: 15, color: DcColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('app.q.stale_result',
                            'Answers changed since this evaluation — press "Evaluate my answers" again to refresh the result.'),
                        style: DcType.xs(color: DcColors.warning),
                      ),
                    ),
                  ],
                ),
              ),
            AppCard(
              key: _resultKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('q.result', 'Result'), style: DcType.h4()),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: switch (result.concernLevel) {
                            'high' => DcColors.dangerSoft,
                            'moderate' => DcColors.confWarnBg,
                            _ => const Color(0xFFF0FDF4),
                          },
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: switch (result.concernLevel) {
                              'high' => DcColors.danger,
                              'moderate' => DcColors.warning,
                              _ => DcColors.accent,
                            },
                          ),
                        ),
                        child: Text(
                          '${t('q.concern', 'Concern')}: ${result.concernLevel.toUpperCase()}',
                          style: DcType.body(
                            size: 14,
                            weight: FontWeight.w800,
                            color: switch (result.concernLevel) {
                              'high' => DcColors.danger,
                              'moderate' => const Color(0xFF92400E),
                              _ => DcColors.accent,
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${t('app.q.scored_line', 'Scored {score} / {max} on ABCDE + ugly duckling questions.')
                        .replaceAll('{score}', '${result.totalScore}')
                        .replaceAll('{max}', '${result.maxScore}')}'
                    '${result.redFlagsTriggered.isNotEmpty ? t('app.q.red_flags', ' Red flags: {flags}.').replaceAll('{flags}', result.redFlagsTriggered.join(", ")) : ''}',
                    style: DcType.small(),
                  ),
                  const SizedBox(height: 12),
                  Text(t('q.recommendations', 'Recommendations'),
                      style: DcType.h5()),
                  const SizedBox(height: 6),
                  for (final rec in result.recommendations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.only(top: 7),
                            decoration: const BoxDecoration(
                              color: DcColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              rec,
                              style: DcType.small().copyWith(
                                fontFamily: InheritedLang.of(context) ==
                                        AppLanguage.bn
                                    ? DcType.banglaFamily
                                    : DcType.bodyFamily,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow({
    required this.id,
    required this.letter,
    required this.answer,
    required this.onAnswer,
  });

  final String id;
  final String letter;
  final String? answer;
  final ValueChanged<String> onAnswer;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: DcColors.bgSoft,
                  borderRadius: BorderRadius.circular(DcRadii.sm),
                  border: Border.all(color: DcColors.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: DcType.body(size: 13, weight: FontWeight.w800,
                      color: DcColors.textMuted),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _questionText(context, id),
                  style: DcType.body(size: 14.5, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _choice(t('q.yes', 'Yes'), 'yes', DcColors.danger)),
              const SizedBox(width: 8),
              Expanded(child: _choice(t('q.no', 'No'), 'no', DcColors.accent)),
              const SizedBox(width: 8),
              Expanded(
                  child: _choice(
                      t('q.unsure', 'Unsure'), 'unsure', DcColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }

  String _questionText(BuildContext context, String id) {
    String t(String k, String v) => T.of(context, k, v);
    return switch (id) {
        'asymmetry' => t('q.question.asymmetry',
            'Is the lesion asymmetrical (one half unlike the other)?'),
        'border' => t('q.question.border',
            'Is the border irregular, blurred, or notched?'),
        'colour' => t('q.question.colour',
            'Does the lesion have multiple or changing colours?'),
        'diameter' => t('q.question.diameter',
            'Is it larger than 6 mm (bigger than a pencil eraser)?'),
        'evolving' => t('q.question.evolving',
            'Has it changed in size, shape, or colour recently?'),
        'ugly_duckling' => t('q.question.ugly_duckling',
            'Does it look different from your other moles (ugly duckling)?'),
        'bleeding' => t('q.question.bleeding',
            'Does it bleed or ooze without a known cause?'),
        'pain_itch' =>
          t('q.question.pain_itch', 'Is it painful or itchy?'),
        'non_healing' => t('q.question.non_healing',
            'Has a sore on it failed to heal for weeks?'),
        'new_after_40' => t('q.question.new_after_40',
            'Is it a new mole that appeared after age 40?'),
        _ => id,
      };
  }

  Widget _choice(String label, String value, Color activeColor) {
    final selected = answer == value;
    return InkWell(
      borderRadius: BorderRadius.circular(DcRadii.sm),
      onTap: () => onAnswer(value),
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.14) : Colors.white,
          borderRadius: BorderRadius.circular(DcRadii.sm),
          border: Border.all(
            color: selected ? activeColor : DcColors.borderStrong,
            width: selected ? 1.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: DcType.body(
            size: 13.5,
            weight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? activeColor : DcColors.textMuted,
          ),
        ),
      ),
    );
  }
}
