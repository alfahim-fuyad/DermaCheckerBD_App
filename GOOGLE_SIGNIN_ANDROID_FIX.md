# Google Sign-In on Android — root cause and fix

## Symptom

Tapping the Google button in the Android app fails with
`sign_in_failed` (or `DEVELOPER_ERROR` / code 10), while Google login on
the website (dermacheckerbd.hostless.app) works perfectly.

## Root cause (verified, not guessed)

Native Android Google sign-in has **three** requirements. Two of them
were missing in the app build; the third was missing on the backend:

1. **`serverClientId` was empty.** The app created
   `GoogleSignIn(serverClientId: String.fromEnvironment('DC_GOOGLE_WEB_CLIENT_ID'))`
   and no build ever passed that define — the repo contained no client ID
   at all. Without a web client ID the Android SDK cannot request an ID
   token, so `signIn()` throws before anything else can happen.

2. **No Android OAuth client was registered** for the app's package name
   + SHA-1. Google only accepts a native sign-in from an app whose
   `applicationId` + signing-key fingerprint are registered in the SAME
   Google Cloud project as the web client. No client ID anywhere in the
   repo ⇒ no registration had been done.

3. **The backend exchange endpoint did not exist.** The app posted the ID
   token to `POST /api/auth/google/` — that URL returns 404 on the live
   host (verified). Even with (1) and (2) fixed, sign-in would stop at
   the token exchange.

The website works because it uses a completely different flow:
`/oauth/google/login/` (server-side authorization-code OAuth with a
client secret) — verified live, it redirects to accounts.google.com with
web client ID
`935707637226-jpnnp2afomsfa2urg6r7150dh9gk3nha.apps.googleusercontent.com`.
That flow was **not modified**.

## What was fixed in this repo

### App (Flutter/Android) — no login-screen redesign

| File | Change |
|---|---|
| `lib/screens/auth/login_screen.dart` | `serverClientId` now **defaults to the website's web client ID** (`935707637226-…nha.apps.googleusercontent.com`, overridable via `--dart-define=DC_GOOGLE_WEB_CLIENT_ID=…`). The build no longer depends on a dart-define to request an ID token. |
| `android/app/debug.keystore` (new) | Committed, repo-stable debug keystore. Debug builds **and** release builds without `key.properties` now sign with ONE stable fingerprint on every machine and every CI run. |
| `android/app/build.gradle.kts` | `signingConfigs.debug` now points at the committed keystore, so the fallback release signing keeps the same SHA-1. |
| `lib/services/auth_service.dart` | Token exchange now posts to the extension endpoint `POST /api/ext/auth/google/` (the real mount point of `mobile_ext`), with an honest 404 → message when it is not deployed yet. |
| `scripts/android_signing_info.sh` (new) | Prints the applicationId and the SHA-1/SHA-256 fingerprints to register. Run: `bash scripts/android_signing_info.sh`. |

Note: **google-services.json / the Google Services Gradle plugin are NOT
required** for `google_sign_in` when the web client ID is explicit — do
not add a Firebase config to this app.

### Backend extension (`backend_extensions/mobile_ext` — deploy to the Django project)

- `POST /api/ext/auth/google/` (`views.google_auth_view`) — JSON
  `{"id_token": "…"}`:
  - verifies the ID token via Google's tokeninfo endpoint (signature and
    expiry are validated by Google — no new pip dependency),
  - enforces `aud == MOBILE_GOOGLE_WEB_CLIENT_ID` (default = the website
    client above), trusted issuers, `exp`, `email_verified`,
  - find-or-creates the user **by e-mail** — the same identity the
    website's Google OAuth logs in, so an existing account (even one
    created earlier with e-mail/password) is reused, never duplicated;
    new Google-only users get an unusable password,
  - returns `{"token": <DRF token>, "user": {…}}` — the same shape
    `/api/auth/token/` answers with, so the app's session handling is
    reused unchanged.
- Install is the same two steps as before (copy `mobile_ext/` next to
  `apps/`, include `path("api/ext/", include("mobile_ext.urls"))`), then
  deploy. No settings change needed; set
  `MOBILE_GOOGLE_WEB_CLIENT_ID` only if you use a different project.

## One manual step (cannot be done from code)

Register the Android OAuth client in the **same Google Cloud project that
owns the web client** (project number 935707637226):

1. Google Cloud Console → APIs & Services → Credentials.
2. Create credentials → **OAuth client ID** → **Android**.
3. Package name: `com.dermacheckerbd.derma_checker_bd`
4. SHA-1 (from `bash scripts/android_signing_info.sh`):
   ```
   37:82:F1:5C:CF:54:55:98:BF:00:9F:7F:B3:D9:65:A7:25:4E:40:29
   ```
   (SHA-256, also printed by the script:
   `48:3B:10:EF:72:6A:AA:E1:B8:98:2B:B0:79:30:E2:D1:9D:A7:6B:DF:4F:D2:5C:63:80:4A:4E:EA:A3:EA:89:DA`)
5. Save. Registration is instant (no review needed for Android clients).

If you later sign releases with a separate upload keystore
(`android/key.properties`), register its SHA-1 as a **second** Android
client — the script prints both.

## Resulting flow (in-app, no browser)

Google account chooser (native sheet) → Google returns an ID token
(`aud` = website's web client) → app posts it to
`POST /api/ext/auth/google/` → backend verifies + issues the app's DRF
token → app logs in with the SAME account as the website. The website's
`/oauth/google/login/` flow is untouched.

## Test checklist (after the console step + extension deploy)

1. `flutter build apk --release` on a device with Play Services.
2. Tap the Google button → native account chooser appears (no browser).
3. Choose an account that exists on the website → app lands on Home;
   `GET /api/auth/me/` shows the same profile as the website.
4. Choose a brand-new Google account → account is created and logged in;
   it also appears as a user in the Django admin.
5. Cancel the chooser → nothing happens (no error).
6. Airplane mode → "No network connection" message.
7. Before the extension is deployed → honest "endpoint required" message,
   e-mail sign-in still works.

## CI keystore fix (#35 — validateSigningDebug failure)

The GitHub Actions run failed with:

```
Keystore file '.../android/app/debug.keystore' not found for signing config 'debug'.
```

The keystore ships in the delivery zip (`android/app/debug.keystore`,
PKCS12, alias `androiddebugkey`, passwords `android`,
SHA-1 `37:82:F1:5C:CF:54:55:98:BF:00:9F:7F:B3:D9:65:A7:25:4E:40:29`) but was
missing from the repository on GitHub — Flutter's default `android/.gitignore`
contains `**/*.keystore`, which strips the file on any git push.

Three layers now prevent this from recurring:

1. **Gradle self-heal** — `android/app/build.gradle.kts` registers an
   `ensureDebugKeystore` task that depends on `validateSigningDebug` and
   regenerates the debug keystore with the standard debug credentials when
   the file is absent. Any checkout builds successfully even without the
   committed file. When the file IS present the task is a no-op, so the
   stable SHA-1 registered with the Google OAuth Android client is kept.
2. **gitignore corrections** — a new `android/.gitignore` keeps the CI-only
   `key.properties` / `**/*.keystore` / `**/*.jks` rules but re-includes the
   repo-local debug keystore with `!app/debug.keystore`. The new root
   `.gitignore` ignores build output without touching the keystore.
3. **Shipped workflow** — `.github/workflows/build-apk.yml` checks out,
   ensures the debug keystore, optionally restores the upload keystore from
   the `KEYSTORE_BASE64` / `KEY_PROPERTIES` secrets, builds the release APK
   and uploads it as an artifact.

After pushing the updated zip contents, the debug APK build passes again;
once the keystore file itself is committed to the repo, every build reuses
the same stable fingerprint for Google sign-in.

## Update — 2026-12-16 (app-side fix: the empty dart-define trap)

Verified on the live host (dermacheckerbd.hostless.app):

| Check | Result |
|---|---|
| `POST /api/ext/auth/google/` | **404 — extension not deployed yet** |
| `/oauth/google/login/` | 302 → accounts.google.com (website Google login works) |
| `GET /api/auth/token/` | 405 (POST endpoint healthy) |

New app-side fix (this update):

1. **`.env` broke `serverClientId` for every CI/local build.** The build
   recipe is `flutter build apk --dart-define-from-file=.env`, and `.env`
   contained `DC_GOOGLE_WEB_CLIENT_ID=` (present but EMPTY). Dart's
   `String.fromEnvironment` treats a present-but-empty define as a real
   value — so the code default (the website's web client ID) was
   overridden with `''`, `GoogleSignIn` got an empty `serverClientId`, and
   every native attempt failed before the account chooser (sign_in_failed /
   the "no idToken" fallback). The real client ID (a PUBLIC identifier, the
   same one the website redirects with) is now committed in `.env` and
   `.env.example`, and `login_screen.dart` additionally falls back to the
   website client ID when the define comes through empty — native Google
   sign-in now survives ANY build configuration.

Remaining manual steps (cannot be done from this repo):

1. **Google Cloud Console** (project 935707637226): register the **Android**
   OAuth client — package `com.dermacheckerbd.derma_checker_bd`, SHA-1
   `37:82:F1:5C:CF:54:55:98:BF:00:9F:7F:B3:D9:65:A7:25:4E:40:29`
   (verified against the committed `android/app/debug.keystore`).
2. **Deploy `backend_extensions/`** to the Django project so
   `POST /api/ext/auth/google/` (and the other `/api/ext/…` endpoints)
   exist — until then the app shows its friendly fallback
   (e-mail sign-in, or "Open website" which starts the website's
   `/oauth/google/login/` flow directly).
