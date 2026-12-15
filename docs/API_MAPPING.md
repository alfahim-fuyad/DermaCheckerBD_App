# DermaCheckerBD — Backend API Mapping (Flutter ↔ existing backends)

Verified against the provided Django source (`apps/api/urls.py`,
`apps/api/views.py`, `apps/common/services/*`, `dermacheckerbd/settings.py`)
and against the live site (`https://dermacheckerbd.hostless.app/healthz/`,
`/api/classes/` returned real JSON during the audit).

## 1. Global mechanics

- **Base URL**: `--dart-define=DC_BASE_URL` (default `https://dermacheckerbd.hostless.app`).
- **Auth**: DRF token — header `Authorization: Token <key>`; stored in
  `flutter_secure_storage` (Keystore-backed). Session auth is NOT used by
  the app (except the forgot-password HTML driver, which keeps its own
  in-memory cookie jar).
- **Errors**: app envelope `{"error": code, "message": text}`; DRF field
  errors `{"field": ["msg"]}` / `{"detail": "..."}`; 401 → automatic logout
  via the client's `onUnauthorized` hook.
- **Uploads**: multipart field `image` (or `images`), jpeg/png/webp ≤10 MB.
- **Language**: `Accept-Language: bn` / `en` header where supported.
- **Media URLs**: `/media/...` relativized against the base URL; Cloudinary
  https URLs used as-is.

## 2. Endpoint ↔ service ↔ screen map

| Endpoint (existing) | Dart service call | Screen |
|---|---|---|
| `POST /api/auth/token/` | `AuthService.login` (accepts username **or email**) | Login |
| `POST /api/auth/signup/` | `AuthService.signup` | Signup |
| `GET /api/auth/me/` | `AuthService.me` | Splash bootstrap, Profile |
| `PUT /api/auth/me/` | `AuthService.updateProfile` | Profile edit |
| `POST /api/auth/logout/` | `AuthService.logout` | Profile / menu |
| `GET /api/dashboard/` | `DashboardService.load` | Dashboard |
| `GET /api/predictions/` (+q/class/since/until) | `PredictionService.history` | History |
| `GET /api/predictions/<ref>/` | `PredictionService.detail` | Result |
| `POST /api/predictions/upload/` (multipart) | `PredictionService.upload` | Scan |
| `GET /api/predictions/<ref>/pdf/` | `PdfService.download` | Result / viewer |
| `DELETE /api/predictions/<ref>/delete/` | `PredictionService.delete` | Result / History |
| `POST /api/predictions/clear/` | `PredictionService.clearAll` | History |
| `GET /api/classes/` | `PredictionService.classes` | (available; constants mirror it) |
| `GET/POST /api/tracker/` | `TrackerService.list/create` | Tracker index/create |
| `GET/DELETE /api/tracker/<id>/` | `TrackerService.detail/delete` | Tracker detail |
| `POST /api/tracker/<id>/photos/` | `TrackerService.addPhoto` | Tracker detail |
| `DELETE /api/tracker/<id>/photos/<pid>/delete/` | `TrackerService.deletePhoto` | Tracker detail |
| `GET /api/chat/faqs/` | `ChatService.faqs` | Chat panel |
| `POST /api/chat/message/` | `ChatService.send` | Chat panel |
| `GET /api/chat/history/` | `ChatService.history` | Chat panel |
| `POST /api/chat/clear/` | `ChatService.clear` | Chat panel |
| `POST /api/doctors/search/` | `DoctorsService.search` | Doctors |
| `POST /api/doctors/geocode/` | `DoctorsService.geocode` | Doctors |
| `GET /api/education/` | `EducationService.index` | Library |
| `GET /api/education/classes/<code>/` | `EducationService.classDetail` | Library class |
| `GET /api/education/articles/<slug>/` | `EducationService.article` | Library article |
| `POST /api/questionnaire/` | `QuestionnaireService.evaluate` | Warning signs |
| `GET /healthz/` | (unused by UI) | diagnostics |

## 3. Extension endpoints (optional module, `backend_extensions/`)

| Endpoint | Reuses | Screen |
|---|---|---|
| `POST /api/ext/guest/predict/` | `validate_skin_image` + `WrongInputService` + `ImageQualityService` + `ReliabilityService` (model run) — **saves nothing** | Scan (Guest Mode) → temporary Result |
| `POST /api/ext/quality/check/` | `ImageQualityService` + `ImageEnhancementService` | Photo Guide |
| `POST /api/ext/reliability/check/` | `validate_skin_image` + `WrongInputService` + `ReliabilityService` | Reliability Check |
| `POST /api/ext/multi/compare/` | `validate_skin_image` + `WrongInputService` + `MultiImageService` | Multi-Image |
| `GET /api/ext/tracker/<id>/pdf/` | `apps.tracker.views.summary_pdf_view` | Tracker PDF |

Graceful degradation: on 404/501 the app raises `ExtensionUnavailable` and the
screens show the exact reason + a path forward (never fake data). Guest Mode
details: docs/GUEST_MODE.md.

## 4. Response shapes (key fields)

**PredictionRecord**: `reference_id, image_name, patient_name, predicted_class,
predicted_name, category, confidence (0..1), confidence_percent,
probabilities{7 classes}, backend, quality_report{overall_score, suitable,
checks[6]{name,label,passed,value,message,suggestion}, suggestions,
image_size}, reliability_report{original{…}, variants[{transform,description,
prediction{…}}], agreement_pct, stable, stability_threshold, flipped_classes,
confidence_spread}, wrong_input_report{…}, review_status, review_date,
image_url, pdf_url, created_at` — parsed into `PredictionRecord` in
`lib/models/prediction_models.dart`.

**Dashboard**: `stats{total_predictions, tracked_lesions, reports_available},
daily_counts[7], class_distribution[7], recent_predictions[5]`.

**LesionRecord**: `lesion_id, label, body_location, notes, photo_count,
photos[{id, image_url, captured_at, note, created_at}], pdf_url, created_at,
updated_at`.

**ChatReply**: `reply (allowlisted HTML), offline, scope, authed, faq_id,
provider, faqs[]`.

**DoctorSearchResult**: `success, centre{latitude, longitude, radius_km},
count, facilities[{name, address, latitude, longitude, distance_m,
distance_km, phone, website, categories, is_hospital, is_clinic,
is_dermatologist, source, attribution, osm_url, directions_url, place_id}],
attribution, cached`.

**Questionnaire**: request = subset of the 10 ids (`asymmetry, border,
colour, diameter, evolving, ugly_duckling, bleeding, pain_itch,
non_healing, new_after_40`) each `yes|no|unsure`; response = `questions[10]
{id,label,text,hint,weight,red_flag}, answers, result{concern_level,
total_score, max_score, red_flags_triggered, recommendations,
answered_yes, answered_no}`.

## 5. HTML-flow driver (no backend change)

Forgot-password drives the website's session+CSRF forms with a dedicated
Dio + `CookieManager` client: `GET` page → extract `csrfmiddlewaretoken` →
`POST` form (`X-CSRFToken` + Referer) → follow redirect:

1. `GET/POST /accounts/forgot-password/` (field `email`)
2. `GET/POST /accounts/verify-otp/` (field `code`, plus `/accounts/resend-otp/`)
3. `GET/POST /accounts/reset-password/` (`new_password1`, `new_password2`)

Success detection = redirect target stage; failures map to the same
user-facing messages as the website. Same-origin only, HTTPS, tokens never
persisted to disk.

## 6. What the app deliberately does NOT do

- No invented `/api/` routes against the live backend.
- No scraping of `/predict/`, `/reliability/`, `/multi/`, `/quality/` HTML —
  their data reaches the app through the embedded reports or the extension.
- No ML model on-device; inference stays in the existing pipeline
  (Django → ResNet50 backend / FastAPI per site config).
- No provider API keys in the app (chatbot/AI cascade is server-side).
