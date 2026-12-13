/// Design tokens extracted 1:1 from the website's
/// `static/css/base/variables.css` (+ predictor-result.css report tokens).
///
/// The website is the single source of truth: every color here exists in the
/// site's CSS custom properties.
library;

import 'package:flutter/material.dart';

class DcColors {
  DcColors._();

  // Backgrounds.
  static const Color bg = Color(0xFFFFFFFF);
  static const Color bgSoft = Color(0xFFF8FAFC);
  static const Color bgCard = Color(0xFFFFFFFF);

  // Brand.
  static const Color primary = Color(0xFF0D9488); // --primary
  static const Color primaryDark = Color(0xFF0F766E); // --primary-dark
  static const Color primarySoft = Color(0xFFCCFBF1); // --primary-soft
  static const Color secondary = Color(0xFF2563EB); // --secondary
  static const Color secondarySoft = Color(0xFFDBEAFE); // --secondary-soft
  static const Color accent = Color(0xFF16A34A); // --accent
  static const Color warning = Color(0xFFF59E0B); // --warning
  static const Color danger = Color(0xFFDC2626); // --danger
  static const Color dangerSoft = Color(0xFFFEE2E2); // --danger-soft

  // Text.
  static const Color text = Color(0xFF0F172A); // --text
  static const Color textMuted = Color(0xFF64748B); // --text-muted
  static const Color textLight = Color(0xFF94A3B8); // --text-light

  // Borders.
  static const Color border = Color(0xFFE2E8F0); // --border
  static const Color borderStrong = Color(0xFFCBD5E1); // --border-strong

  // Result banner palettes (predictor result banners).
  static const Color bannerBenignBg = Color(0xFFECFDF5);
  static const Color bannerBenignBg2 = Color(0xFFD1FAE5);
  static const Color bannerBenignBorder = Color(0xFF6EE7B7);
  static const Color bannerBenignText = Color(0xFF065F46);

  static const Color bannerMalignantBg = Color(0xFFFDF2F2);
  static const Color bannerMalignantBg2 = Color(0xFFFEE2E2);
  static const Color bannerMalignantBorder = Color(0xFFFCA5A5);
  static const Color bannerMalignantText = Color(0xFF991B1B);

  static const Color bannerPremalignBg = Color(0xFFFFFBEB);
  static const Color bannerPremalignBg2 = Color(0xFFFEF3C7);
  static const Color bannerPremalignBorder = Color(0xFFFCD34D);
  static const Color bannerPremalignText = Color(0xFF92400E);

  // Medical disclaimer.
  static const Color disclaimerBg = Color(0xFFFDF2F2);
  static const Color disclaimerBg2 = Color(0xFFFFFBEB);
  static const Color disclaimerBorder = Color(0xFFFCA5A5);
  static const Color disclaimerText = Color(0xFF7F1D1D);
  static const Color disclaimerStrong = Color(0xFF991B1B);

  static const Color confWarnBg = Color(0xFFFFFBEB);
  static const Color confWarnBg2 = Color(0xFFFFF7ED);
  static const Color confWarnBorder = Color(0xFFF59E0B);
  static const Color confWarnText = Color(0xFF713F12);

  // Brand text coloring ("DermaChecker" ink, "B" green, "D" red).
  static const Color brandB = Color(0xFF16A34A);
  static const Color brandD = Color(0xFFDC2626);

  // ---- Report (result page) tokens — predictor-result.css ----
  static const Color reportInk = Color(0xFF173447);
  static const Color reportInkSoft = Color(0xFF345469);
  static const Color reportMuted = Color(0xFF6B7F8A);
  static const Color reportLine = Color(0xFFDCE7E8);
  static const Color reportCanvas = Color(0xFFF3F7F6);
  static const Color reportTeal = Color(0xFF147E78);
  static const Color reportTealDark = Color(0xFF0D6965);
  static const Color reportTealSoft = Color(0xFFE8F4F1);
  static const Color reportWarning = Color(0xFFA66B43);
  static const Color reportWarningSoft = Color(0xFFFBF3E9);
  static const Color reportDanger = Color(0xFFA84643);
  static const Color reportChipPass = Color(0xFF287260);
  static const Color reportChipPassBg = Color(0xFFEAF6F0);
  static const Color reportChipCaution = Color(0xFF94623D);
  static const Color reportTrack = Color(0xFFE7EFEE);

  // Privacy infra note (gradient teal→blue).
  static const Color infraNoteBg = Color(0xFFF0FDFA);
  static const Color infraNoteBg2 = Color(0xFFEFF6FF);

  // Google button (accounts.css).
  static const Color googleText = Color(0xFF1F2937);

  // Chatbot online dot.
  static const Color chatOnline = Color(0xFF4ADE80);
}

class DcShadows {
  DcShadows._();

  static List<Shadow> sm = const [
    Shadow(color: Color(0x0A0F172A), offset: Offset(0, 1), blurRadius: 2),
    Shadow(color: Color(0x0F0F172A), offset: Offset(0, 1), blurRadius: 3),
  ];

  static List<BoxShadow> md = const [
    BoxShadow(color: Color(0x0D0F172A), offset: Offset(0, 4), blurRadius: 12),
    BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 2), blurRadius: 4),
  ];

  static List<BoxShadow> lg = const [
    BoxShadow(color: Color(0x140F172A), offset: Offset(0, 18), blurRadius: 36),
    BoxShadow(color: Color(0x0A0F172A), offset: Offset(0, 4), blurRadius: 8),
  ];

  static List<BoxShadow> xl = const [
    BoxShadow(color: Color(0x1F0F172A), offset: Offset(0, 28), blurRadius: 60),
  ];

  /// `box-shadow: 0 6px 14px rgba(13,148,136,.28)` (primary buttons).
  static List<BoxShadow> primaryBtn = const [
    BoxShadow(color: Color(0x470D9488), offset: Offset(0, 6), blurRadius: 14),
  ];
}

class DcRadii {
  DcRadii._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 18;
  static const double xl = 24;
}

/// Motion tokens (variables.css).
const Duration kTransitionDuration = Duration(milliseconds: 200);
const Duration kSlowTransitionDuration = Duration(milliseconds: 400);
const Curve kTransitionCurve = Curves.easeInOutCubicEmphasized;
