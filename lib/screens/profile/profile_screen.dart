/// Profile — the website's /accounts/profile/ page: gradient hero band with
/// avatar initials, quick stats, quick-access cards, details grid, edit
/// form (PUT /api/auth/me/) and recent predictions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_i18n.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../navigation/app_router.dart';
import '../../providers/providers.dart';
import '../../widgets/dc_button.dart';
import '../../widgets/dc_cards.dart';
import '../../widgets/dc_inputs.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _age = TextEditingController();
  final _location = TextEditingController();
  String _sex = '';
  bool _editing = false;
  bool _saving = false;
  String? _error;
  String? _success;

  /// i18n helper usable from callbacks (reads the active language).
  String _t(String k, String v) => T.of(context, k, v);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fillForm());
  }

  void _fillForm() {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    _name.text = user.displayName == user.username ? '' : user.displayName;
    _email.text = user.email;
    _phone.text = user.profile.phone;
    _location.text = user.profile.location;
    _sex = user.profile.sex;
    _age.text = user.profile.age?.toString() ?? '';
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    try {
      await ref.read(authProvider.notifier).updateProfile({
        'email': _email.text.trim(),
        'name': _name.text.trim(),
        'profile': {
          'phone': _phone.text.trim(),
          'sex': _sex,
          'age': int.tryParse(_age.text.trim()),
          'location': _location.text.trim(),
        },
      });
      setState(() {
        _saving = false;
        _editing = false;
        _success = _t('app.profile.updated', 'Profile updated.');
      });
    } on ApiException catch (e) {
      setState(() {
        _saving = false;
        _error = e.userMessage;
      });
    }
  }

  Future<void> _logout() async {
    // Confirm before ending the session (destructive, hard to undo).
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('app.profile.signout_title', 'Sign out?')),
        content: Text(_t('app.profile.signout_body',
            'You will need to sign in again to see your prediction history, lesion tracker and dashboard.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: DcColors.danger),
            child: Text(_t('nav.sign_out', 'Sign out')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go(Routes.login);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _age.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k, String v) => T.of(context, k, v);
    final auth = ref.watch(authProvider);
    if (!auth.isAuthed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 40),
            EmptyState(
              icon: Icons.person_outline_rounded,
              title: t('app.profile.signin_title',
                  'Sign in to your account'),
              subtitle: t('app.profile.guest_sub',
                  'Sign in to see your profile, prediction history and lesion tracker.'),
              action: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  DcButton.primary(
                    label: t('auth.sign_in', 'Sign in'),
                    onPressed: () => context.go(Routes.login),
                  ),
                  const SizedBox(width: 10),
                  DcButton.outline(
                    label: t('auth.create_account', 'Create account'),
                    onPressed: () => context.go(Routes.signup),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final user = auth.user!;
    final profile = user.profile;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        // Hero band card.
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Container(
                height: 72,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1, -1),
                    end: Alignment(1, 1),
                    colors: [
                      DcColors.primarySoft,
                      DcColors.secondarySoft,
                      Color(0xFFEFF6FF),
                    ],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(DcRadii.lg),
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -44),
                child: Column(
                  children: [
                    Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment(-1, -1),
                          end: Alignment(1, 1),
                          colors: [DcColors.primary, DcColors.primaryDark],
                        ),
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: DcShadows.md,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        user.initials,
                        style: DcType.heading(
                          34,
                          weight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(user.displayName, style: DcType.h2()),
                    Text('@${user.username}',
                        style: DcType.body(
                            size: 13.5,
                            weight: FontWeight.w600,
                            color: DcColors.primaryDark)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        if (user.email.isNotEmpty)
                          _chip(user.email, Icons.alternate_email_rounded),
                        if (profile.location.isNotEmpty)
                          _chip(profile.location, Icons.location_on_outlined),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _quickStat(
                              t('profile.predictions', 'Predictions'),
                              Icons.center_focus_strong_outlined,
                              DcColors.primary,
                              Routes.history,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _quickStat(
                              t('profile.tracked_lesions', 'Tracked lesions'),
                              Icons.calendar_month_outlined,
                              DcColors.accent,
                              Routes.tracker,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Quick access + settings.
        Row(
          children: [
            Expanded(
              child: AppCard(
                onTap: () => context.push(Routes.dashboard),
                child: Column(
                  children: [
                    const Icon(Icons.space_dashboard_outlined,
                        color: DcColors.primary, size: 24),
                    const SizedBox(height: 8),
                    Text(t('nav.dashboard', 'Dashboard'), style: DcType.small(
                        weight: FontWeight.w700, color: DcColors.text)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppCard(
                onTap: () => context.push(Routes.settings),
                child: Column(
                  children: [
                    const Icon(Icons.settings_outlined,
                        color: DcColors.secondary, size: 24),
                    const SizedBox(height: 8),
                    Text(t('app.profile.settings', 'Settings'),
                        style: DcType.small(
                            weight: FontWeight.w700, color: DcColors.text)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Details.
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                      child:
                          Text(t('profile.details', 'Profile details'), style: DcType.h5())),
                  if (!_editing)
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _editing = true),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(t('profile.edit_profile', 'Edit profile')),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (!_editing) ...[
                _detailTile(t('profile.name', 'Name'), user.displayName),
                _detailTile(t('profile.username', 'Username'), user.username),
                _detailTile(t('profile.email', 'Email'),
                    user.email.isEmpty
                        ? t('app.profile.add_email_hint',
                            '— add an e-mail to enable password reset —')
                        : user.email),
                _detailTile(t('profile.phone', 'Phone'),
                    profile.phone.isEmpty ? '—' : profile.phone),
                _detailTile(t('profile.sex', 'Sex'), _sexLabel(profile.sex)),
                _detailTile(t('profile.age', 'Age'), profile.age?.toString() ?? '—'),
                _detailTile(t('profile.location', 'Location'),
                    profile.location.isEmpty ? '—' : profile.location),
              ] else ...[
                DcTextField(controller: _name, label: t('profile.name', 'Name')),
                const SizedBox(height: 10),
                DcTextField(
                  controller: _email,
                  label: t('profile.email', 'Email'),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 10),
                DcTextField(controller: _phone, label: t('profile.phone', 'Phone')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _sex,
                  decoration: InputDecoration(labelText: t('profile.sex', 'Sex')),
                  items: [
                    DropdownMenuItem(value: '', child: Text('—')),
                    DropdownMenuItem(
                        value: 'female',
                        child: Text(t('app.profile.sex_female', 'Female'))),
                    DropdownMenuItem(
                        value: 'male',
                        child: Text(t('app.profile.sex_male', 'Male'))),
                    DropdownMenuItem(
                        value: 'other',
                        child: Text(t('app.profile.sex_other', 'Other'))),
                    DropdownMenuItem(
                        value: 'prefer_not_to_say',
                        child: Text(t('app.profile.sex_not_say',
                            'Prefer not to say'))),
                  ],
                  onChanged: (v) => setState(() => _sex = v ?? ''),
                ),
                const SizedBox(height: 10),
                DcTextField(
                  controller: _age,
                  label: t('profile.age', 'Age'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                DcTextField(
                    controller: _location,
                    label: t('profile.location', 'Location')),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DcButton.primary(
                        label: _saving
                            ? t('app.profile.saving', 'Saving…')
                            : t('profile.save', 'Save changes'),
                        onPressed: _saving ? null : _save,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DcButton.outline(
                        label: t('common.cancel', 'Cancel'),
                        onPressed: () {
                          _fillForm();
                          setState(() => _editing = false);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: DcType.small(color: DcColors.danger)),
              ],
              if (_success != null) ...[
                const SizedBox(height: 10),
                Text(_success!, style: DcType.small(color: DcColors.accent)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Sign out.
        SizedBox(
          width: double.infinity,
          child: DcButton.outlineDanger(
            label: t('nav.sign_out', 'Sign out'),
            icon: Icons.logout_rounded,
            onPressed: _logout,
          ),
        ),
      ],
    );
  }

  String _sexLabel(String sex) => switch (sex) {
        'female' => _t('app.profile.sex_female', 'Female'),
        'male' => _t('app.profile.sex_male', 'Male'),
        'other' => _t('app.profile.sex_other', 'Other'),
        'prefer_not_to_say' => _t('app.profile.sex_not_say', 'Prefer not to say'),
        _ => '—',
      };

  Widget _chip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: DcColors.bgSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DcColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: DcColors.textMuted),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: DcType.xs(),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickStat(String label, IconData icon, Color color, String route) {
    return InkWell(
      borderRadius: BorderRadius.circular(DcRadii.md),
      onTap: () => context.push(route),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: DcColors.bgSoft,
          borderRadius: BorderRadius.circular(DcRadii.md),
          border: Border.all(color: DcColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(DcRadii.sm),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: DcType.small(weight: FontWeight.w600, color: DcColors.text),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18,
                color: DcColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _detailTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: DcColors.bgSoft,
          borderRadius: BorderRadius.circular(DcRadii.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style: DcType.xs(
                    size: 10,
                    weight: FontWeight.w700,
                    color: DcColors.textMuted)),
            const SizedBox(height: 2),
            Text(value, style: DcType.body(size: 14)),
          ],
        ),
      ),
    );
  }
}
