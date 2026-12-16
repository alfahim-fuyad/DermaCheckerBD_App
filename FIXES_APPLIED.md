# Fixes applied — 2026-12-16

All changes are in `lib/` (app code) and `lib/core/i18n/translations.g.dart`
(EN + বাংলা strings). No backend change is required; the optional
`backend_extensions/` module is untouched.

## 1. Smart Photo Guide — text alignment / overflow fixed
- The "Applicable preprocessing operations" pills on the quality-checker
  page used an unbounded `Row` inside a `Wrap`, so long texts
  ("Brightness normalization — Adjustable with the slider", …) ran off the
  right edge of the screen and were clipped.
  `lib/widgets/customize_enhance_section.dart` (`_opChip`) now bounds each
  chip to the available width and lets the text wrap inside the pill.

## 2. Prediction result page — back button added
- The result screen previously had no back arrow, and the Scan / Enhance
  flows opened it with `pushReplacement` (empty navigation stack).
  - `lib/screens/prediction/scan_screen.dart` and
    `lib/widgets/customize_enhance_section.dart` now open the result page
    with `context.push` so the route stack is preserved.
  - `lib/screens/prediction/prediction_result_screen.dart` shows an explicit
    back arrow (`DcBackLeading`) in every state (loading, error, report):
    it pops when a back stack exists, otherwise it goes Home.

## 3. Guest prediction — no more technical/backend messages
- The old dialog title said "Guest prediction needs the backend extension"
  and the body exposed module/deployment details. Guests now get a clean,
  friendly message: "Guest Mode isn't available right now — sign in to run
  the full analysis…", with Cancel / Sign In actions.
  (`scan_screen.dart`, `customize_enhance_section.dart`,
  `lib/services/ext_service.dart`).
- The Smart Photo Guide on-device fallback note no longer mentions backend
  modules — it simply says live checks are temporarily unavailable and the
  report was computed on the device with the same checks.
- The result page footer now reads "AI model: …" instead of "backend: …"
  and hides the line when empty. The scan privacy note no longer mentions
  "Django backend" / "chatbot API".

## 4. Guest vs authenticated handling — consistent friendly errors
- `ExtensionUnavailable` (reliability check, multi-image comparison, lesion
  PDF, quality check) now surfaces "This feature is temporarily
  unavailable…" everywhere — never module names, endpoints or deployment
  info (`reliability_screens.dart`, `multi_image_screen.dart`,
  `tracker_screens.dart`).
- Google sign-in failures show a friendly fallback (use e-mail sign-in or
  the website) — no OAuth/client-configuration details
  (`login_screen.dart`, `auth_service.dart`).
- Generic exception handlers across scan, login, signup, doctors, chatbot,
  PDF download and image picking no longer dump raw `e.toString()` to the
  user — all show short friendly messages (EN + বাংলা).

## 5. Forgot password — OTP step always shows (full flow fixed)
- Root cause: step 1 only advanced when the exact verify-OTP page was
  detected in the POST response. When the backend had already e-mailed the
  code but the response shape differed, the app stayed on step 1 — the code
  arrived by e-mail but no OTP boxes appeared.
- `lib/services/auth_service.dart` now uses lenient, stage-based detection:
  - `requestPasswordReset` succeeds when the e-mail request stage is behind
    us (verify/reset page reached, or the response simply no longer asks
    for the e-mail). Only an HTTP error or the e-mail form re-rendering
    counts as failure.
  - `verifyOtp` succeeds when the code-entry stage is behind us; a
    re-rendered code form (wrong/expired code) still shows the server's
    honest message.
  - `resetPassword` succeeds when the SetPasswordForm is no longer shown.
- `forgot_password_screen.dart`: every step catches unexpected errors
  (the spinner can never get stuck) and, since the backend normally e-mails
  the code even when the response shape surprises the client, step 1 also
  advances to the OTP step in that case.
- `OtpBoxes` (`lib/widgets/dc_inputs.dart`): first box autofocuses (keyboard
  opens with the verify step) and pasting the whole 6-digit code into any
  box distributes the digits across all boxes.

## 6. Verification
- `test/forgot_password_flow_test.dart` logic traced against the new
  detection rules (full flow, wrong code, lost session, network error all
  behave as the tests expect).
- Live probe of `https://dermacheckerbd.hostless.app/accounts/forgot-password/`
  confirmed the GET → POST → 302 → verify-OTP chain still works with the
  new rules.
- Brace/paren balance and import checks ran on every modified file
  (no Dart SDK in the build sandbox, so `flutter analyze` should be run
  locally before release: `flutter analyze && flutter test`).

---

# Update 2 — login-gated features, PDF viewer back, Google sign-in fix (2026-12-16)

## 7. Account-only features now show the LOGIN PAGE (router guard)
Per requirement, entering these while signed out now goes straight to the
login page — only signed-in users can use them:
- Skin Image Prediction (`/scan` — the Analyze tab)
- Prediction Reliability (`/reliability`) + Reliability Dashboard
  (`/reliability/dashboard`)
- Multi-Image Comparison (`/multi-image`)
- Lesion Follow-up Tracker (`/tracker`, `/tracker/new`, `/tracker/:id`)
- Prediction History (`/history`)
- Profile (`/profile`) — plus the flows that belong to these features
  (dashboard, settings, prediction results, PDF viewer).
- Public browsing stays open: Home, Skin Health Library, Smart Photo Guide,
  Nearby Doctors, Warning-Sign Checker, AI Assistant, About/Privacy.
- `app_router.dart` redirects to `/login?from=<original>` via a new
  `redirect` + `refreshListenable` (fires on every auth change); after
  sign-in OR sign-up the user lands back on the feature they tapped
  (`LoginScreen`/`SignupScreen` gained a `returnTo` parameter, and the
  login↔signup links carry it along).

## 8. PDF download/viewer fix on the prediction result page
- Real bug fixed: `pdf_viewer_screen.dart` had wrong relative imports
  (`../../core/…` from `lib/widgets/` — unresolvable, breaks the build /
  PDF viewer). Now `../core/…`.
- `context.openPdf` now uses `push` (was `go`), so the viewer sits on top
  of the result page, and the viewer got an explicit back arrow — Back
  returns to the prediction report.

## 9. Google sign-in — real root cause fixed app-side
- The build recipe uses `--dart-define-from-file=.env`, where
  `DC_GOOGLE_WEB_CLIENT_ID=` was present but EMPTY. Dart treats that as a
  real empty value and OVERRODE the code default — every build shipped
  with an empty `serverClientId`, so native Google sign-in failed before
  the account chooser (sign_in_failed / no idToken). The public web client
  ID is now committed in `.env` / `.env.example`, and `login_screen.dart`
  falls back to the website client ID when the define arrives empty.
- Live probes: `POST /api/ext/auth/google/` is still 404 (backend
  extension not deployed) — until it is deployed the app shows its
  friendly fallback (e-mail sign-in / "Open website" which starts the
  website's working `/oauth/google/login/` flow directly).
  `GOOGLE_SIGNIN_ANDROID_FIX.md` now documents the exact remaining manual
  steps (Google Cloud Console Android client with SHA-1
  `37:82:F1:5C:CF:54:55:98:BF:00:9F:7F:B3:D9:65:A7:25:4E:40:29` — verified
  against the committed keystore — plus the extension deployment).
