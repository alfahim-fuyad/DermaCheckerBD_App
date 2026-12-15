"""URL routes for the mobile extension endpoints."""
from django.urls import path

from . import views

app_name = "mobile_ext"

urlpatterns = [
    # Smart Photo Guide — quality check without saving a prediction.
    path("quality/check/", views.quality_check_view, name="quality_check"),
    # Native Google sign-in — ID token → DRF token (in-app, no browser).
    path("auth/google/", views.google_auth_view, name="google_auth"),
    # Guest Mode — full real pipeline, saves NOTHING (temporary result).
    path("guest/predict/", views.guest_predict_view, name="guest_predict"),
    # AI Reliability Check — standalone.
    path("reliability/check/", views.reliability_check_view, name="reliability_check"),
    # Multi-Image Comparison.
    path("multi/compare/", views.multi_compare_view, name="multi_compare"),
    # Lesion summary PDF (reuses the working web generator).
    path("tracker/<str:lesion_id>/pdf/", views.tracker_pdf_view, name="tracker_pdf"),
]
