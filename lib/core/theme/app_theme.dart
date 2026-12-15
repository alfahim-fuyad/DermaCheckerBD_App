/// Material 3 theme configured so widgets look like the website without
/// redesigning it: white backgrounds, teal primary, Inter body font,
/// Plus Jakarta Sans headings, 8/12/18px radii and the site's input ring.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';

ThemeData buildDcTheme() {
  const colorScheme = ColorScheme.light(
    primary: DcColors.primary,
    onPrimary: Colors.white,
    primaryContainer: DcColors.primarySoft,
    onPrimaryContainer: DcColors.primaryDark,
    secondary: DcColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: DcColors.secondarySoft,
    onSecondaryContainer: DcColors.secondary,
    error: DcColors.danger,
    surface: DcColors.bg,
    onSurface: DcColors.text,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: DcColors.bg,
    fontFamily: DcType.bodyFamily,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: _textTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      titleTextStyle: TextStyle(
        fontFamily: DcType.headingFamily,
        fontSize: 16.8,
        fontWeight: FontWeight.w700,
        color: DcColors.text,
        letterSpacing: -0.02,
        height: 1.2,
      ),
      iconTheme: IconThemeData(color: DcColors.text),
    ),
    cardTheme: CardThemeData(
      color: DcColors.bgCard,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.lg),
        side: const BorderSide(color: DcColors.border),
      ),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: const DividerThemeData(
      color: DcColors.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: DcColors.bg,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
        borderSide: const BorderSide(color: DcColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
        borderSide: const BorderSide(color: DcColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
        borderSide: const BorderSide(color: DcColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
        borderSide: const BorderSide(color: DcColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
        borderSide: const BorderSide(color: DcColors.danger, width: 1.5),
      ),
      labelStyle: DcType.body(size: 14.4, color: DcColors.textMuted),
      hintStyle: DcType.body(size: 14.4, color: DcColors.textLight),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: DcColors.primarySoft,
      labelStyle: DcType.xs(
        color: DcColors.primaryDark,
        weight: FontWeight.w700,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: DcColors.text,
      contentTextStyle: DcType.body(color: Colors.white, size: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: DcColors.bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.md),
      ),
      titleTextStyle: DcType.h4(),
      contentTextStyle: DcType.body(color: DcColors.textMuted),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: DcColors.bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(DcRadii.lg)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: DcColors.primary,
      linearTrackColor: DcColors.primarySoft,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? DcColors.primary
            : Colors.white,
      ),
      side: const BorderSide(color: DcColors.borderStrong),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? DcColors.primary
            : DcColors.borderStrong,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? DcColors.primary
            : DcColors.borderStrong,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: DcColors.textMuted,
      titleTextStyle: DcType.body(size: 14.5, weight: FontWeight.w600),
      subtitleTextStyle: DcType.small(),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.sm),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: DcColors.primary,
      unselectedLabelColor: DcColors.textMuted,
      indicatorColor: DcColors.primary,
      dividerColor: DcColors.border,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: DcColors.primaryDark,
        textStyle: DcType.body(size: 14, weight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DcRadii.sm),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: DcColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x1F0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.md),
      ),
      textStyle: DcType.body(size: 14),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: DcColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DcRadii.lg),
      ),
      headerBackgroundColor: DcColors.primary,
      headerForegroundColor: Colors.white,
      headerHeadlineStyle:
          DcType.heading(26, weight: FontWeight.w800, color: Colors.white),
      headerHelpStyle: DcType.xs(
          size: 11.5,
          weight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.85)),
      dayStyle: DcType.body(size: 13.5),
      weekdayStyle:
          DcType.xs(size: 11, weight: FontWeight.w700, color: DcColors.textMuted),
      yearStyle: DcType.body(size: 14, weight: FontWeight.w600),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: DcColors.text,
        borderRadius: BorderRadius.circular(DcRadii.sm),
      ),
      textStyle: DcType.xs(size: 11.5, color: Colors.white),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      preferBelow: true,
    ),
    scrollbarTheme: const ScrollbarThemeData(
      thickness: WidgetStatePropertyAll(4),
      radius: Radius.circular(999),
      thumbColor: WidgetStatePropertyAll(DcColors.borderStrong),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      iconColor: DcColors.primary,
      collapsedIconColor: DcColors.textMuted,
      backgroundColor: DcColors.bg,
      collapsedBackgroundColor: DcColors.bg,
    ),
  );
}

TextTheme _textTheme(TextTheme fallback) {
  TextStyle f(TextStyle? s, {String? family}) =>
      (s ?? const TextStyle()).copyWith(fontFamily: family ?? DcType.bodyFamily);
  return TextTheme(
    displayLarge: f(fallback.displayLarge, family: DcType.headingFamily),
    displayMedium: f(fallback.displayMedium, family: DcType.headingFamily),
    displaySmall: f(fallback.displaySmall, family: DcType.headingFamily),
    headlineLarge: f(fallback.headlineLarge, family: DcType.headingFamily),
    headlineMedium: f(fallback.headlineMedium, family: DcType.headingFamily),
    headlineSmall: f(fallback.headlineSmall, family: DcType.headingFamily),
    titleLarge: f(fallback.titleLarge, family: DcType.headingFamily),
    titleMedium: f(fallback.titleMedium, family: DcType.headingFamily),
    titleSmall: f(fallback.titleSmall, family: DcType.headingFamily),
    bodyLarge: f(fallback.bodyLarge),
    bodyMedium: f(fallback.bodyMedium),
    bodySmall: f(fallback.bodySmall),
    labelLarge: f(fallback.labelLarge),
    labelMedium: f(fallback.labelMedium),
    labelSmall: f(fallback.labelSmall),
  );
}
