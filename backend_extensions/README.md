# Backend Extensions for the DermaCheckerBD Mobile App (OPTIONAL)

The website's mobile REST API (`apps/api`) covers almost everything the
Flutter app needs. Three website features are **HTML-only** in the current
backend, and the mobile lesion-PDF endpoint is a stub. This folder contains a
small, **additive** Django module (`mobile_ext`) that exposes those features as
JSON endpoints by **reusing the existing services** — it does not modify,
replace or duplicate any existing backend behaviour, models or templates.

## What it adds

| Endpoint | Reuses | Purpose |
|---|---|---|
| `POST /api/ext/auth/google/` | Django user model + DRF `authtoken` | Native in-app Google sign-in: verifies a Google ID token (aud = the website's web client), finds-or-creates the same account by e-mail, returns `{"token": ..., "user": {...}}` |
| `POST /api/ext/quality/check/` | `ImageQualityService.assess_pil`, `ImageEnhancementService` | Smart Photo Guide quality check without saving a prediction |
| `POST /api/ext/reliability/check/` | `validate_skin_image`, `WrongInputService`, `ReliabilityService.assess_pil` | Standalone AI Reliability Check |
| `POST /api/ext/multi/compare/` | `validate_skin_image`, `WrongInputService`, `MultiImageService.compare_pil` | Multi-image disagreement comparison |
| `GET  /api/ext/tracker/<lesion_id>/pdf/` | `apps.tracker.views.summary_pdf_view` | Lesion summary PDF for the app (the `/api/tracker/.../pdf/` stub stays untouched) |

All endpoints mirror the request/response conventions of the existing
mobile API (`{"error": ..., "message": ...}` errors, multipart field `image`,
`images` for multi, DRF token auth for private data).

## Install (2 steps)

1. Copy the `mobile_ext/` folder into your Django project root
   (next to `apps/` and `manage.py`):

   ```
   DermaCheckerBD/
     apps/
     mobile_ext/        ← copied from backend_extensions/mobile_ext/
     dermacheckerbd/
     manage.py
   ```

2. Add one include to `dermacheckerbd/urls.py`:

   ```python
   path("api/ext/", include("mobile_ext.urls")),
   ```

No settings.py change, no migration, no new dependency. Deploy as usual.

## If you do NOT deploy it

The Flutter app still works with the live backend as-is:

- The **Scan** flow always runs the full real pipeline (the quality and
  reliability reports are embedded in every `/api/predictions/upload/`
  response and shown on the result screen).
- The **Photo Guide**, **Reliability Check** and **Multi-Image Comparison**
  screens show a clear message that the backend extension is required, and
  offer the full scan flow instead. No fake data is ever displayed.
- The tracker PDF button shows the same message.

## Notes

- The standalone reliability/quality/multi endpoints are public (AllowAny) to
  match the website's anonymous access to the same HTML pages; they enforce
  the same 10 MB / jpeg-png-webp limits. Keep them behind the same
  infrastructure protections you already use for `/api/`.
- Provider API keys (Gemini/Groq/OpenRouter/Geoapify) remain server-side
  only — nothing new is exposed to the app.
