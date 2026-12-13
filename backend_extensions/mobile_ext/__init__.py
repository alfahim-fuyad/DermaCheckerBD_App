"""DermaCheckerBD — additive mobile JSON endpoints (mobile_ext).

This module REUSES the existing services (image quality, reliability,
multi-image comparison, tracker PDF view) to expose the three website
features that are HTML-only in the current mobile API, plus a working
lesion-summary PDF. Nothing existing is modified.

Install:
    1. Copy this folder next to manage.py (project root).
    2. In dermacheckerbd/urls.py add:
           path("api/ext/", include("mobile_ext.urls")),
"""
