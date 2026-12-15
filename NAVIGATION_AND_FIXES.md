# DermaCheckerBD — dashboard / Smart Photo Guide / system-back fixes

## 4. Round 2 — homepage, guest option, and the real dashboard bug

### Dashboard blank white card (root cause found by rendering the screen)

The dashboard layout was collapsing during layout: `_quickActionGrid` used
`Row(crossAxisAlignment: CrossAxisAlignment.stretch)` inside the
`SingleChildScrollView` (unbounded height) → "BoxConstraints forces an
infinite height" → **330 cascading layout exceptions** → in a release
build the failed region paints as one big blank white card covering the
top of the dashboard and hiding the content. Fixed by wrapping each
quick-action row in `IntrinsicHeight` (equal-height tiles preserved).

Verified by headless render: `flutter test test/dashboard_golden_test.dart
--update-goldens` renders the signed-in dashboard with fake data — before
the fix: 330 exceptions; after: **0 exceptions, clean render** (golden
image at `test/goldens/dashboard_phone.png`).

Also fixed while rendering: `DcBrandRow` (logo + wordmark) could overflow
its app-bar title slot by ~90px on narrow layouts — now scales down as a
whole (`FittedBox`) instead of clipping.

### Homepage fixes

- **Dashboard button next to the logo removed** (the small
  `space_dashboard` shortcut in the Home app bar, `DcBrandRowInline`). The
  dashboard stays reachable from the drawer menu.
- **Interactive preview stat cards** (`StatBlock`): the value used a fixed
  26px heading inside ~80px cards — "87/100" overflowed. Now 22px with
  `FittedBox(scaleDown)` + 2-line labels, applied to every stat row (home,
  reliability, multi-image).
- **Feature carousel clipped ~22px at the bottom of every slide**: the
  slide height formula used `maxWidth − 88` but the real card padding is
  `maxWidth − 60` → every slide was computed 21px too short. Fixed the
  base and added `ceilToDouble()` for the fractional 4:3 height.
- **"nv · top class (demo)" chip row** could overflow 24px on narrow
  widths — the long chip is now flex-sized (ellipsis engages when tight).
- **AppBadge pill** (hero eyebrow) now scales down long labels instead of
  overflowing on narrow screens.

### Guest user option removed

The guest-mode UI surfaces were removed; signed-out visitors now see plain
Sign in affordances:

- drawer: "Guest Mode is on" note card removed (Sign In entry kept),
- scan screen: "Guest Mode — temporary result" banner removed,
- Profile (signed out): retitled from "You are browsing as a guest" to
  "Sign in to your account".

Note: the signed-out fallback flows themselves still function (they are
state handling, not user-facing guest options). If you want guest mode
fully disabled (require sign-in before any scan), that is a separate
routing change — ask for it and it will be wired into the same go_router
setup.

## 1. Dashboard — app did not build (compile error)

`_dailyBar` passed `.clamp(1, 50)` (static type `num`) to fl_chart's
`BarChartData.maxY`, which is `double?` in fl_chart 0.71. Dart 3 has no
implicit num→double downcast, so `flutter build` / `flutter analyze` failed
on this line and the whole app could not compile. Fixed by appending
`.toDouble()` (lib/screens/dashboard/dashboard_screen.dart).

Hardening: the dashboard models parsed counts with hard casts
(`(json['total_predictions'] ?? 0) as int`) — a float/string payload from
the backend would throw inside `fromJson` and the dashboard would show
"could not reach the server" despite a successful request. All dashboard
(and related) models now parse through the tolerant helpers in
`lib/core/utils/parse.dart` (`asInt` / `asDouble`):
DashboardStats, DailyCount, ClassDistribution, FollowUpPhoto, LesionRecord,
QuestionnaireQuestion/Result, DCUser, PredictionHistory,
PredictionService.clearAll.

Verified against the live backend: `GET /api/dashboard/` exists (403
unauthenticated = auth-gated, as designed).

## 2. Smart Photo Guide — quality check never ran (extension missing + compile error)

Diagnosis against the live backend: `POST /api/ext/quality/check/` returns
404 — the optional backend extension module (backend_extensions/mobile_ext)
is not deployed on the host, so the guide always fell into guide-only mode.

Fixes:

- **On-device quality check** (`lib/services/local_quality_service.dart`):
  when the extension is unavailable, the SAME heuristic checks now run
  locally (pure dart:ui, no new packages) — resolution, sharpness/blur
  (Laplacian variance on a 640 px analysis copy), brightness (mean
  luminance), exposure clipping, aspect/framing, skin plausibility. The
  report renders in the existing card UI (no redesign); values are real
  measurements, blur + resolution are hard gates for "suitable", and the
  info card explains the report was computed on-device. Deploying the
  bundled extension later restores the server-side check automatically
  (it stays the primary path).
- **Stuck-spinner fix**: `_check()` only caught Extension/Api exceptions —
  any other error (unreadable file, unexpected payload) left "Checking
  quality…" spinning forever. It now has a catch-all that surfaces a clear
  error and stops the spinner.
- **Compile errors** in the widgets the report card renders
  (lib/widgets/result_widgets.dart): `ConfidenceBar` passed a `num` from
  `.clamp()` to `FractionallySizedBox.widthFactor` (double?) and
  `QualityGauge` put `num` values into `LinearGradient.stops`
  (List<double>) — both build-breaking in Dart 3; fixed with `.toDouble()`.
  The home carousel had the same class of bug feeding `Offset.lerp`
  (lib/widgets/home_carousel.dart).

## 3. Android system back button — single navigation system (go_router + PopScope)

Implemented with the modern `PopScope.onPopInvokedWithResult` API; the same
API is used everywhere (no second navigation system introduced):

| Where you are | Back press result |
| --- | --- |
| Any nested/pushed page (scan flow, drawer-opened features, records) | Pops to the previous screen (natural route popping) |
| Analyze · History · Assistant · Profile tab | Goes to the Home tab (branch state preserved by StatefulShellRoute) |
| Home tab | Exit dialog: **"Exit DermaCheckerBD?"** / **"Are you sure you want to exit the app?"** with **Cancel** / **Exit** |
| Root-level splash · onboarding · login · signup · forgot password (nothing to pop) | Same exit-confirmation dialog |
| Login/signup pushed (e.g. from the drawer) | Pops to the previous screen (ExitConfirmScope checks `context.canPop()`) |

- **Cancel** dismisses the dialog; tapping the barrier does the same.
- **Exit** closes the application normally (`SystemNavigator.pop()`).
- Physical back button and gesture navigation are both routed through the
  same PopScope handlers.
- Bottom navigation state and all screen designs are unchanged.
- The dialog texts use the required strings verbatim as i18n fallbacks
  (`app.exit.title` / `app.exit.message` / `app.exit.confirm`).

Shared implementation: `confirmExit()` + `ExitConfirmScope` in
lib/widgets/app_chrome.dart; HomeShell pins `canPop: false` and switches
branches or shows the dialog (lib/screens/home/home_shell.dart).

## Verification

- `flutter analyze` (Flutter 3.50.3 / Dart 3.14.3): **0 errors, 0
  warnings** — 90 info-level lints remain, of which ~60 are the Flutter
  3.50 advisory that `package:flutter/material.dart` is deprecated in
  favour of the new `material_ui` library (fires on every file of any
  Flutter app; harmless for this project's SDK `^3.9.0`) and the rest are
  pre-existing style hints (naming/underscore preferences), left untouched
  to keep the diff minimal. One pre-existing COMPILE error was found and
  fixed during this pass: `_QuestionRow.t()` in the Warning Signs screen
  referenced `context` outside `build`
  (lib/screens/questionnaire/questionnaire_screen.dart).
- Dart bracket-balance scanner: 65 files OK.
