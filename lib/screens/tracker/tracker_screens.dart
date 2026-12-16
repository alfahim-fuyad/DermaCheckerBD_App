/// Lesion Follow-up Tracker: index (record cards), create form, detail
/// (timeline, add-photo form, side-by-side comparison) — the website's
/// /tracker/ pages over the real /api/tracker/ endpoints.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_models.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../services/ext_service.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/dc_inputs.dart';
import '../../widgets/dc_page.dart';
import '../../widgets/image_picker_bridge.dart';
import '../../widgets/result_widgets.dart';
import '../../widgets/app_chrome.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/login_gate.dart';

// ------------------------------------------------------------------- index

class TrackerIndexScreen extends ConsumerStatefulWidget {
  const TrackerIndexScreen({super.key});

  @override
  ConsumerState<TrackerIndexScreen> createState() => _TrackerIndexScreenState();
}

class _TrackerIndexScreenState extends ConsumerState<TrackerIndexScreen> {
  List<LesionRecord>? _records;
  bool _loading = true;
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
    // Sign-in hand-off: back to the spinner until the records arrive.
    if (mounted) setState(() => _loading = true);
    try {
      final records =
          await ref.read(trackerServiceProvider).list(token: auth.token!);
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the tracker hanging on its spinner when something
      // unexpected fails (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'app.tr.load_failed',
            'The tracker could not be loaded right now. Please try again.');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final auth = ref.watch(authProvider);
    if (!auth.isAuthed) {
      // Unified Login Required gate: professional popup + panel, never a
      // blank page or an unexpected redirect. Once signed in the gate
      // hands back and _load fetches the real records.
      return LoginGate(
        feature: 'the lesion tracker',
        onAuthenticated: _load,
        child: const SizedBox.shrink(),
      );
    }
    final records = _records;
    return Scaffold(
      // Theme scaffold background (DcColors.bg) — a transparent scaffold here
      // rendered the whole page on the black navigator canvas.
      drawer: AppDrawer(current: Routes.tracker),
      appBar: AppBar(
        leading: const DcBackLeading(),
        title: Text(t('tr.title', 'Lesion Follow-up Tracker')),
        actions: const [DcMenuButton()],
      ),
      body: _loading && records == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppBadge(label: t('tr.eyebrow', 'Follow-up'), icon: Icons.calendar_month_outlined),
                  const SizedBox(height: 10),
                  Text(t('tr.title', 'Lesion Follow-up Tracker'), style: DcType.h1()),
                  const SizedBox(height: 6),
                  Text(
                    t('tr.subtitle',
                        'Save skin lesion photos with dates and review them over time. Private to your account.'),
                    style: DcType.small(),
                  ),
                  const SizedBox(height: 16),
                  DcButton.primary(
                    label: t('tr.create_new', 'Create new lesion record'),
                    icon: Icons.add_circle_outline_rounded,
                    expanded: true,
                    onPressed: () async {
                      await context.push(Routes.trackerCreate);
                      _load();
                    },
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) DcError(message: _error!, onRetry: _load),
                  if (records != null && records.isEmpty)
                    EmptyState(
                      icon: Icons.hide_image_outlined,
                      title: t('tr.no_tracked', 'No tracked lesions yet.'),
                      subtitle: t('tr.create_first',
                          'Create a record and add the first photo.'),
                    )
                  else
                    for (final r in records ?? const [])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AppCard(
                          onTap: () async {
                            await context
                                .push(Routes.trackerDetail(r.lesionId));
                            _load();
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(r.label, style: DcType.h5()),
                                    const SizedBox(height: 4),
                                    Text('${t('tr.reference', 'Reference')} ${r.lesionId}',
                                        style: DcType.mono(size: 11)),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets
                                              .symmetric(
                                              horizontal: 8,
                                              vertical: 3),
                                          decoration: BoxDecoration(
                                            color: DcColors.bgSoft,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '${r.photoCount} ${r.photoCount == 1 ? t('tr.photo_one', 'photo') : t('tr.photos', 'photos')}',
                                            style: DcType.xs(
                                                weight: FontWeight.w600),
                                          ),
                                        ),
                                        if (r.bodyLocation.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              r.bodyLocation,
                                              style: DcType.xs(),
                                              overflow:
                                                  TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text('${t('tr.created', 'Created')} ${Fmt.date(r.createdAt)}',
                                        style: DcType.xs(size: 10.5)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: DcColors.textMuted),
                            ],
                          ),
                        ),
                      ),
                  const SizedBox(height: 8),
                  MedicalDisclaimer(
                    boldPrefix: t('common.medical_disclaimer_title', 'Important:'),
                    text: t('tr.disclaimer',
                        'The tracker is a personal observation aid. Image differences can be caused by lighting, distance, angle, and scale. It does not establish cancer progression.'),
                  ),
                ],
              ),
            ),
    );
  }
}

// ------------------------------------------------------------------ create

class TrackerCreateScreen extends ConsumerStatefulWidget {
  const TrackerCreateScreen({super.key});

  @override
  ConsumerState<TrackerCreateScreen> createState() =>
      _TrackerCreateScreenState();
}

class _TrackerCreateScreenState extends ConsumerState<TrackerCreateScreen> {
  final _label = TextEditingController();
  final _location = TextEditingController();
  final _notes = TextEditingController();
  final _photoNote = TextEditingController();
  String? _photoPath;
  bool _saving = false;
  String? _error;

  /// The backend requires a label — keep Create disabled until there is one.
  bool get _labelValid => _label.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Rebuild on label edits so the Create button enables/disables live.
    _label.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> _pickPhoto() async {
    final path = await ImagePickerBridge().pickFromGallery(context);
    if (path != null) setState(() => _photoPath = path);
  }

  Future<void> _save() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(trackerServiceProvider).create(
            token: auth.token!,
            label: _label.text.trim(),
            bodyLocation: _location.text.trim(),
            notes: _notes.text.trim(),
            filePath: _photoPath,
            photoNote: _photoNote.text.trim(),
          );
      if (mounted) context.pop();
    } on ApiException catch (e) {
      setState(() {
        _error = e.userMessage;
        _saving = false;
      });
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _location.dispose();
    _notes.dispose();
    _photoNote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    return Scaffold(
      appBar: AppBar(title: Text(t('trc.title', 'New lesion record'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppCard(
              child: Column(
                children: [
                  DcTextField(
                    controller: _label,
                    label: t('trc.label', 'Label'),
                    hint: t('trc.label_ph', 'e.g. Left forearm mole'),
                  ),
                  const SizedBox(height: 12),
                  DcTextField(
                    controller: _location,
                    label: '${t('trc.body_location', 'Body location')} ${t('common.optional', '(optional)')}',
                    hint: t('trc.body_location_ph', 'e.g. left forearm'),
                  ),
                  const SizedBox(height: 12),
                  DcTextField(
                    controller: _notes,
                    label: '${t('trc.notes', 'Notes')} ${t('common.optional', '(optional)')}',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  DcTextField(
                    controller: _photoNote,
                    label: t('app.trc.first_photo_note',
                        'First photo note (optional)'),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: _pickPhoto,
                    borderRadius: BorderRadius.circular(DcRadii.md),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      decoration: BoxDecoration(
                        color: DcColors.bgSoft,
                        borderRadius: BorderRadius.circular(DcRadii.md),
                        border: Border.all(
                          color: DcColors.borderStrong,
                          width: 1.5,
                        ),
                      ),
                      child: _photoPath == null
                          ? Column(
                              children: [
                                const Icon(Icons.add_photo_alternate_outlined,
                                    color: DcColors.primary, size: 26),
                                const SizedBox(height: 8),
                                Text(t('app.trc.add_first_photo',
                                        'Add the first photo (optional)'),
                                    style: DcType.small()),
                              ],
                            )
                          : Column(
                              children: [
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(DcRadii.md),
                                  child: SizedBox(
                                    height: 140,
                                    child: Image.file(File(_photoPath!),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          height: 140,
                                          color: DcColors.bgSoft,
                                          child: const Icon(
                                              Icons.broken_image_outlined,
                                              color: DcColors.textLight),
                                        )),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(t('app.tr.tap_to_change', 'Tap to change'),
                                    style: DcType.xs()),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DcColors.bgSoft,
                      borderRadius: BorderRadius.circular(DcRadii.sm),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.shield_outlined,
                            size: 15, color: DcColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t('trc.private', 'Records are private to your account.'),
                            style: DcType.xs(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: DcType.small(color: DcColors.danger)),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: DcButton.primary(
                          label: _saving
                              ? t('app.trc.creating', 'Creating…')
                              : t('trc.create', 'Create record'),
                          onPressed: (_saving || !_labelValid) ? null : _save,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DcButton.outline(
                          label: t('trc.cancel', 'Cancel'),
                          onPressed: () => context.pop(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ detail

class TrackerDetailScreen extends ConsumerStatefulWidget {
  const TrackerDetailScreen({super.key, required this.lesionId});

  final String lesionId;

  @override
  ConsumerState<TrackerDetailScreen> createState() =>
      _TrackerDetailScreenState();
}

class _TrackerDetailScreenState extends ConsumerState<TrackerDetailScreen> {
  LesionRecord? _lesion;
  bool _loading = true;
  bool _savingPhoto = false;
  String? _error;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  final _note = TextEditingController();
  String _date = '';
  String? _photoPath;

  /// Tracker photos sit behind the same backend as prediction images —
  /// send the session token along (harmless when media is public).
  Map<String, String> get _imageHeaders {
    final token = ref.read(authProvider).token;
    return (token == null || token.isEmpty)
        ? const <String, String>{}
        : <String, String>{'Authorization': 'Token $token'};
  }

  @override
  void initState() {
    super.initState();
    _date = Fmt.isoDate(DateTime.now());
    _load();
  }

  Future<void> _load() async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthed) {
      // Deep link opened while signed out — build() renders the login gate;
      // never touch a null token here.
      if (mounted) setState(() => _loading = false);
      return;
    }
    // Sign-in hand-off: go back to the spinner until the record arrives,
    // so the error state never flashes in between.
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final lesion = await ref.read(trackerServiceProvider).detail(
            token: auth.token!,
            lesionId: widget.lesionId,
          );
      if (!mounted) return;
      setState(() {
        _lesion = lesion;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      // Never leave the record detail hanging on its spinner when something
      // unexpected fails (payload shape, decode, …).
      if (!mounted) return;
      setState(() {
        _error = T.of(context, 'app.tr.load_failed',
            'The tracker could not be loaded right now. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _addPhoto() async {
    final auth = ref.read(authProvider);
    if (_photoPath == null) {
      setState(
          () => _error = _t('app.trd.choose_photo_first', 'Choose a photo first.'));
      return;
    }
    setState(() {
      _savingPhoto = true;
      _error = null;
    });
    try {
      await ref.read(trackerServiceProvider).addPhoto(
            token: auth.token!,
            lesionId: widget.lesionId,
            filePath: _photoPath!,
            capturedAt: _date,
            note: _note.text.trim(),
          );
      _note.clear();
      if (mounted) setState(() => _photoPath = null);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  Future<void> _deletePhoto(int photoId) async {
    final auth = ref.read(authProvider);
    try {
      await ref.read(trackerServiceProvider).deletePhoto(
            token: auth.token!,
            lesionId: widget.lesionId,
            photoId: photoId,
          );
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    }
  }

  Future<void> _deleteRecord() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('trdel.title', 'Delete this record?')),
        content: Text(_t('trdel.warning',
            'The lesion record and all its photos will be permanently deleted.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: Text(_t('common.delete', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final auth = ref.read(authProvider);
    try {
      await ref.read(trackerServiceProvider).delete(
            token: auth.token!,
            lesionId: widget.lesionId,
          );
      if (mounted) context.go(Routes.tracker);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.userMessage)),
        );
      }
    }
  }

  Future<void> _pdf() async {
    final auth = ref.read(authProvider);
    try {
      final bytes = await ref.read(extServiceProvider).trackerPdf(
            token: auth.token!,
            lesionId: widget.lesionId,
          );
      final path = await ref
          .read(pdfServiceProvider)
          .saveBytes(bytes, 'lesion_${widget.lesionId}.pdf');
      if (mounted)
        context.openPdf(
          path,
          _t('app.trd.lesion_ref', 'Lesion {id}')
              .replaceAll('{id}', widget.lesionId),
        );
    } on ExtensionUnavailable {
      // Friendly, non-technical wording — no backend/module details.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('ext.unavailable',
                'This feature is temporarily unavailable. Please try again in a little while.')),
          ),
        );
      }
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
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    if (!ref.watch(authProvider).isAuthed) {
      // Same unified gate as the tracker index — deep links land here too.
      return LoginGate(
        feature: 'the lesion tracker',
        onAuthenticated: _load,
        child: const SizedBox.shrink(),
      );
    }
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final lesion = _lesion;
    if (lesion == null) {
      return Scaffold(
        appBar: AppBar(),
        body: DcError(
            message:
                _error ?? t('app.trd.record_not_found', 'Record not found.'),
            onRetry: _load),
      );
    }
    final photos = lesion.photos;
    final first = photos.isNotEmpty ? photos.first : null;
    final last = photos.isNotEmpty ? photos.last : null;
    final base = ref.read(apiClientProvider).dio.options.baseUrl;

    return Scaffold(
      appBar: AppBar(title: Text(lesion.label, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppBadge(label: lesion.lesionId, icon: Icons.tag_rounded),
          const SizedBox(height: 10),
          Text(t('trd.photo_timeline', 'Photo timeline'), style: DcType.h2()),
          const SizedBox(height: 4),
          Text(
            '${t('trd.created', 'Created')} ${Fmt.date(lesion.createdAt)}'
            '${lesion.bodyLocation.isNotEmpty ? ' · ${lesion.bodyLocation}' : ''}',
            style: DcType.small(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DcButton.outline(
                  label: t('trd.pdf_summary', 'PDF summary'),
                  icon: Icons.picture_as_pdf_outlined,
                  onPressed: _pdf,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DcButton.outlineDanger(
                  label: t('trd.delete_record', 'Delete record'),
                  icon: Icons.delete_outline_rounded,
                  onPressed: _deleteRecord,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Add-a-photo form (site: date / photo / note row).
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('trd.add_photo', 'Add a new photo'), style: DcType.h5()),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(DcRadii.sm),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
                      // Follow-up photos can be older than the app itself.
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      setState(() => _date = Fmt.isoDate(picked));
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                        labelText: t('trd.date', 'Date of photo')),
                    child: Text(Fmt.date(_date), style: DcType.small()),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final path =
                        await ImagePickerBridge().pickFromGallery(context);
                    if (path != null) setState(() => _photoPath = path);
                  },
                  borderRadius: BorderRadius.circular(DcRadii.sm),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: DcColors.bgSoft,
                      borderRadius: BorderRadius.circular(DcRadii.sm),
                      border: Border.all(color: DcColors.borderStrong),
                    ),
                    child: _photoPath == null
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.add_a_photo_outlined,
                                  size: 18, color: DcColors.primary),
                              const SizedBox(width: 8),
                              Text(t('app.trd.choose_photo', 'Choose photo'),
                                  style: DcType.small()),
                            ],
                          )
                        : Column(
                            children: [
                              ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(DcRadii.sm),
                                child: SizedBox(
                                  height: 130,
                                  child: Image.file(File(_photoPath!),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        height: 130,
                                        color: DcColors.bgSoft,
                                        child: const Icon(
                                            Icons.broken_image_outlined,
                                            color: DcColors.textLight),
                                      )),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(t('app.tr.tap_to_change', 'Tap to change'),
                                  style: DcType.xs()),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                DcTextField(
                  controller: _note,
                  label: '${t('trd.note', 'Note')} ${t('common.optional', '(optional)')}',
                ),
                const SizedBox(height: 14),
                DcButton.primary(
                  label: _savingPhoto
                      ? t('app.trd.saving', 'Saving…')
                      : t('trd.add_photo', 'Add photo'),
                  icon: Icons.check_circle_outline_rounded,
                  expanded: true,
                  onPressed: _savingPhoto ? null : _addPhoto,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: DcType.small(color: DcColors.danger)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Timeline.
          if (photos.isEmpty)
            EmptyState(
              icon: Icons.timeline_outlined,
              title: t('trd.no_photos', 'No photos yet.'),
              subtitle: t('trd.add_first',
                  'Add the first follow-up photo above.'),
            )
          else
            DcTimeline(
              items: [
                for (final p in photos)
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(Fmt.date(p.capturedAt),
                                  style: DcType.body(
                                      size: 14, weight: FontWeight.w700)),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deletePhoto(p.id),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18, color: DcColors.danger),
                            ),
                          ],
                        ),
                        if (p.note.isNotEmpty) Text(p.note, style: DcType.small()),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(DcRadii.sm),
                          child: SizedBox(
                            width: double.infinity,
                            height: 200,
                            child: Image.network(
                              absolutizeUrl(p.imageUrl, base),
                              fit: BoxFit.cover,
                              headers: _imageHeaders,
                              errorBuilder: (_, __, ___) => Container(
                                color: DcColors.bgSoft,
                                child: const Icon(Icons.image_outlined,
                                    color: DcColors.textLight),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 18),

          // Side-by-side comparison.
          if (photos.length >= 2 && first != null && last != null)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('trd.side_by_side', 'Side-by-side comparison'),
                      style: DcType.h5()),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(DcRadii.sm),
                              child: Image.network(
                                absolutizeUrl(first.imageUrl, base),
                                height: 130,
                                fit: BoxFit.cover,
                                headers: _imageHeaders,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 130,
                                  color: DcColors.bgSoft,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                                '${t('trd.first', 'First')} · ${Fmt.date(first.capturedAt)}',
                                style: DcType.xs(), textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(DcRadii.sm),
                              child: Image.network(
                                absolutizeUrl(last.imageUrl, base),
                                height: 130,
                                fit: BoxFit.cover,
                                headers: _imageHeaders,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 130,
                                  color: DcColors.bgSoft,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                                '${t('trd.latest', 'Latest')} · ${Fmt.date(last.capturedAt)}',
                                style: DcType.xs(), textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  MedicalDisclaimer(
                    text: t('trd.compare_note',
                        'Lighting, distance, angle, and scale can affect comparisons. The tracker does NOT establish cancer progression.'),
                  ),
                ],
              ),
            ),
          if (lesion.notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('trd.notes', 'Notes'), style: DcType.h5()),
                  const SizedBox(height: 6),
                  Text(lesion.notes, style: DcType.small()),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
