"""Mobile extension views — thin JSON wrappers around EXISTING services.

Every handler mirrors the conventions of apps/api/views.py: multipart field
``image`` (``images`` for multi-image), 10 MB / jpeg-png-webp limits, and the
``{"error": <code>, "message": <text>}`` error envelope. No new models, no
new dependencies, no changes to existing behaviour.
"""
from __future__ import annotations

import base64
import io
import json
import logging
import time
import urllib.parse
import urllib.request
import uuid

import PIL.Image
from django.conf import settings
from django.contrib.auth import get_user_model
from django.http import HttpResponse
from django.utils import timezone
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

from apps.common.services.ai_api import NonSkinImageError, validate_skin_image
from apps.common.services.enhancement import ImageEnhancementService
from apps.common.services.image_quality import ImageQualityService
from apps.common.services.multi_image import MultiImageService
from apps.common.services.prediction import PredictionError
from apps.common.services.reliability import ReliabilityService
from apps.common.services.wrong_input import WrongInputService

logger = logging.getLogger(__name__)

ALLOWED_TYPES = {"image/jpeg", "image/png", "image/webp"}
MAX_BYTES = 10 * 1024 * 1024
MAX_IMAGES = 6


def _error(code: str, message: str, status: int = 400) -> Response:
    return Response({"error": code, "message": message}, status=status)


def _read_upload(f) -> tuple[bytes | None, Response | None]:
    """Validate one uploaded file; return (bytes, None) or (None, error)."""
    if f.content_type not in ALLOWED_TYPES:
        return None, _error(
            "unsupported_type",
            f"Unsupported file type: {f.content_type!r}. Use JPG, PNG or WEBP.",
        )
    if f.size > MAX_BYTES:
        return None, _error("file_too_large", "Max 10 MB per image.")
    return f.read(), None


def _load_pil(raw: bytes):
    """Skin-gate + wrong-input validation → (PIL image, error response)."""
    try:
        validate_skin_image(raw, filename="upload.jpg", content_type="image/jpeg")
    except NonSkinImageError:
        return None, _error("non_skin_image", "This image was classified as non-skin.")
    except PredictionError:
        logger.exception("Skin validation failed.")
        return None, _error(
            "validation_unavailable",
            "Skin validation could not be completed. Please try again later.",
            status=503,
        )
    wrong, pil = WrongInputService.validate_bytes(raw)
    if not wrong.is_valid_image or pil is None:
        return None, _error("invalid_image", wrong.warning or "Invalid image.")
    return pil, None


def _preview(pil_img: PIL.Image.Image) -> str:
    """Small base64 JPEG preview (same trick as the web pages)."""
    buf = io.BytesIO()
    rgb = pil_img.convert("RGB")
    side = min(rgb.size)
    left = (rgb.width - side) // 2
    top = (rgb.height - side) // 2
    rgb = rgb.crop((left, top, left + side, top + side)).resize((320, 320))
    rgb.save(buf, format="JPEG", quality=80)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


@api_view(["POST"])
@permission_classes([AllowAny])
def quality_check_view(request):
    """POST /api/ext/quality/check/ — multipart `image`.

    Returns {"quality_report": <ImageQualityReport.as_dict()>,
             "enhancement": <optional auto-enhancement info>,
             "preview": <base64 data url>}.

    Saves nothing — identical to the website's Smart Photo Guide page.
    """
    f = request.FILES.get("image")
    if f is None:
        return _error("missing_image", "No image was uploaded.")
    raw, err = _read_upload(f)
    if err:
        return err
    pil, err = _load_pil(raw)
    if err:
        return err

    try:
        report = ImageQualityService.assess_pil(pil)
    except Exception:
        logger.exception("Quality assessment failed.")
        return _error("quality_failed", "Quality assessment failed.", status=502)

    enhancement = None
    try:
        enhancement = ImageEnhancementService.enhance_if_needed(pil)
        if enhancement is not None:
            enhancement = enhancement.as_dict() if hasattr(enhancement, "as_dict") else None
    except Exception:
        logger.exception("Enhancement suggestion failed (non-fatal).")

    return Response({
        "quality_report": report.as_dict(),
        "enhancement": enhancement,
        "preview": _preview(pil),
    })


@api_view(["POST"])
@permission_classes([AllowAny])
def guest_predict_view(request):
    """POST /api/ext/guest/predict/ — multipart `image` (+ optional
    `image_name`). Guest Mode endpoint.

    Runs the SAME real pipeline as the logged-in upload — skin gate →
    wrong-input validation → image quality → ResNet50 prediction →
    reliability check — by reusing the existing services (the reliability
    service runs the model on the original image and all transforms, which
    gives the guest the exact quality/stability evidence the result screen
    renders). Unlike /api/predictions/upload/ NOTHING is saved: no
    PredictionRecord, no image file, no tracker row. The response is a
    PredictionRecord-shaped dict with `temporary: true` and a `GUEST-`
    reference id; the app keeps it in memory only (Guest Mode = completely
    temporary: result shown once, never in history).
    """
    f = request.FILES.get("image")
    if f is None:
        return _error("missing_image", "No image was uploaded.")
    raw, err = _read_upload(f)
    if err:
        return err
    pil, err = _load_pil(raw)
    if err:
        return err

    image_name = (request.data.get("image_name") or "").strip()[:120]
    if not image_name:
        image_name = (f.name or "guest-upload").rsplit(".", 1)[0][:120]

    try:
        quality = ImageQualityService.assess_pil(pil)
    except Exception:
        logger.exception("Guest Mode quality assessment failed.")
        return _error("quality_failed", "Quality assessment failed.", status=502)

    try:
        reliability = ReliabilityService.assess_pil(pil)
    except PredictionError as exc:
        return _error("model_unavailable", str(exc) or "Model unavailable.", status=503)
    except Exception:
        logger.exception("Guest Mode prediction failed.")
        return _error("prediction_failed", "Prediction failed.", status=502)

    wrong, _ = WrongInputService.validate_bytes(raw)

    rel = reliability.as_dict()
    original = rel.get("original") or {}
    try:
        confidence = float(original.get("confidence") or 0)
    except (TypeError, ValueError):
        confidence = 0.0

    record = {
        "reference_id": "GUEST-" + uuid.uuid4().hex[:8].upper(),
        "image_name": image_name,
        "patient_name": "",
        "predicted_class": str(original.get("predicted_class") or ""),
        "predicted_name": str(original.get("predicted_name") or ""),
        "category": str(original.get("category") or ""),
        "confidence": confidence,
        "confidence_percent": round(confidence * 100, 1),
        "probabilities": original.get("probabilities") or {},
        "backend": str(original.get("backend") or ""),
        "quality_report": quality.as_dict(),
        "reliability_report": rel,
        "wrong_input_report": wrong.as_dict(),
        "review_status": "pending",
        "review_date": None,
        "image_url": "",
        "pdf_url": "",
        "created_at": timezone.now().isoformat(),
        # Guest Mode markers — nothing about this analysis is persisted.
        "temporary": True,
        "guest_mode": True,
    }
    return Response(record)


@api_view(["POST"])
@permission_classes([AllowAny])
def reliability_check_view(request):
    """POST /api/ext/reliability/check/ — multipart `image`.

    Returns the same shape as ReliabilityReport.as_dict() plus a preview:
    {"original", "variants", "agreement_pct", "stable",
     "stability_threshold", "flipped_classes", "confidence_spread",
     "preview", "wrong_input"}.
    """
    f = request.FILES.get("image")
    if f is None:
        return _error("missing_image", "No image was uploaded.")
    raw, err = _read_upload(f)
    if err:
        return err
    pil, err = _load_pil(raw)
    if err:
        return err

    try:
        report = ReliabilityService.assess_pil(pil)
    except PredictionError as exc:
        return _error("model_unavailable", str(exc) or "Model unavailable.", status=503)
    except Exception:
        logger.exception("Reliability check failed.")
        return _error("prediction_failed", "Reliability check failed.", status=502)

    wrong, _ = WrongInputService.validate_bytes(raw)
    data = report.as_dict()
    data["preview"] = _preview(pil)
    data["wrong_input"] = wrong.as_dict()
    return Response(data)


@api_view(["POST"])
@permission_classes([AllowAny])
def multi_compare_view(request):
    """POST /api/ext/multi/compare/ — multipart `images` (2–6 files).

    Returns MultiImageReport.as_dict() plus per-image previews — identical
    logic to the website's /multi/ page (no averaging, modal class +
    agreement + significant-disagreement flag).
    """
    files = request.FILES.getlist("images")
    if not files:
        return _error("missing_images", "No files were uploaded.")
    if len(files) < 2:
        return _error("too_few_images", "Please upload at least 2 images to compare.")
    if len(files) > MAX_IMAGES:
        return _error("too_many_images", f"Max {MAX_IMAGES} images at once.")

    images_with_ids: list[tuple] = []
    previews: list[dict] = []
    for i, f in enumerate(files):
        raw, err = _read_upload(f)
        if err:
            return err
        try:
            validate_skin_image(raw, filename=f.name, content_type=f.content_type)
        except NonSkinImageError:
            return _error("non_skin_image", f"{f.name}: this image was classified as non-skin.")
        except PredictionError:
            logger.exception("Skin validation failed for multi-image upload.")
            return _error(
                "validation_unavailable",
                "Skin validation could not be completed. Please try again later.",
                status=503,
            )
        wrong, pil = WrongInputService.validate_bytes(raw)
        if not wrong.is_valid_image or pil is None:
            return _error("invalid_image", f"{f.name}: {wrong.warning}")
        if wrong.in_distribution is False:
            return _error("invalid_image", f"{f.name}: {wrong.warning}")
        rgb = pil.convert("RGB")
        images_with_ids.append((f.name, rgb))
        previews.append({"index": i, "image_id": f.name, "preview": _preview(rgb)})

    try:
        report = MultiImageService.compare_pil(images_with_ids)
    except PredictionError as exc:
        return _error("model_unavailable", str(exc) or "Model unavailable.", status=503)
    except Exception:
        logger.exception("Multi-image comparison failed.")
        return _error("prediction_failed", "Comparison failed.", status=502)

    data = report.as_dict()
    data["previews"] = previews
    return Response(data)


@api_view(["GET"])
@permission_classes([IsAuthenticated])
def tracker_pdf_view(request, lesion_id: str):
    """GET /api/ext/tracker/<lesion_id>/pdf/ — token-authenticated lesion
    summary PDF.

    Delegates to the EXISTING web view (apps.tracker.views.summary_pdf_view)
    so the app receives the exact same report the website produces. The
    request.user is resolved by DRF token authentication before delegation.
    """
    from apps.tracker.views import summary_pdf_view

    response: HttpResponse = summary_pdf_view(request, lesion_id)
    return response


# --------------------------------------------------------------------------
# Native Google sign-in (mobile)
# --------------------------------------------------------------------------

# The web OAuth client the WEBSITE already uses for Google sign-in
# (/oauth/google/login/ → accounts.google.com with this client_id). The
# mobile SDK mints ID tokens with aud == this client, so both flows share
# one Google Cloud project. Overridable via settings.
GOOGLE_WEB_CLIENT_ID = getattr(
    settings,
    "MOBILE_GOOGLE_WEB_CLIENT_ID",
    "935707637226-jpnnp2afomsfa2urg6r7150dh9gk3nha.apps.googleusercontent.com",
)

VALID_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}


def _google_tokeninfo(id_token: str) -> dict | None:
    """Ask Google to validate an ID token (signature + expiry are checked
    server-side by Google) and return its claims. Uses the public tokeninfo
    endpoint so the module needs no new dependencies."""
    url = "https://oauth2.googleapis.com/tokeninfo?" + urllib.parse.urlencode(
        {"id_token": id_token}
    )
    try:
        with urllib.request.urlopen(url, timeout=10) as resp:
            if resp.status != 200:
                return None
            return json.loads(resp.read().decode("utf-8"))
    except Exception:
        logger.warning("Google tokeninfo verification failed.")
        return None


def _unique_username(email: str) -> str:
    """username from the e-mail local part, uniquified like Django does."""
    User = get_user_model()
    base = email.split("@")[0][:140] or "google-user"
    username, suffix = base, 1
    while User.objects.filter(username__iexact=username).exists():
        username = f"{base}{suffix}"
        suffix += 1
    return username


@api_view(["POST"])
@permission_classes([AllowAny])
def google_auth_view(request):
    """POST /api/ext/auth/google/ — JSON {"id_token": <Google ID token>}.

    Native in-app Google sign-in for the Flutter app (the website keeps its
    own /oauth/google/login/ redirect flow — untouched). The ID token is
    verified with Google (tokeninfo), scoped to OUR web client (aud check),
    and the user is found-or-created by e-mail — the SAME identity the
    website's Google OAuth logs in, so existing accounts (including
    e-mail/password ones) are reused, never duplicated.

    Returns {"token": <DRF token>, "user": {...}} — the same shape
    /api/auth/token/ answers with, so the app's session handling is reused
    unchanged.
    """
    id_token = (request.data.get("id_token") or "").strip() if hasattr(
        request, "data"
    ) else ""
    if not id_token:
        return _error("missing_id_token", "No Google ID token was provided.")

    claims = _google_tokeninfo(id_token)
    if not claims:
        return _error("invalid_id_token", "The Google ID token could not be verified.")

    if claims.get("aud") != GOOGLE_WEB_CLIENT_ID:
        return _error(
            "invalid_audience",
            "The ID token was not issued for this app's OAuth client.",
            status=401,
        )
    if str(claims.get("iss", "")) not in VALID_ISSUERS:
        return _error("invalid_issuer", "Untrusted token issuer.", status=401)
    try:
        if float(claims.get("exp", 0)) <= time.time():
            return _error("expired_token", "The Google ID token has expired.", status=401)
    except (TypeError, ValueError):
        return _error("invalid_id_token", "Malformed token claims.", status=401)
    email = str(claims.get("email", "")).strip().lower()
    if not email or str(claims.get("email_verified", "")).lower() != "true":
        return _error(
            "email_not_verified",
            "The Google account e-mail is not verified.",
            status=401,
        )

    try:
        from rest_framework.authtoken.models import Token
    except ImportError:
        return _error(
            "token_backend_missing",
            "rest_framework.authtoken is not installed on this deployment.",
            status=501,
        )

    User = get_user_model()
    user = User.objects.filter(email__iexact=email).first()
    created = False
    if user is None:
        try:
            user = User.objects.create_user(
                username=_unique_username(email),
                email=email,
                first_name=str(claims.get("given_name", "") or "")[:150],
                last_name=str(claims.get("family_name", "") or "")[:150],
            )
        except TypeError:
            # Custom user model without those fields — keep it minimal.
            user = User.objects.create_user(username=_unique_username(email))
            user.email = email
        user.set_unusable_password()  # Google-only account (like allauth social logins)
        user.save()
        created = True

    drf_token, _ = Token.objects.get_or_create(user=user)
    if created:
        logger.info("Mobile Google sign-in created user %s.", user.pk)
    return Response({
        "token": drf_token.key,
        "user": {
            "id": user.pk,
            "username": user.get_username(),
            "email": user.email,
            "first_name": getattr(user, "first_name", "") or "",
            "last_name": getattr(user, "last_name", "") or "",
            "is_staff": bool(getattr(user, "is_staff", False)),
            "profile": None,
        },
    })
