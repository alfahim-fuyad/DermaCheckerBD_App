# DermaCheckerBD — Android App (Flutter)

Native Flutter application for **DermaCheckerBD**, reproducing the existing
website (https://dermacheckerbd.hostless.app/) 1:1 on Android and talking to
the **existing Django backend** through its documented `/api/` surface.
No WebView, no wrapper, no second backend, no invented endpoints.

> **Research disclaimer** — DermaCheckerBD is an experimental research
> prototype (East West University capstone project). It is NOT a medical
> device and does not provide a diagnosis. Predictions are unverified and
> may be wrong.

---

## 1. What is implemented

| Area | Status | Backend integration |
|---|---|---|
| Splash + onboarding (from How-It-Works content) | ✅ | `GET /api/auth/me/` session bootstrap |
| Login (username **or e-mail**), signup, logout | ✅ | `/api/auth/token/`, `/api/auth/signup/`, `/api/auth/logout/` |
| Session management (Keystore-backed token, 401 → auto-logout) | ✅ | Token header + `/api/auth/me/` |
| Forgot password (e-mail OTP, 6-digit boxes, resend cooldown) | ✅ | Drives the existing session/CSRF HTML flow |
| Google sign-in | ⚠️ | Native id_token exchange needs `POST /api/auth/google/` (extension); browser OAuth handoff implemented |
| Home page (hero + scan demo carousel + capabilities + how-it-works + features + stats + responsible-AI + FAQ) | ✅ | Static, same copy as the website |
| Dashboard (4 stats, 7-day bar, class pie, quick actions, activity) | ✅ | `GET /api/dashboard/` |
| Scan flow: camera/gallery, preview, name, upload progress, 4-stage overlay | ✅ | `POST /api/predictions/upload/` (real pipeline) |
| Result report (report theme, category chip, confidence, 7-class bars + doughnut, quality gauge + checks, stability card, limitations, PDF, delete) | ✅ | Embedded reports + `GET/DELETE /api/predictions/<ref>/`, `GET /api/predictions/<ref>/pdf/` |
| History (search/class/date filters, clear all, per-item delete) | ✅ | `GET /api/predictions/`, `POST /api/predictions/clear/` |
| AI Reliability Check + Reliability Dashboard (documented metrics + own stability series) | ✅ | Extension endpoint + own records |
| Multi-Image Comparison (2–6 images, agreement/modal/disagreement) | ✅ | Extension endpoint (`MultiImageService`) |
| Lesion Follow-up Tracker (index, create, timeline, add/delete photos, side-by-side) | ✅ | `/api/tracker/…` |
| Lesion PDF summary | ✅ | Extension endpoint (delegates to the web generator) |
| Skin Health Library (7 classes + articles, Bengali content) | ✅ | `/api/education/…` |
| Warning Signs Checker (ABCDE + ugly duckling) | ✅ | `POST /api/questionnaire/` |
| Nearby Doctors (GPS + manual geocode, radius, OSM map, results) | ✅ | `/api/doctors/search|geocode/` (server-side Geoapify key) |
| AI chat as a dedicated **Assistant tab** + drawer entry (FAQ chips, typing dots, history, clear — no floating FAB on Home) | ✅ | `/api/chat/…` (Gemini→Groq→OpenRouter cascade stays server-side) |
| Profile (avatar initials, chips, quick stats, details grid, edit) | ✅ | `PUT /api/auth/me/` |
| Settings, About, Privacy, How-It-Works, Photo Guide, PDF viewer | ✅ | static + extension |
| **Five-item fixed bottom nav** (Home · Analyze · History · Assistant · Profile) | ✅ | the app's single intentional design addition |
| **Material 3 hamburger drawer** (Home, How It Works, Features ▼ expandable, About, AI Skin Assistant, Dashboard, Profile, Sign Out; role-gated Doctor Panel) | ✅ | every main screen, current page highlighted |
| EN / বাংলা toggle (905 site translations bundled) | ✅ | client-side, same dictionaries as the website |
| **Guest Mode (completely temporary)** — prediction without an account, temporary result, on-device temporary PDF; history/tracker/records stay account-only | ✅ | `POST /api/ext/guest/predict/` (extension, saves nothing) — see `docs/GUEST_MODE.md` |

### Known gaps (honest list)

1. **Google sign-in (native)** — django-allauth is redirect/session based; a
   Google-created account has no usable password, so it cannot obtain a DRF
   token today. The app ships the button and opens the website's OAuth flow
   in the browser; a native flow works as soon as `POST /api/auth/google/`
   (id_token exchange) is added server-side.
2. **Doctor Panel** — staff-only web workspace; the app links to the website
   (there is no mobile API for it, and `is_staff` is not exposed by the API).
3. **Avatar upload** — `PatientProfile.avatar` has no upload endpoint in the
   backend; the app shows initials (like the web fallback).
4. **Member-since date** — not exposed by `/api/auth/me/`; the chip was
   omitted rather than faked.
5. **SSE streaming chat** — the website's `/chatbot/message/stream/` is
   session+CSRF based and not exposed via `/api/`; the app uses the regular
   JSON message endpoint (identical replies).
6. **Extension-dependent features fall back to the website's own pages** —
   guest prediction, the standalone reliability check and multi-image
   comparison normally use `POST /api/ext/guest/predict/`,
   `/api/ext/reliability/check/` and `/api/ext/multi/compare/`
   (backend_extensions). When the extension module is NOT deployed on the
   host (404), the app now drives the site's own `/predict/`, `/reliability/`
   and `/multi/` pages instead (session + CSRF, identical server-side
   pipeline — see `lib/services/web_flow_service.dart` and
   `FIXES_APPLIED.md` Update 7). Guest PDF reports are generated on-device,
   so they work regardless of the backend; the lesion PDF summary still
   requires the extension.
<<<<<<< HEAD
=======
7. **Questionnaire API currently 500s server-side** — `POST
   /api/questionnaire/` crashes for every payload shape (verified live);
   the app falls back to the website's own `/warning-signs/` form, which
   scores the identical questionnaire (FIXES_APPLIED.md Update 8).
8. **Profile fields are write-only via the mobile API** — `PUT
   /api/auth/me/` persists phone/sex/age/location (the website shows
   them), but `GET /api/auth/me/` does not return them. The app caches
   the last saved profile per user in secure storage and merges it into
   the user state so the profile page stays truthful (Update 8).
>>>>>>> 89412ed (update version 1.2)

---

## 2. Project structure

```
lib/
  main.dart
  core/
    config/app_config.dart        # base URLs via --dart-define
    constants/app_constants.dart  # 7 HAM classes, categories, colors, thresholds
    i18n/                         # app_i18n.dart + generated site translations
    network/                      # Dio client, ApiException, secure SessionStore
    theme/                        # DcColors/DcType/DcShadows — tokens from CSS
    utils/formatters.dart
  models/                         # user, prediction, app models (fromJson)
  services/                       # auth, prediction, tracker, chat, education,
                                  # doctors, dashboard, questionnaire, ext, pdf
  providers/providers.dart        # Riverpod wiring + AuthController
  navigation/app_router.dart      # GoRouter + 5-tab shell
  widgets/                        # design-system components (see §3)
  screens/
    splash/ onboarding/ auth/ home/ dashboard/ prediction/ history/
    reliability/ multi_image/ tracker/ education/ questionnaire/
    doctors/ profile/ settings/ core/ photo_guide/
backend_extensions/               # optional Django module (see its README)
docs/                             # design spec + API mapping
```

State management: **Riverpod** (Notifier for auth/locale, per-screen loading
states). Navigation: **GoRouter** (`StatefulShellRoute.indexedStack` for the
5 tabs). API: **Dio** with token header, timeouts, multipart upload progress.

## 3. Design system → website mapping

Every visual token comes from the website's CSS (`static/css/base/variables.css`,
`predictor-result.css`, component CSS):

| Token | Website source | Flutter |
|---|---|---|
| `--primary #0d9488`, `--primary-dark #0f766e`, `--primary-soft #ccfbf1` | variables.css | `DcColors.primary…` |
| `--secondary #2563eb`, `--secondary-soft #dbeafe` | variables.css | `DcColors.secondary…` |
| `--accent #16a34a`, `--warning #f59e0b`, `--danger #dc2626` | variables.css | `DcColors.accent/warning/danger` |
| `--text #0f172a`, `--text-muted #64748b`, `--text-light #94a3b8` | variables.css | `DcColors.text…` |
| radii 8/12/18/24, shadows sm/md/lg/xl | variables.css | `DcRadii`, `DcShadows` |
| Inter (body), Plus Jakarta Sans (headings), JetBrains Mono (codes), Noto Sans Bengali | Google Fonts CDN | bundled as assets |
| primary button gradient 135° teal→teal-dark + colored shadow | global.css | `DcButton.primary` |
| `.app-card` white/1px/r18/p16 mobile | global.css | `AppCard` |
| `.app-card-feature` gradient + icon tile | core.css | `FeatureCard` |
| `.app-badge` pill uppercase | global.css | `AppBadge` |
| `.medical-disclaimer` red→amber gradient | global.css | `MedicalDisclaimer` |
| `.result-banner` benign/malignant/pre | global.css | `ResultBanner` |
| `.conf-bar` teal→blue gradient | global.css | `ConfidenceBar` |
| `.stat-block` soft block + big value | core.css | `StatBlock` |
| scan demo (5 images, brackets, 6s scanline, DEMO chip) | core.css | `ScanDemoCard` |
| prediction overlay (blur + scanbox + 4 stages) | predictor.css | `PredictionOverlay` |
| report theme (ink #173447, teal #147e78, canvas #f3f7f6…) | predictor-result.css | result screen |
| chatbot FAB pulse + gradient header + bubbles | chatbot.css | `ChatbotFab` / `ChatPanel` |
| OTP 6 boxes, mono | accounts.css | `OtpBoxes` |
| timeline rail + teal dots | tracker.css | `DcTimeline` |

Copy, menu items, icons and disclaimers use the exact website strings
(`data-i18n` keys), with Bengali supplied by the generated translation map
(extracted from the site's own `static/js/i18n/*` dictionaries).

## 4. Build

```bash
flutter pub get
flutter analyze          # 0 errors / 0 warnings
flutter build apk --debug
flutter build apk --release          # needs signing config (below)
flutter build appbundle --release    # Play Store AAB
```

Backend base URL — configure via the committed `.env` file (defaults to the
production site; see `.env.example` for all keys):

```bash
flutter build apk --release --dart-define-from-file=.env
```

Or override per invocation with plain `--dart-define` (wins over `.env`):

```bash
flutter build apk --release \
  --dart-define=DC_BASE_URL=https://dermacheckerbd.hostless.app
```

### Signing for release

1. `keytool -genkey -v -keystore ~/derma.jks -keyalg RSA -keysize 2048 -validity 10000 -alias derma`
2. Create `android/key.properties`:

```properties
storePassword=****  keyPassword=****  keyAlias=derma  storeFile=/path/derma.jks
```

3. Add the standard signing block to `android/app/build.gradle.kts` before
   `buildTypes` (keep it out of version control):

```kotlin
import java.util.Properties
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}

android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

### Network note (mirrors)

If `repo.maven.apache.org` rate-limits your build (`HTTP 429`), prepend
reachable Maven mirrors to the `repositories {}` blocks in
`android/settings.gradle.kts` (e.g. `https://maven.aliyun.com/repository/google`,
`.../gradle-plugin`, `.../public`) — keep the official repos after them as
fallback. All dependencies resolve normally once cached.

### Android permissions

INTERNET, CAMERA, READ_MEDIA_IMAGES (+legacy READ_EXTERNAL_STORAGE ≤32),
ACCESS_COARSE_LOCATION, ACCESS_FINE_LOCATION — declared in
`android/app/src/main/AndroidManifest.xml`.

## 5. Testing checklist (manual, on-device)

- [ ] Login with username **and** with e-mail; wrong-password error shape
- [ ] Signup → validators (short password, numeric-only) come from Django
- [ ] Forgot password: e-mail → 6-digit code (5-min TTL) → new password → login
- [ ] Logout revokes the token (`/api/auth/logout/`) and clears Keystore
- [ ] Camera + gallery pick; >10 MB rejected; non-JPG/PNG/WEBP rejected
- [ ] Non-skin image → backend `non_skin_image` message
- [ ] Real prediction: class, confidence, probabilities, quality, stability
- [ ] PDF download + in-app viewer (EN and বাংলা)
- [ ] History filters; clear all; per-item delete
- [ ] Tracker: create, add photos, timeline, side-by-side, delete
- [ ] Chatbot: FAQ chips (guest), AI reply (signed in), history, clear
- [ ] Doctors: GPS permission path + manual search + map pins
- [ ] EN ⇄ বাংলা toggle everywhere; back navigation; airplane-mode errors
- [ ] Session expiry → automatic logout on 401

## 6. Backend extension

`backend_extensions/` (optional, additive) exposes JSON for the three
HTML-only website features + the working lesion PDF. See
`backend_extensions/README.md`. Without it, those screens degrade honestly
with clear messages — and the scan flow (which embeds quality + reliability
reports) always works against the live backend.
