# DermaCheckerBD — Guest Mode Specification & Implementation

**Guest Mode is a completely temporary mode** ("গেস্ট মোড হবে সম্পূর্ণ Temporary Mode").
A signed-out visitor can use every exploratory feature of the app, but nothing
they do is ever persisted — not on the server, not on the device. The moment
the app closes (or the visitor signs in/out), all guest data is gone.

## 1. Feature matrix (the contract)

| Feature | Guest | Logged-in |
|---|---|---|
| Skin Prediction | Allowed | Allowed |
| Prediction Result | Temporary | Saved |
| Prediction History | No Save | Saved |
| Prediction Tracker | No | Yes |
| PDF Report | Temporary download (if supported) | Saved report |
| Personal Medical Records | No | Yes |
| Find Nearby Doctors | Allowed | Allowed |
| Warning Sign Checker | Allowed | Allowed |
| Smart Photo Guide | Allowed | Allowed |
| Skin Health Library | Allowed | Allowed |

## 2. How each row is implemented

### Skin Prediction — Allowed (guest)
- The router (`lib/navigation/app_router.dart`) no longer requires an account
  for `/scan`, `/result/:referenceId` and `/pdf-viewer`.
- `ScanScreen` (`lib/screens/prediction/scan_screen.dart`) branches on the
  auth state:
  - **Signed in** → `POST /api/predictions/upload/` (existing flow; record is
    saved by the backend).
  - **Guest** → `POST /api/ext/guest/predict/` (backend extension,
    `AllowAny`) — the *same real pipeline* (skin gate → wrong-input → image
    quality → model prediction → reliability) but the backend **saves
    nothing**.
- A blue banner on the scan screen tells guests in advance that the result is
  temporary (EN + বাংলা via the i18n layer).

### Prediction Result — Temporary (guest)
- The guest record (`temporary: true`, `GUEST-XXXXXXXX` reference id) lives
  **only** in the in-memory Riverpod `guestSessionProvider`
  (`lib/providers/providers.dart`). No SessionStore, no database, no file.
- `PredictionResultScreen` reads the record from that store; if the app was
  restarted the result is honestly reported as expired, with "New scan" /
  "Sign In" actions.
- The result screen labels a guest analysis
  "TEMPORARY ANALYSIS · GUEST MODE · NOT SAVED", shows a save CTA
  ("Sign in to save") and hides the Delete action (there is nothing stored to
  delete).
- The analyzed photo is never uploaded to storage — the screen renders the
  local picked file (`PredictionRecord.localImagePath`).
- Signing in / out clears the guest session (`AuthController.login`, `.signup`,
  `.logout`), so temporary data never bridges into an account.

### Prediction History — No Save (guest)
- `/history` stays account-only (router redirects guests to Sign In, and the
  screen shows the existing "Sign in to see your prediction history" state).
- Guest analyses are never written to any history store, server-side or
  client-side.

### Prediction Tracker — No (guest)
- `/tracker`, `/tracker/new` and `/tracker/:id` stay account-only.
- The tracker screen keeps its existing private-to-account notice with a
  Sign In CTA.

### PDF Report — Temporary download (guest)
- Logged-in: unchanged — `GET /api/predictions/<ref>/pdf/` (saved report).
- Guest: the report is generated **on the device** by
  `lib/services/guest_pdf_service.dart` (pure-Dart `pdf` package) from the
  in-memory record and written to the OS **temporary directory**
  (`getApplicationTemporaryDirectory`). Nothing is uploaded or synced, and the
  file carries a "GUEST · NOT SAVED" header plus a "Generated locally in Guest
  Mode" footer. WEBP photos are skipped in the PDF (the Dart PDF writer embeds
  JPEG/PNG only); the report is still produced.
- PDF copy is fixed English (the Dart `pdf` package does not shape Bangla
  complex script); the surrounding UI remains fully bilingual.

### Personal Medical Records — No (guest)
- `/profile` (and the dashboard) stay account-only; the profile screen shows
  the existing "You are browsing as a guest" empty state.

### Find Nearby Doctors / Warning Sign Checker / Smart Photo Guide / Skin
### Health Library — Allowed (guest)
- Already public routes (`/doctors`, `/warning-signs`, `/photo-guide`,
  `/library/**`, `/multi-image`, `/reliability`) — unchanged, with anonymous
  access to the same JSON endpoints the website exposes.

## 3. App-side changes (files)

| File | Change |
|---|---|
| `lib/providers/providers.dart` | `GuestSession` + `GuestSessionController` (in-memory); `AuthState.isGuest`; guest store cleared on login / signup / logout |
| `lib/models/prediction_models.dart` | `temporary`, `localImagePath`, `copyWith` |
| `lib/services/ext_service.dart` | `guestPredict()` → `POST /api/ext/guest/predict/` with honest `ExtensionUnavailable` degradation |
| `lib/services/guest_pdf_service.dart` | NEW — on-device temporary PDF report |
| `lib/navigation/app_router.dart` | `/scan`, `/result/`, `/pdf-viewer` are public |
| `lib/screens/prediction/scan_screen.dart` | Guest pipeline branch, guest banner, extension-unavailable dialog with Sign In path |
| `lib/screens/prediction/prediction_result_screen.dart` | Temporary-result rendering, guest PDF, local image, no Delete, sign-in CTA, expired state |
| `lib/widgets/app_drawer.dart` | "Guest Mode is on" note for signed-out visitors |
| `lib/core/i18n/translations.g.dart` | `guest.*` strings (EN + বাংলা) |
| `pubspec.yaml` | `pdf: ^3.11.2` |

## 4. Backend extension endpoint

`backend_extensions/mobile_ext/` gains **one endpoint** (additive, no models,
no migrations):

| Endpoint | Reuses | Behaviour |
|---|---|---|
| `POST /api/ext/guest/predict/` (multipart `image`, optional `image_name`) | `validate_skin_image`, `WrongInputService`, `ImageQualityService.assess_pil`, `ReliabilityService.assess_pil` (which runs the model) | Returns a PredictionRecord-shaped dict with `temporary: true`, `guest_mode: true`, `GUEST-` reference id. **Saves nothing.** |

If the extension is **not deployed**, the scan screen shows the same honest
"backend extension required" degradation pattern used by the other `/api/ext/`
features, plus the Sign In path — guests are never shown fake data.

## 5. Privacy & abuse notes

- Guest uploads are processed in-memory by the same services the logged-in
  pipeline uses; the extension writes nothing to storage or DB.
- The endpoint is `AllowAny` like the other public extension endpoints — keep
  it behind the same rate limiting / infrastructure protections as `/api/`
  (the model runs 6 inferences per request: original + 5 transforms).
- Guest results cap at the 5 most recent analyses per app session (purely
  in-memory convenience so a guest can revisit the last temp results); they
  are not a history feature and vanish with the process.
