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

---

# Update 3 — CI release build fix: OrDivider (2026-12-16)

CI run #38 failed with:
`lib/screens/auth/login_screen.dart:280:27: Error: The method 'OrDivider'
isn't defined for the type '_LoginScreenState'.`

Root cause: `OrDivider` was defined in `lib/screens/home/home_shell.dart`
while the login screen reached it through that file's import. The import
was mistakenly removed as "unused" (the symbol check looked for `HomeShell`
only), breaking the only usage of the widget. UI and auth logic untouched.

Fix (single definition, no duplicates, correct layering):

| File | Change |
|---|---|
| `lib/widgets/or_divider.dart` (new) | `OrDivider` moved here — the shared widgets layer. Same design: `Divider — small muted label — Divider` (DcType.xs), optional `label` (default "or continue with email"). |
| `lib/screens/home/home_shell.dart` | Definition removed from the shell screen file (it is a reusable widget, not shell-local). |
| `lib/screens/auth/login_screen.dart` | Imports `../../widgets/or_divider.dart`; call site unchanged (`OrDivider(label: …)` between the Google button and the e-mail form). |

Verified: exactly one `OrDivider` definition project-wide; symbol scan of
all touched files resolves every referenced class (SDK or lib definition);
no broken relative imports anywhere in `lib/`.

---

# Update 4 — tracker / warning-signs checker / prediction report polish (2026-12-16)

## Lesion Follow-up Tracker (lib/screens/tracker/tracker_screens.dart)

- Bengali plural bug: the photo-count chip appended an English "s"
  ("৩ ছবিs"). Now uses proper words: 1 → "photo", other → "photos"
  (both map to the same Bengali word via i18n).
- Tracker photos now load with the session `Authorization` header, same as
  prediction images — works whether media is public or protected.
- Deep-linked detail page while signed out no longer touches a null token;
  it shows the same unified login gate as the index (with sign-in
  hand-off that re-enters the loading state, so no "Record not found"
  flash).
- `setState` after every `await` is `mounted`-guarded (no more
  after-dispose errors when a screen is closed mid-request).
- Create form: the required Label is enforced in the UI — Create stays
  disabled until the label has text (live listener on the controller).
- Photo previews get `errorBuilder` (no red error box if a picked file
  disappears); photo date picker now accepts dates back to 2020.

## Warning Signs Checker (lib/screens/questionnaire/questionnaire_screen.dart)

- After "Evaluate my answers", the result card auto-scrolls into view —
  previously it appeared below the fold and looked like nothing happened.
- Answer progress is now a small progress bar + "n/10 answered".
- Changing an answer after evaluating marks the result stale with a
  visible hint ("Answers changed … evaluate again") instead of silently
  showing an outdated score.
- `mounted` guards around the evaluation request.

## Prediction Report (lib/screens/prediction/prediction_result_screen.dart)

- Quality and Stability cards are stacked full-width (they were squeezed
  into two ~170 dp columns on phones — text wrapped badly).
- The probabilities doughnut now carries a center summary: top class code,
  confidence %, and the "model confidence" caption in the empty middle.
- Analysis image is a consistent 280 dp tall report block (portrait phone
  photos no longer stretch the card arbitrarily).
- `mounted` guards on the detail load.

All changes verified with the static symbol/brace/import audit; no auth
flows or backend calls changed.

---

# Update 5 — CI fix: Gradle 9.5 + Flutter toolchain plugin resolution (2026-12-16)

## Symptom (run #41)

    Error resolving plugin [id: 'dev.flutter.flutter-plugin-loader', version: '1.0.0']
    > A problem occurred configuring project ':gradle'.
      > Could not find org.jetbrains.kotlin:kotlin-stdlib:2.3.20.
        Searched in: https://plugins.gradle.org/m2/... (only)
      > Could not parse POM kotlin-gradle-plugin/2.3.20.pom
        > Could not find org.jetbrains.kotlin:kotlin-gradle-plugins-bom:2.3.20.

## Root cause (verified live)

- Gradle wrapper 9.5.0 embeds Kotlin 2.3.20 for Kotlin-DSL script
  compilation (kotlin-dsl 6.5.7) and aligns the Kotlin Gradle plugin of
  the Flutter tools gradle included build to that version.
- Flutter's `packages/flutter_tools/gradle` included build declares NO
  `pluginManagement` repositories, so Gradle resolves its plugins from
  the Gradle Plugin Portal ONLY.
- The portal does not serve kotlin-stdlib / kotlin-gradle-plugins-bom
  2.3.20 (checked: HTTP 303/missing), while Maven Central has both
  (checked: HTTP 200). Resolution therefore fails before any Dart code
  is compiled — unrelated to the app source changes.
- Trigger: the workflow installed the latest stable Flutter each run
  (`channel: stable`, no version pin); a new stable changed the bundled
  Gradle/Kotlin pins inside flutter_tools and exposed the portal gap.

## Changes (CI workflow only — no app/toolchain version changes)

1. New step "Inject Gradle repositories (fixes Kotlin plugin resolution)":
   writes `~/.gradle/init.d/inject-repos.gradle.kts` which runs
   `beforeSettings { pluginManagement { repositories { google();
   mavenCentral(); gradlePluginPortal() } } }` — the standard Gradle
   pattern for giving every settings object (app + Flutter included
   build) access to Maven Central during plugin resolution.
2. Flutter pinned to current stable 3.50.3 so the toolchain cannot drift
   between runs again.

Local note: a local build on Gradle 9.5 + Flutter 3.50.x needs the same
one-time workaround — put the same init script in `~/.gradle/init.d/`.

---

# Update 6 — CI fix: missing foundation import in questionnaire screen (2026-12-16)

## Symptom (run #42)

    lib/screens/questionnaire/questionnaire_screen.dart:55:48: Error:
    The method 'mapEquals' isn't defined for the type '_QuestionnaireScreenState'.
    Target kernel_snapshot_program failed → :app:compileFlutterBuildRelease failed

## Root cause

The stale-result getter compares the evaluated-answer snapshot with the
current answers using `mapEquals`, which is exported by
`package:flutter/foundation.dart` — an import that was missing from the
file. `package:flutter/material.dart` does not re-export the collection
helpers, so the kernel snapshot compilation failed. Gradle, NDK and the
Kotlin/plugin fixes from Update 5 all completed fine in run #42; this
was the only Dart error reported.

## Change

- `lib/screens/questionnaire/questionnaire_screen.dart`: added
  `import 'package:flutter/foundation.dart';` (placed before the
  material import to satisfy directives_ordering). Nothing else in the
  app references foundation helpers (`mapEquals`/`listEquals`/`setEquals`
  /`compute`/`kIsWeb` swept — single occurrence), so no other files are
  touched.
