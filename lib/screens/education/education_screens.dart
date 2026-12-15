/// Skin Health Library: index (7 class cards + articles), class detail,
/// article detail — the website's /disease/ pages fed by /api/education/.
/// Content is served bilingual (Bengali body + English names) exactly as
/// the backend provides it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/app_models.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/dc_page.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';

// ------------------------------------------------------------------- index

class EducationLibraryScreen extends ConsumerStatefulWidget {
  const EducationLibraryScreen({super.key});

  @override
  ConsumerState<EducationLibraryScreen> createState() =>
      _EducationLibraryScreenState();
}

class _EducationLibraryScreenState extends ConsumerState<EducationLibraryScreen> {
  EducationIndex? _index;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final index = await ref.read(educationServiceProvider).index();
      setState(() {
        _index = index;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    String t(String k, String v) => T.of(context, k, v);
    return Scaffold(
      drawer: AppDrawer(current: Routes.library),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('edu.breadcrumb_library', 'Skin Health Library')),
        actions: const [DcMenuButton()],
      ),
      body: _loading && index == null
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? DcError(message: _error!, onRetry: _load)
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppBadge(label: t('edu.eyebrow', 'ত্বক স্বাস্থ্য লাইব্রেরি'),
                        icon: Icons.menu_book_outlined),
                    const SizedBox(height: 12),
                    Text(t('edu.title', 'ত্বকের অবস্থা তথ্য'), style: DcType.h1()),
                    const SizedBox(height: 6),
                    Text(
                      t('edu.subtitle',
                          'HAM10000 classes with educational summaries and practical skin-care guides.'),
                      style: DcType.small(),
                    ),
                    const SizedBox(height: 16),
                    for (final c in index?.classes ?? const [])
                      _ClassCard(info: c),
                    const SizedBox(height: 20),
                    Text(t('edu.guides_title', 'ব্যবহারিক ত্বক যত্ন গাইড'),
                        style: DcType.h2()),
                    const SizedBox(height: 12),
                    for (final a in index?.articles ?? const [])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: FeatureCard(
                          icon: _articleIcon(a.icon),
                          title: a.title,
                          description: a.summary,
                          linkLabel: t('edu.read_article', 'নিবন্ধ পড়ুন'),
                          onTap: () =>
                              context.push(Routes.educationArticle(a.slug)),
                        ),
                      ),
                    const SizedBox(height: 8),
                    MedicalDisclaimer(
                      text:
                          t('app.edu.disclaimer', 'শিক্ষামূলক বিষয়বস্তু — রোগনির্ণয় নয়। উদ্বেগজনক লক্ষণ দেখা দিলে যোগ্য চর্মরোগ বিশেষজ্ঞের পরামর্শ নিন।'),
                    ),
                  ],
                ),
              ),
    );
  }

  IconData _articleIcon(String icon) {
    switch (icon) {
      case 'sun':
        return Icons.wb_sunny_outlined;
      case 'self_check':
        return Icons.search_rounded;
      case 'moisturizer':
        return Icons.opacity_outlined;
      case 'ABCDE':
        return Icons.grid_view_outlined;
      default:
        return Icons.article_outlined;
    }
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.info});

  final EducationClass info;

  Color get accent => switch (info.category) {
        'malignant' => const Color(0xFFA33E3C),
        'pre malignant' => const Color(0xFF94632F),
        _ => const Color(0xFF32745E),
      };

  Color get soft => switch (info.category) {
        'malignant' => const Color(0xFFFFF0EE),
        'pre malignant' => const Color(0xFFFFF7E8),
        _ => const Color(0xFFEDF7F1),
      };

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final overviewWords = info.overview.split(RegExp(r'\s+'));
    final truncated = overviewWords.length > 22
        ? '${overviewWords.take(22).join(' ')}…'
        : info.overview;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => context.push(Routes.educationClass(info.code)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(DcRadii.md),
              child: AspectRatio(
                aspectRatio: 1.45,
                child: Image.asset(
                  'assets/images/class_${info.code}.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: soft),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    info.code.toUpperCase(),
                    style: DcType.xs(color: accent, weight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    info.category,
                    style: DcType.xs(color: accent, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(info.name, style: DcType.h4()),
            if (info.banglaName.isNotEmpty)
              Text(info.banglaName,
                  style: DcType.bangla(size: 13, color: DcColors.textMuted)),
            const SizedBox(height: 6),
            Text(truncated, style: DcType.small()),
            const SizedBox(height: 8),
            Text(
              t('edu.class_image_caption', 'শুধু উদাহরণ — রোগনির্ণয় নয়।'),
              style: DcType.bangla(size: 11.5, color: DcColors.textLight),
            ),
            const SizedBox(height: 4),
            Text(t('edu.read_more', 'আরও পড়ুন'),
                style: DcType.body(
                    size: 13, weight: FontWeight.w600, color: accent)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- class detail

class EducationClassScreen extends ConsumerStatefulWidget {
  const EducationClassScreen({super.key, required this.code});

  final String code;

  @override
  ConsumerState<EducationClassScreen> createState() =>
      _EducationClassScreenState();
}

class _EducationClassScreenState extends ConsumerState<EducationClassScreen> {
  EducationClass? _info;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info =
          await ref.read(educationServiceProvider).classDetail(widget.code);
      setState(() {
        _info = info;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final info = _info;
    if (info == null) {
      return Scaffold(
        appBar: AppBar(),
        body: DcError(message: _error ?? 'Unknown class.', onRetry: _load),
      );
    }
    final accent = switch (info.category) {
      'malignant' => const Color(0xFFA33E3C),
      'pre malignant' => const Color(0xFF94632F),
      _ => const Color(0xFF32745E),
    };
    String t(String k, String v) => T.of(context, k, v);

    Widget section(String title, String body, IconData icon) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Text(title,
                      style: DcType.h5(color: DcColors.text)),
                ],
              ),
              const SizedBox(height: 8),
              Text(body, style: DcType.bangla(size: 14)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      drawer: AppDrawer(current: Routes.library),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(info.code.toUpperCase()),
        actions: const [DcMenuButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Text(t('edu.breadcrumb_library', 'Library'),
                  style: const TextStyle(color: DcColors.textMuted, fontSize: 13)),
              const Icon(Icons.chevron_right_rounded, size: 16, color: DcColors.textMuted),
              Text(info.code.toUpperCase(),
                  style: const TextStyle(
                      color: DcColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 12),
          AppBadge(label: info.category),
          const SizedBox(height: 10),
          Text(info.name, style: DcType.h1()),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: info.code.toUpperCase(),
                  style: DcType.mono(size: 13, color: DcColors.text),
                ),
                TextSpan(
                  text: ' — ${info.name}${info.banglaName.isNotEmpty ? ' · ${info.banglaName}' : ''}',
                  style: DcType.small(color: DcColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ResultBanner(
            category: info.category,
            subtitle: t('edu.class_image_caption', 'শুধু উদাহরণ — রোগনির্ণয় নয়।'),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(DcRadii.md),
            child: Image.asset(
              'assets/images/class_${info.code}.jpg',
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(height: 170),
            ),
          ),
          const SizedBox(height: 16),
          section(t('edu.overview', 'ওভারভিউ'), info.overview, Icons.description_outlined),
          section(t('edu.appearance', 'সাধারণ চেহারা'), info.appearance, Icons.visibility_outlined),
          section(t('edu.symptoms', 'সাধারণ লক্ষণ ও সতর্ক চিহ্ন'), info.symptoms,
              Icons.error_outline_rounded),
          section(t('edu.care', 'ত্বকের যত্ন ও সূর্য সুরক্ষা'), info.care, Icons.favorite_outline),
          section(t('edu.when_doctor', 'কখন ডাক্তার দেখাবেন'), info.whenToSeeDoctor,
              Icons.medical_services_outlined),
          section(t('edu.bangla_summary', 'সংক্ষিপ্ত বাংলা সারাংশ'), info.banglaSummary,
              Icons.translate_rounded),
          if (info.references.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('edu.references', 'তথ্যসূত্র'), style: DcType.h5()),
                    const SizedBox(height: 8),
                    for (final ref in info.references)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${ref.first}: ${ref.length > 1 ? ref[1] : ''}',
                          style: DcType.xs(
                              color: DcColors.secondary, size: 11.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: DcButton.outline(
                  label: t('edu.all_classes_btn', 'সব ক্লাস'),
                  onPressed: () => context.push(Routes.library),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DcButton.primary(
                  label: t('edu.analyze_image', 'একটি ছবি বিশ্লেষণ করুন'),
                  onPressed: () => context.go(Routes.scan),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ article detail

class EducationArticleScreen extends ConsumerStatefulWidget {
  const EducationArticleScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<EducationArticleScreen> createState() =>
      _EducationArticleScreenState();
}

class _EducationArticleScreenState extends ConsumerState<EducationArticleScreen> {
  EducationArticle? _article;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final article =
          await ref.read(educationServiceProvider).article(widget.slug);
      setState(() {
        _article = article;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final article = _article;
    if (article == null) {
      return Scaffold(
        appBar: AppBar(),
        body: DcError(message: _error ?? 'Unknown article.', onRetry: _load),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(article.title,
          style: DcType.h5(), overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: T.of(context, 'edu.article', 'নিবন্ধ'), icon: Icons.article_outlined),
          const SizedBox(height: 12),
          Text(article.title, style: DcType.h1()),
          const SizedBox(height: 8),
          Text(article.summary, style: DcType.lead()),
          const SizedBox(height: 16),
          for (final s in article.body)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.heading, style: DcType.h4()),
                    const SizedBox(height: 8),
                    Text(s.text, style: DcType.bangla(size: 14)),
                  ],
                ),
              ),
            ),
          if (article.references.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(T.of(context, 'edu.references', 'তথ্যসূত্র'),
                        style: DcType.h5()),
                    const SizedBox(height: 8),
                    for (final ref in article.references)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${ref.first}: ${ref.length > 1 ? ref[1] : ''}',
                          style: DcType.xs(color: DcColors.secondary, size: 11.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          MedicalDisclaimer(
            text: T.of(context, 'edu.reminder',
                'রিমাইন্ডার: শিক্ষামূলক বিষয়বস্তু — রোগনির্ণয় নয়। উদ্বেগজনক লক্ষণ দেখা দিলে যোগ্য চর্মরোগ বিশেষজ্ঞের পরামর্শ নিন।'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
