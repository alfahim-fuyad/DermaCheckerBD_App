/// History — the website's /predict/history/ page: filter card (search,
/// class, from/to), list rows (thumbnail, name, class badge, date, ref,
/// category pill, confidence), clear-all + delete per row.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../models/prediction_models.dart';
import '../../widgets/dc_inputs.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/dc_page.dart';
import '../../widgets/login_gate.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _search = TextEditingController();
  String _classFilter = '';
  String _since = '';
  String _until = '';
  PredictionHistory? _data;
  bool _loading = true;
  bool _clearing = false;
  String? _error;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await ref.read(predictionServiceProvider).history(
            token: auth.token!,
            query: _search.text,
            classCode: _classFilter,
            since: _since,
            until: _until,
          );
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the page hanging on its spinner when something
      // unexpected fails (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = _t('app.history.load_failed',
            'Your history could not be loaded right now. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('history.clear_confirm_title', 'Clear all predictions?')),
        content: Text(_t('app.history.clear_all_body',
            'This permanently deletes every saved prediction and image in your history.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: Text(_t('history.clear_all', 'Clear all')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final auth = ref.read(authProvider);
    setState(() => _clearing = true);
    try {
      await ref
          .read(predictionServiceProvider)
          .clearAll(token: auth.token!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(_t('app.history.cleared', 'History cleared.'))),
        );
        _load();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  Future<void> _deleteOne(String referenceId) async {
    // Destructive action — confirm before deleting a single record.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('app.history.delete_title', 'Delete this prediction?')),
        content: Text(_t('app.history.delete_body',
            'The prediction record and its image are removed from your history. This cannot be undone.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: Text(_t('history.delete', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final auth = ref.read(authProvider);
    try {
      await ref
          .read(predictionServiceProvider)
          .delete(token: auth.token!, referenceId: referenceId);
      if (mounted) _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final auth = ref.watch(authProvider);
    final data = _data;

    if (!auth.isAuthed) {
      // Unified Login Required gate: professional popup + panel, never a
      // blank page or an unexpected redirect.
      return LoginGate(
        feature: 'your prediction history',
        onAuthenticated: _load,
        child: _historyBody(context, t, auth, data),
      );
    }

    return _historyBody(context, t, auth, data);
  }

  Widget _historyBody(
    BuildContext context,
    String Function(String, String) t,
    AuthState auth,
    PredictionHistory? data,
  ) {
    return RefreshIndicator(
      onRefresh: _load,
      child: _loading && data == null
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: CircularProgressIndicator()),
            ])
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                AppBadge(label: t('history.eyebrow', 'Your records'), icon: Icons.inbox_outlined),
                const SizedBox(height: 10),
                Text(t('history.title', 'Prediction history'), style: DcType.h1()),
                const SizedBox(height: 6),
                Text(
                  t('app.history.authed_sub',
                          'All predictions made while signed in as {u}.')
                      .replaceAll('{u}', auth.user?.username ?? ''),
                  style: DcType.small(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DcButton.outlineDanger(
                        label: _clearing
                            ? t('app.history.clearing', 'Clearing…')
                            : t('history.clear_all', 'Clear all'),
                        onPressed: (data?.records.isEmpty ?? true)
                            ? null
                            : _clearAll,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DcButton.primary(
                        label: t('history.new_scan', 'New scan'),
                        onPressed: () => context.go(Routes.scan),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Filter card.
                AppCard(
                  child: Column(
                    children: [
                      DcTextField(
                        controller: _search,
                        label: t('history.search_label', 'Search'),
                        hint: t('history.search_placeholder',
                            'Image name, class, reference id…'),
                        onFieldSubmitted: (_) => _load(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _classFilter,
                              isExpanded: true,
                              decoration: InputDecoration(
                                  labelText: t('history.class_label', 'Class')),
                              items: [
                                DropdownMenuItem(
                                    value: '',
                                    child: Text(t('history.all_classes',
                                        'All classes'))),
                                for (final o
                                    in data?.classFilterOptions ?? const [])
                                  DropdownMenuItem(
                                    value: o.code,
                                    child: Text(o.code.toUpperCase(),
                                        style: DcType.small()),
                                  ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _classFilter = v ?? ''),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _dateField(
                                t('history.from', 'From'), _since, (v) => _since = v),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _dateField(
                                t('history.to', 'To'), _until, (v) => _until = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DcButton.primary(
                              label: t('common.filter', 'Filter'),
                              icon: Icons.filter_list_rounded,
                              onPressed: _load,
                            ),
                          ),
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _search.clear();
                                _classFilter = '';
                                _since = '';
                                _until = '';
                              });
                              _load();
                            },
                            child: Text(t('history.clear_filters',
                                'Clear filters')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (data != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    '${data.count} ${data.count == 1 ? t('history.match', 'match') : t('history.matches', 'matches')}'
                    '${data.records.length < data.count ? ' ${t('app.history.showing', '(showing {n})').replaceAll('{n}', '${data.records.length}')}' : ''}',
                    style: DcType.xs(),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: DcError(message: _error!, onRetry: _load),
                  ),
                if (data != null && data.records.isEmpty)
                  EmptyState(
                    icon: Icons.inbox_outlined,
                    title: t('dash.no_predictions', 'No predictions yet'),
                    subtitle: t('history.empty',
                        'Start a scan to build your history.'),
                  )
                else
                  for (final r in data?.records ?? const [])
                    _HistoryRow(record: r, onDelete: () => _deleteOne(r.referenceId)),
              ],
            ),
    );
  }

  Widget _dateField(
      String label, String value, ValueChanged<String> onChanged) {
    return InkWell(
      borderRadius: BorderRadius.circular(DcRadii.sm),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2024),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (picked != null) onChanged(Fmt.isoDate(picked));
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(
          value.isEmpty ? _t('app.history.any_date', 'Any') : Fmt.date(value),
          style: DcType.small(),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.record, required this.onDelete});

  final PredictionRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final r = record;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => context.push('/result/${r.referenceId}'),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(DcRadii.sm),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Builder(
                  builder: (context) {
                    final url = absolutizeUrl(
                        r.imageUrl,
                        InheritedClientBase.of(context));
                    if (url.startsWith('http')) {
                      return Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: DcColors.bgSoft,
                          child: const Icon(Icons.image_outlined,
                              color: DcColors.textLight),
                        ),
                      );
                    }
                    return Container(
                      color: DcColors.bgSoft,
                      child: const Icon(Icons.image_outlined,
                          color: DcColors.textLight),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.imageName.isEmpty
                        ? t('app.history.skin_image', 'Skin image')
                        : r.imageName,
                    style: DcType.body(size: 14, weight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      ClassCodeBadge(
                          code: r.predictedClass, category: r.category),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          r.predictedName,
                          style: DcType.xs(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${Fmt.dateTime(r.createdAt)} · ${t('result.reference', 'ref')} ${r.referenceId}',
                    style: DcType.xs(size: 10.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CategoryChip(category: r.category),
                const SizedBox(height: 5),
                Text(
                  '${t('mi.confidence', 'conf')} ${Fmt.confidencePct(r.confidence)}',
                  style: DcType.xs(size: 10.5),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: DcColors.danger),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Reads the API base URL from the provider tree for media absolutization.
class InheritedClientBase {
  static String of(BuildContext context) {
    // Avoid a full rebuild dependency; the base URL is constant per build.
    return const String.fromEnvironment(
      'DC_BASE_URL',
      defaultValue: 'https://dermacheckerbd.hostless.app',
    );
  }
}
