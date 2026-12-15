# Hamburger menu fix — single ☰, right side only

## Requirement

No page may show a duplicate hamburger menu in the mobile header. Exactly
ONE ☰ remains per page, always on the RIGHT side of the app bar. The left
side carries only a back arrow (on pushed pages) or nothing (on the main
shell tabs).

## What was fixed

The duplicate appeared when Flutter's `AppBar` automatically implied a
drawer hamburger on the LEFT (it does this whenever the Scaffold has a
drawer and the page has no back stack) while the app bar already drew its
own menu button on the RIGHT. Two hardening changes in
`lib/widgets/app_chrome.dart` make the single-right-side-☰ invariant
structural, so no page configuration can regress it:

1. **`DcAppBar` guard** — while the right-side menu is shown
   (`showMenu: true`, the default) and the host Scaffold has a drawer,
   automatic leading is disabled
   (`automaticallyImplyLeading: implyLeading && leading == null && !hostHasDrawer`).
   AppBar can therefore never add a second ☰ on the left. Explicit
   `leading` widgets (e.g. `DcBackLeading`) are unaffected.

2. **Shared `openAppMenu()`** — the menu-opening logic (host drawer first,
   legacy bottom-sheet `DcMenuPanel` fallback when no drawer is attached)
   is one shared function used by BOTH menu buttons (`DcAppBar`'s right
   action and `DcMenuButton`). Behavior is identical everywhere, and the
   right-side button never silently no-ops on a page without a drawer.

## Per-page audit (all screens verified)

| Page | Header layout |
| --- | --- |
| Home · Analyze (scan) · History · Assistant · Profile (main shell tabs) | Brand row + ONE ☰ right (`DcAppBar`, `implyLeading: false`) |
| Dashboard | Back arrow left + ONE ☰ right (`DcAppBar(leading: DcBackLeading())`) |
| How It Works · About · Privacy · Library · Library article · Reliability Check · Reliability Dashboard · Multi-Image Comparison · Lesion Tracker · Tracker record · Warning Signs Checker · Photo Guide · Find Nearby Doctors · Settings | Back arrow left (`DcBackLeading`) + ONE ☰ right (`DcMenuButton`) |
| Sign in · Sign up · Forgot password · Splash · Onboarding · PDF viewer · Prediction report | No drawer, no menu button (back arrow only where pushed) |

Every Scaffold that hosts `AppDrawer` was checked; all 16 attach points
use the explicit `leading: DcBackLeading()` pattern or the guarded
`DcAppBar`, so Flutter's automatic left-side drawer ☰ can never appear.

## Notes

- The drawer itself (`AppDrawer`) opens from the left, highlights the
  current page, and is unchanged.
- Verified statically (bracket balance + full codebase grep). Rebuild the
  app (`flutter pub get && flutter run` / `flutter build apk`) to pick up
  the change — an already-installed APK built from older sources will
  still show the old behavior.

## Follow-up: login page back button

The login page (and sign-up page) already carries a back button in the
header — `AuthBackButton`, the 44×44 outlined arrow chip at the top-left
above the auth card. It was improved so it behaves like a true Back
button: it POPS to the previous screen when a back stack exists (e.g.
login pushed from the drawer's Sign In entry), and otherwise lands on
Home (Guest Mode browsing), matching `DcBackLeading`. The Forgot Password
page has its own app-bar back arrow. If the button is not visible in a
running app, the APK was built from older sources — rebuild from this
archive.

