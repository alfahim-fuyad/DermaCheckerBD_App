#!/usr/bin/env bash
# Prints everything Google's Cloud Console needs for the Android OAuth
# client registration of DermaCheckerBD (GOOGLE_SIGNIN_ANDROID_FIX.md).
#
#   bash scripts/android_signing_info.sh
#
# Registers in Google Cloud Console → APIs & Services → Credentials:
#   Create credentials → OAuth client ID → Android
#     Package name: <printed applicationId>
#     SHA-1:        <printed SHA-1 of the keystore that signs your build>
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

APP_ID=$(grep -o 'applicationId = "[^"]*"' "$ROOT/android/app/build.gradle.kts" | cut -d'"' -f2)
echo "applicationId (Android package name): $APP_ID"
echo

fingerprint() {
  local ks="$1" store_pass="$2" alias="$3" label="$4"
  echo "== $label =="
  keytool -list -v -keystore "$ks" -alias "$alias" -storepass "$store_pass" 2>/dev/null \
    | grep -E "SHA1:|SHA256:" | sed 's/^[[:space:]]*//'
  echo
}

# 1. Repo-stable debug keystore (signs debug builds and, when
#    android/key.properties is absent, release builds as well).
if [[ -f "$ROOT/android/app/debug.keystore" ]]; then
  fingerprint "$ROOT/android/app/debug.keystore" android androiddebugkey \
    "Stable repo keystore (android/app/debug.keystore) — use THIS SHA-1"
else
  echo "android/app/debug.keystore missing — run: keytool -genkeypair -v -keystore android/app/debug.keystore -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Android Debug,O=DermaCheckerBD,C=US'"
fi

# 2. CI/upload keystore (android/key.properties), if present — register its
#    SHA-1 as a SECOND Android client when you sign releases with it.
KPROPS="$ROOT/android/key.properties"
if [[ -f "$KPROPS" ]]; then
  alias=$(grep '^keyAlias=' "$KPROPS" | cut -d= -f2-)
  store=$(grep '^storeFile=' "$KPROPS" | cut -d= -f2-)
  pass=$(grep '^storePassword=' "$KPROPS" | cut -d= -f2-)
  ks="$ROOT/android/app/$store"
  [[ -f "$ks" ]] || ks="$store"
  if [[ -f "$ks" ]]; then
    fingerprint "$ks" "$pass" "$alias" "Release upload keystore ($store)"
  else
    echo "key.properties points to '$store' but the file was not found."
  fi
else
  echo "android/key.properties not present — release builds fall back to the stable repo keystore above."
fi

echo "Web client ID (serverClientId, already baked into the app):"
echo "  935707637226-jpnnp2afomsfa2urg6r7150dh9gk3nha.apps.googleusercontent.com"
