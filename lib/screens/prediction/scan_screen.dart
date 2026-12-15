/// Scan tab — the website's /predict/ upload page: upload area (camera +
/// gallery), preview, optional image name, classes card, disclaimers, then
/// the full real pipeline upload → prediction overlay → result screen.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../navigation/app_router.dart';
import '../../models/prediction_models.dart';
import '../../providers/providers.dart';
import '../../services/ext_service.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_inputs.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/upload_widgets.dart';
import '../../widgets/result_widgets.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  File? _file;
  String? _fileName;
  bool _uploading = false;
  String? _error;
  double _progress = 0;

  final _nameController = TextEditingController();

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _error = null;
    });
    try {
      final picker = ImagePicker();
      final x = await picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2200,
      );
      if (x == null) return;
      final size = await x.length();
      if (size > AppConfig.maxUploadBytes) {
        setState(() {
          _error = _t('app.sc.file_too_large',
                  'That file is {size} — the limit is 10 MB. Please choose a smaller image.')
              .replaceAll('{size}', Fmt.bytes(size));
        });
        return;
      }
      final type = _contentType(x.name);
      if (!AppConfig.allowedImageTypes.contains(type)) {
        setState(() {
          _error = _t('mi.unsupported_file',
              'Unsupported file type. Please use JPG, PNG, or WEBP.');
        });
        return;
      }
      setState(() {
        _file = File(x.path);
        _fileName = x.name;
        if (_nameController.text.isEmpty) {
          _nameController.text =
              x.name.replaceAll(RegExp(r'\.[a-zA-Z]+$'), '');
        }
      });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  String _contentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  void _clear() {
    setState(() {
      _file = null;
      _fileName = null;
      _error = null;
      _progress = 0;
    });
  }

  Future<void> _submit() async {
    final auth = ref.read(authProvider);
    if (_file == null) return;
    setState(() {
      _uploading = true;
      _error = null;
      _progress = 0;
    });
    try {
      final PredictionRecord record;
      if (auth.isAuthed) {
        // Logged-in flow: the backend runs the pipeline AND saves the
        // record (history, tracker, saved PDF reports).
        record = await ref.read(predictionServiceProvider).upload(
              token: auth.token!,
              filePath: _file!.path,
              imageName: _nameController.text.trim(),
              onProgress: (sent, total) {
                if (total > 0 && mounted) {
                  setState(() => _progress = sent / total);
                }
              },
            );
      } else {
        // Guest Mode — completely temporary. The same real pipeline runs
        // via the backend extension, but NOTHING is saved server-side;
        // the result lives only in the in-memory guest session.
        var guest = await ref.read(extServiceProvider).guestPredict(
              filePath: _file!.path,
              imageName: _nameController.text.trim(),
              onProgress: (sent, total) {
                if (total > 0 && mounted) {
                  setState(() => _progress = sent / total);
                }
              },
            );
        guest = guest.copyWith(localImagePath: _file!.path);
        ref.read(guestSessionProvider.notifier).add(guest);
        record = guest;
      }
      setState(() => _uploading = false);
      if (mounted) {
        context.pushReplacement(
          '/result/${record.referenceId}',
          extra: record,
        );
      }
    } on ExtensionUnavailable catch (e) {
      setState(() {
        _uploading = false;
        _progress = 0;
      });
      if (mounted) _showGuestUnavailableDialog(e);
    } on ApiException catch (e) {
      setState(() {
        _uploading = false;
        _error = e.userMessage;
      });
    } catch (e) {
      setState(() {
        _uploading = false;
        _error = e.toString();
      });
    }
  }

  /// Honest fallback when the backend extension module is not deployed:
  /// guest prediction cannot run, and no fake data is ever shown. The user
  /// gets the sign-in path (the logged-in upload endpoint is always there).
  Future<void> _showGuestUnavailableDialog(ExtensionUnavailable e) async {
    String t(String k, String v) => T.of(context, k, v);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('guest.unavailable_title',
            'Guest prediction needs the backend extension')),
        content: Text(
          '${e.message}\n\n'
          '${t('guest.unavailable_body',
              'Sign in to run the analysis on the main API — results are saved with your account.')}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push(Routes.login);
            },
            child: Text(t('nav.sign_in', 'Sign In')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final auth = ref.watch(authProvider);
    final isGuest = !auth.isAuthed;
    final classes = kHamClasses
        .map((c) => (code: c, name: kHamClassNames[c]!, cat: kHamClassCategory[c]!))
        .toList();

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppBadge(
                  label: t('predict.eyebrow', 'Skin image prediction'),
                  icon: Icons.center_focus_strong_outlined),
              const SizedBox(height: 12),
              Text(
                t('predict.title', 'Upload a skin lesion image'),
                style: DcType.h1(),
              ),
              const SizedBox(height: 8),
              Text(
                t('predict.subtitle',
                    'For better predictions, use dermoscopic images. This system is for research purposes only and is not a medical diagnostic tool. Always consult a qualified dermatologist.'),
                style: DcType.small(),
              ),
              const SizedBox(height: 16),
              // Guest Mode banner — the result will be temporary.
              if (isGuest)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F9FF),
                      borderRadius: BorderRadius.circular(DcRadii.md),
                      border: Border.all(color: const Color(0xFFBAE6FD)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.bolt_outlined,
                            size: 20, color: Color(0xFF0369A1)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('guest.scan_banner_title',
                                    'Guest Mode — temporary result'),
                                style: DcType.small(
                                  weight: FontWeight.w700,
                                  color: const Color(0xFF075985),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                t('guest.scan_banner_body',
                                    'You can analyze an image without an account. The result is shown once and is NOT saved to history — it disappears when you close the app. Sign in to save results, track lesions and keep reports.'),
                                style: DcType.xs(color: const Color(0xFF075985)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DcColors.disclaimerBg,
                      borderRadius: BorderRadius.circular(DcRadii.md),
                      border: Border.all(color: DcColors.disclaimerBorder),
                    ),
                    child: Text(
                      _error!,
                      style: DcType.small(color: DcColors.disclaimerText),
                    ),
                  ),
                ),
              // Upload card.
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UploadArea(
                      icon: _file == null
                          ? Icons.add_photo_alternate_outlined
                          : Icons.image_outlined,
                      title: _file == null
                          ? t('predict.drop_text',
                              'Take a photo or choose from gallery')
                          : (_fileName ?? t('mi.selected_files', 'Selected image')),
                      subtitle: _file == null
                          ? t('predict.drop_hint',
                              'Tap to browse · JPG, PNG, WEBP · max 10 MB')
                          : t('app.sc.tap_to_replace', 'Tap to replace'),
                      hasFile: _file != null,
                      preview: _file != null
                          ? Image.file(_file!, fit: BoxFit.cover)
                          : null,
                      onTap: () => _showSourceSheet(t),
                    ),
                    if (_file != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DcButton.outline(
                              label: t('app.sc.replace', 'Replace'),
                              icon: Icons.refresh_rounded,
                              onPressed: () => _showSourceSheet(t),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DcButton.outlineDanger(
                              label: t('trd.remove', 'Remove'),
                              icon: Icons.delete_outline_rounded,
                              onPressed: _clear,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    DcTextField(
                      controller: _nameController,
                      label:
                          '${t('predict.image_name', 'Image name')} ${t('common.optional', '(optional)')}',
                      hint: t('app.sc.image_name_hint', 'e.g. left-arm-mole'),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: DcColors.bgSoft,
                        borderRadius: BorderRadius.circular(DcRadii.sm),
                        border: Border.all(color: DcColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.shield_outlined,
                              size: 16, color: DcColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t('predict.privacy_note',
                                  'Image is processed by the Django backend. Not sent to the chatbot API.'),
                              style: DcType.xs(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_uploading && _progress > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        t('app.sc.uploading', 'Uploading… {p}%').replaceAll(
                            '{p}', '${(_progress * 100).round()}'),
                        style: DcType.xs(),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 6,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    DcButton.primary(
                      label: t('predict.submit',
                          'Check image quality & analyze'),
                      expanded: true,
                      onPressed:
                          (_file != null && !_uploading) ? _submit : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Classes card (right column on web, below on mobile).
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('predict.classes_title', 'The seven classes'),
                      style: DcType.h5(),
                    ),
                    const SizedBox(height: 8),
                    for (final c in classes) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ClassCodeBadge(code: c.code, category: c.cat),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              c.name,
                              style: DcType.small(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              MedicalDisclaimer(
                boldPrefix:
                    t('common.medical_disclaimer_title', 'Important:'),
                text: t('app.sc.disclaimer_body',
                    'a high confidence score does not mean the prediction is medically correct. This system is developed for educational/research purposes and is not a medical diagnostic tool. Consult a qualified dermatologist or healthcare professional for proper evaluation.'),
              ),
            ],
          ),
        ),
        if (_uploading && _file != null)
          ModalBarrier(
            dismissible: false,
            color: Colors.transparent,
          ),
        if (_uploading && _file != null)
          PredictionOverlay(imageFile: _file!),
      ],
    );
  }

  void _showSourceSheet(String Function(String, String) t) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(DcRadii.lg)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined,
                  color: DcColors.primary),
              title: Text(t('app.sc.camera',
                  'Take a photo with the camera')),
              onTap: () {
                Navigator.of(context).pop();
                _pick(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: DcColors.primary),
              title: Text(t('app.sc.gallery', 'Choose from gallery')),
              onTap: () {
                Navigator.of(context).pop();
                _pick(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}
