/// History — the website's /predict/history/ page: filter card (search,
/// class, from/to), list rows (thumbnail, name, class badge, date, ref,
/// category pill, confidence), clear-all + delete per row.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    }
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all predictions?'),
        content: const Text(
            'This permanently deletes every saved prediction and image in your history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: const Text('Clear all'),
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
          const SnackBar(content: Text('History cleared.')),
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
        title: const Text('Delete this prediction?'),
        content: const Text(
            'The prediction record and its image are removed from your history. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: const Text('Delete'),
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
    final auth = ref.watch(authProvider);
    final data = _data;

    if (!auth.isAuthed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 40),
            EmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Sign in to see your prediction history',
              subtitle:
                  'Predictions made while signed in are saved to your account across devices.',
              action: DcButton.primary(
                label: 'Sign in',
                onPressed: () => context.go(Routes.login),
              ),
            ),
          ],
        ),
      );
    }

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
                AppBadge(label: 'Your records', icon: Icons.inbox_outlined),
                const SizedBox(height: 10),
                Text('Prediction history', style: DcType.h1()),
                const SizedBox(height: 6),
                Text(
                  'All predictions made while signed in as ${auth.user?.username ?? ''}.',
                  style: DcType.small(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DcButton.outlineDanger(
                        label: _clearing ? 'Clearing…' : 'Clear all',
                        onPressed: (data?.records.isEmpty ?? true)
                            ? null
                            : _clearAll,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DcButton.primary(
                        label: 'New scan',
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
                        label: 'Search',
                        hint: 'Image name, class, reference id…',
                        onFieldSubmitted: (_) => _load(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _classFilter,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Class'),
                              items: [
                                const DropdownMenuItem(
                                    value: '', child: Text('All classes')),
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
                            child: _dateField('From', _since, (v) => _since = v),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _dateField('To', _until, (v) => _until = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DcButton.primary(
                              label: 'Filter',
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
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (data != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    '${data.count} match${data.count == 1 ? '' : 'es'}'
                    '${data.records.length < data.count ? ' (showing ${data.records.length})' : ''}',
                    style: DcType.xs(),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: DcError(message: _error!, onRetry: _load),
                  ),
                if (data != null && data.records.isEmpty)
                  const EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'No predictions yet',
                    subtitle: 'Start a scan to build your history.',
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
          value.isEmpty ? 'Any' : Fmt.date(value),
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
                    r.imageName.isEmpty ? 'Skin image' : r.imageName,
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
                    '${Fmt.dateTime(r.createdAt)} · ref ${r.referenceId}',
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
                  'conf ${Fmt.confidencePct(r.confidence)}',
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
