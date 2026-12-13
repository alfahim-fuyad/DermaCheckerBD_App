/// Typography replicating the website exactly:
/// body = Inter (16px/1.6 desktop, 15px mobile), headings = Plus Jakarta Sans
/// (700, letter-spacing −0.02em), mono = JetBrains Mono, Bengali = Noto Sans
/// Bengali (lh 1.7).
library;

import 'package:flutter/material.dart';
import 'app_colors.dart';

class DcType {
  DcType._();

  static const String bodyFamily = 'Inter';
  static const String headingFamily = 'PlusJakartaSans';
  static const String monoFamily = 'JetBrainsMono';
  static const String banglaFamily = 'NotoSansBengali';

  /// Base body style (html 16px, mobile ≤575.98px → 15px).
  static const double bodySize = 15;
  static const double bodyHeight = 1.6;

  static TextStyle body({
    double? size,
    Color? color,
    FontWeight? weight,
    double? height,
    String? family,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: family ?? bodyFamily,
      fontSize: size ?? bodySize,
      height: height ?? bodyHeight,
      color: color ?? DcColors.text,
      fontWeight: weight ?? FontWeight.w400,
      letterSpacing: letterSpacing,
    );
  }

  /// Headings: heading font, 700, −0.02em, lh 1.2 (h1 lh 1.1).
  static TextStyle heading(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.02,
    double? height,
  }) {
    return TextStyle(
      fontFamily: headingFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? DcColors.text,
      letterSpacing: letterSpacing,
      height: height ?? 1.2,
    );
  }

  /// h1 2.25rem → mobile 1.6rem (per mobile-responsive.css).
  static TextStyle h1({Color? color}) =>
      heading(25.6, weight: FontWeight.w800, color: color, height: 1.1);

  /// h2 1.875rem → mobile 1.35rem.
  static TextStyle h2({Color? color}) => heading(21.6, color: color);

  /// h3 1.5rem → mobile 1.15rem.
  static TextStyle h3({Color? color}) => heading(18.4, color: color);

  static TextStyle h4({Color? color}) => heading(16.8, color: color);

  static TextStyle h5({Color? color}) => heading(15.4, color: color);

  /// `.lead` 1.125rem muted lh 1.7.
  static TextStyle lead({Color? color}) => body(
        size: 16.5,
        color: color ?? DcColors.textMuted,
        height: 1.7,
      );

  static TextStyle small({
    Color? color,
    FontWeight? weight,
    double? size,
  }) =>
      body(size: size ?? 13, color: color ?? DcColors.textMuted, weight: weight);

  static TextStyle xs({
    Color? color,
    FontWeight? weight,
    double? size,
  }) =>
      body(size: size ?? 12, color: color ?? DcColors.textMuted, weight: weight);

  /// Mono text (JetBrains Mono) for reference ids / class codes / numbers.
  static TextStyle mono({
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: size,
        color: color ?? DcColors.textMuted,
        fontWeight: weight,
      );

  /// Bengali text (Noto Sans Bengali, lh 1.7).
  static TextStyle bangla({
    double? size,
    Color? color,
    FontWeight? weight,
  }) =>
      TextStyle(
        fontFamily: banglaFamily,
        fontSize: size ?? bodySize,
        height: 1.7,
        color: color ?? DcColors.text,
        fontWeight: weight ?? FontWeight.w400,
      );

  /// Hero title clamp(2.2rem, 5vw, 3.5rem) → mobile ≈ 2rem/800/1.08.
  static TextStyle heroTitle({Color? color}) => heading(
        32,
        weight: FontWeight.w800,
        color: color,
        letterSpacing: -0.03,
        height: 1.08,
      );

  /// Section-head title clamp(1.75rem, 3.5vw, 2.5rem) → mobile 1.55rem/800.
  static TextStyle sectionTitle({Color? color}) => heading(
        24.8,
        weight: FontWeight.w800,
        color: color,
        letterSpacing: -0.02,
      );

  /// Eyebrow badge 0.78rem uppercase 700 ls 0.08em primary.
  static TextStyle eyebrow({
    Color? color,
    double size = 12.5,
  }) =>
      TextStyle(
        fontFamily: bodyFamily,
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color ?? DcColors.primary,
        letterSpacing: 0.9,
      );
}
