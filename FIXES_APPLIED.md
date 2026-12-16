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

---

# Update 7 — the six reported issues (2026-12-16)

All six user-reported failures were reproduced, root-caused against the
LIVE backend (`https://dermacheckerbd.hostless.app`) and fixed. No UI/UX
change anywhere — only the data layer, one background colour and error
handling were touched. Verified with `flutter analyze` (0 errors /
0 warnings on Dart 3.14.3 / Flutter 3.50.3), `flutter test`
(30 passing incl. 7 new parser regression tests; the single failure,
`auth_google_test`, fails identically on the tree BEFORE these changes —
pre-existing, unrelated) and a live end-to-end simulation of every fixed
flow with a fresh session.

## 1. Lesion Follow-up Tracker — page stays black

- Symptom: opening `/tracker` rendered the whole page on a black canvas.
- Root cause: the tracker index `Scaffold` set
  `backgroundColor: Colors.transparent`. The theme's scaffold background
  is `DcColors.bg` (white); a transparent scaffold paints nothing and the
  opaque route's black navigator canvas shows through. It was the ONLY
  screen in the app using a transparent scaffold background.
- Change: `lib/screens/tracker/tracker_screens.dart` — the override is
  removed, so the screen uses the same theme background as every other
  screen. Nothing else on the page changed.

## 2. History — not working (records not visible)

- Root cause: `AuthController.signup` never propagated the auth token
  into app state. `AuthService.signup` saves the DRF token to
  SessionStore and sets the client header, but the controller read
  `state.token` (null on a fresh signup) instead. Result: after signing
  up, `isAuthed` stayed false — the router bounced `/history` (and every
  other protected page) to the login screen and uploads silently ran the
  guest path, so users never saw their records.
- Change: `lib/providers/providers.dart` — `signup` now reads the token
  back from SessionStore and stores it in `AuthState`. Signing up signs
  the user in; history, tracker, dashboard and results are reachable
  immediately (login flow was already correct).

## 3. Prediction Reliability — "temporarily unavailable"

- Root cause (server-side, verified live): the standalone check calls
  `POST /api/ext/reliability/check/` from the OPTIONAL
  `backend_extensions/mobile_ext` Django module, which is NOT deployed
  on the current host — every `/api/ext/…` endpoint answers 404 (the
  core `/api/…` endpoints answer 403 = alive).
- Fix (app-side, no server change needed): new
  `lib/services/web_flow_service.dart` drives the site's OWN
  `/reliability/` page (session + CSRF, the exact mechanism the
  forgot-password flow already uses) — it runs the identical
  ReliabilityService server-side and its report markup is parsed into
  the same JSON shape the extension endpoint would return (agreement,
  stable/threshold, original prediction banner, per-variant table with
  per-transform predictions, flipped classes, confidence spread).
  `ExtService.reliabilityCheck` now falls back to it when the extension
  answers 404/501. All parsing anchors on `data-i18n` attribute names,
  `data-*` attributes and CSS classes — never translated text — so it
  works in every language the site serves. Rejections (non-skin image)
  surface the server's own message exactly like the API path.

## 4. Reliability Dashboard — functionality / data loading / UI

- Root cause: same auth bug as #2 — freshly signed-up users hit the
  dashboard signed-out ("Sign in to see your saved stability checks") or
  with no reachable data; additionally `_load()` caught only
  `ApiException`, so any unexpected failure left the screen on its
  spinner forever.
- Change: `lib/providers/providers.dart` (token fix) +
  `lib/screens/reliability/reliability_screens.dart` — `_load` now maps
  unexpected failures to a friendly retryable error (key
  `app.rd.load_failed`, Bengali string added to
  `lib/core/i18n/translations.g.dart`) instead of hanging. The UI itself
  is untouched.

## 5. Multi-Image Comparison — full workflow fixed

- Root cause: `POST /api/ext/multi/compare/` — same undeployed extension
  (404) as #3.
- Fix: `WebFlowService.multiCompareRaw` drives the site's own `/multi/`
  page (multipart field `images`, 2–6 files, session + CSRF) and parses
  the report (agreement %, modal class + category, disagreeing count,
  per-image rows with agrees/disagrees, recommendation) into the exact
  `MultiImageReport.fromJson` shape — uploads, processing, comparison
  results and display all work; `ExtService.compare` falls back to it.
  The multi-image screen itself is unchanged.

## 6. "Temporary service unavailable" when uploading an image

- Root cause (two stacked problems, both fixed):
  1. Guest uploads go through `POST /api/ext/guest/predict/` — 404
     (undeployed extension) → "temporarily unavailable".
  2. Signed-UP users were effectively signed OUT (issue #2), so even
     "logged-in" users hit the guest path and saw the same message.
- Fix: (a) the signup token fix routes users onto the working
  authenticated endpoint (`/api/predictions/upload/`, verified live:
  201 with the full record); (b) `ExtService.guestPredict` falls back to
  `WebFlowService.guestPredictRaw`, which drives the site's own
  `/predict/` page (the same pipeline every website guest uses — skin
  gate → wrong-input → quality → ResNet50 → reliability), follows the
  redirect to `/predict/result/REF/`, parses the full report
  (prediction, 7-class probabilities, quality gauge + 6 checks,
  reference id, image name) and enriches it with the complete per-variant
  reliability report from `/reliability/?reference_id=REF` of the SAME
  saved analysis. The record stays `temporary: true` (in-memory guest
  session) — nothing reaches any signed-in account's data.
- Upload reliability: every web-flow request gets one warm-up retry on
  5xx / transient network failures — the free-tier host 500s on the very
  first request after idle (observed live), which produced exactly the
  "temporary service unavailable" experience users reported.

## Extension endpoints — layered behaviour (no regression risk)

The `/api/ext/…` JSON endpoints remain the FIRST choice; the web-flow
fallback only activates on 404/501 (`ExtService._unavailable`). If the
optional `backend_extensions/mobile_ext` module is deployed later, the
app automatically uses it again — `backend_extensions/` ships unchanged.
The photo-guide quality check keeps its on-device fallback; the lesion
PDF summary and `POST /api/ext/auth/google/` still require the
extension (unchanged, honest friendly errors).

## Regression tests

- `test/web_flow_service_test.dart` (new, 7 tests) runs the parsers
  against REAL page markup captured from the live site
  (`test/fixtures/*.html`): guest prediction record + probabilities +
  quality checks, reliability stats + 5-variant table + spread,
  multi-image stats + rows + recommendation, rejection detection with
  the server message. The parser entry points are exposed via
  `@visibleForTesting` (same pattern as `AuthService.debugSetFlowAdapter`).
- Live simulation (fresh cookie jar, exactly the app's first-run path):
  GET /predict/ → CSRF → POST image → 302 `/predict/result/3D24871ABD37F15A/`
  → parsed NV 78.16% + 7 probabilities + 6 quality checks →
  `/reliability/?reference_id=…` returned the full variant table
  (agreement 100%, 5 transforms, 0 flips).
<<<<<<< HEAD
=======

---

# Update 8 — four follow-up issues (2026-12-16)

Verified with `flutter analyze` (0 errors / 0 warnings), `flutter test`
(35 passing, incl. 5 new parser tests; the single failure,
`auth_google_test`, fails identically on the tree before any of these
changes — pre-existing) and a live end-to-end simulation of the
questionnaire fallback with a fresh session.

## 1. Reliability dashboard — stat cards now render at the same size

- Symptom: the three stat cards per row had different heights whenever a
  label wrapped ("Average agreement" → 2 lines next to 1-line "Saved
  checks"), and longer values ("73.49%") scaled down to shorter lines.
- Change: `StatBlock` gained a `uniform` flag (fixed value row 27px +
  fixed 2-line label area 34px). The reliability dashboard (both stat
  rows), the reliability check report row and the multi-image result row
  pass `uniform: true`; every other screen (incl. home) keeps the exact
  original rendering — the home golden test passes unchanged.

## 2. Multi-image comparison — rejection now surfaces honestly

- Root cause: the `/multi/` page rejects a batch with
  `data-i18n="common.upload_rejected"` while the predict page uses
  `upload.rejected` — the fallback only knew the latter, so a batch with
  one non-skin image fell through to a misleading generic error instead
  of the server's real message (verified live:
  "test_lesion.jpg: this image was classified as non-skin.").
- Change: `WebFlowService.isRejected` now detects both markers; the
  screen-level `_compare` also gained a catch-all so an unexpected
  failure can never leave the compare button stuck/disabled.

## 3. Profile edit — phone / sex / age / location now stick

- Root cause (verified against the live backend): `PUT /api/auth/me/`
  DOES persist the profile fields (the website's own profile page shows
  them after the app's PUT — phone, sex, age, location all saved), but
  `GET /api/auth/me/` omits them from its response. The app therefore
  wiped them from its state right after every save and on every app
  start — "profile update not working".
- Change: the last saved profile is now cached per user in the secure
  store (`SessionStore.saveProfile/getProfile`) and merged into the user
  state on bootstrap, login, refresh and right after a successful save
  (`AuthController._withCachedProfile` in `lib/providers/providers.dart`).
  All cache reads/writes are best-effort — a storage failure can never
  break login. The cache survives logout (credentials-only clear) so a
  re-login still shows the saved profile. If the backend later exposes
  `profile` in /api/auth/me/, the server value takes precedence
  automatically.

## 4. Warning Signs Checker — "Evaluate my answers" now shows the result

- Root cause (verified live): `POST /api/questionnaire/` answers **500
  Server Error for every payload shape** (raw map, `{"answers": …}`,
  empty body — all 500). The server-side scoring itself is fine: the
  website's own `/warning-signs/` form evaluates the identical
  questionnaire and renders the result (verified with full answers,
  red-flag answers AND partial answers — only ABCD selected — the exact
  scenario reported).
- Change: `QuestionnaireService.evaluate` falls back to the website's
  form on 404/5xx (`WebFlowService.questionnaireEvaluateRaw`):
  GET /warning-signs/ → CSRF → POST url-encoded answers (unanswered
  questions omitted, exactly like the browser radios) → parse the result
  block (concern level via the semantic `risk.*` key + badge colour,
  score line, red-flag count with ids derived from the RF questions
  answered "yes", recommendations list). The screen also gained a
  catch-all so the button can never stick on "Evaluating…".

## Regression tests + fixtures

- New fixtures from the live site: `warning_signs_result.html`
  (moderate 4/14), `warning_signs_flags.html` (high + red flags),
  `multi_rejected.html` (per-image rejection).
- 5 new tests in `test/web_flow_service_test.dart`: full-answer result,
  red-flag result, partial ABCD-only result, form-only page → null, and
  multi rejection marker + server message.
- Live simulation (fresh cookie jar, ABCD-only): POST 200 in 1.8s →
  result parsed (moderate, 4/14, recommendations present).
>>>>>>> 89412ed (update version 1.2)
