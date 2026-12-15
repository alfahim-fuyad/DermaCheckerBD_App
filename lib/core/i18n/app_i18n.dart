/// EN ⇄ বাংলা i18n layer mirroring the website's client-side i18n engine
/// (static/js/main.js + window.DERMA_TRANSLATIONS).
///
/// Widget text is written with the site's exact English strings; Bengali
/// values come from the generated map extracted from the website's own
/// dictionaries (lib/core/i18n/translations.g.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translations.g.dart';

/// UI language, persisted like the website's `derma_lang` cookie.
enum AppLanguage { en, bn }

class AppI18n {
  AppI18n._();

  /// Translate `key` with an English fallback that matches the website copy.
  static String t(
    BuildContext context,
    String key,
    String fallback, {
    Map<String, String> params = const {},
  }) {
    final lang = switch (InheritedLang.of(context)) {
      AppLanguage.bn => AppLanguage.bn,
      _ => AppLanguage.en,
    };
    String value = fallback;
    if (lang == AppLanguage.bn) {
      value = kTranslationsBn[key] ?? fallback;
    } else {
      value = kTranslationsEn[key] ?? fallback;
    }
    params.forEach((k, v) => value = value.replaceAll('{$k}', v));
    return value;
  }
}

/// Simple InheritedWidget carrying the active language down the tree.
class InheritedLang extends InheritedWidget {
  const InheritedLang({
    super.key,
    required this.language,
    required super.child,
  });

  final AppLanguage language;

  static AppLanguage of(BuildContext context) {
    final widget =
        context.dependOnInheritedWidgetOfExactType<InheritedLang>();
    return widget?.language ?? AppLanguage.en;
  }

  @override
  bool updateShouldNotify(InheritedLang oldWidget) =>
      oldWidget.language != language;
}

/// Locale state provider (EN / বাংলা toggle).
///
/// The choice is persisted to SharedPreferences (`dc_lang`) so the app
/// reopens in the language the user picked — like the website's
/// `derma_lang` cookie. Splash restores it before any screen renders.
class LocaleNotifier extends Notifier<AppLanguage> {
  static const String _prefsKey = 'dc_lang';

  @override
  AppLanguage build() => AppLanguage.en;

  /// Restore the persisted language at startup (called from splash).
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(_prefsKey) == 'bn'
        ? AppLanguage.bn
        : AppLanguage.en;
  }

  Future<void> set(AppLanguage lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, lang == AppLanguage.bn ? 'bn' : 'en');
  }
}

final localeProvider =
    NotifierProvider<LocaleNotifier, AppLanguage>(LocaleNotifier.new);

/// Convenience: wrap the app to provide the language to `AppI18n.t`.
class AppLangScope extends ConsumerWidget {
  const AppLangScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider);
    return InheritedLang(language: lang, child: child);
  }
}

/// Shortcut used inside widgets: `final t = T.of(context);`
class T {
  T._();

  static String of(BuildContext context, String key, String fallback,
          {Map<String, String> params = const {}}) =>
      AppI18n.t(context, key, fallback, params: params);
}
