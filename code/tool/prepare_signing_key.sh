#!/usr/bin/env bash
# CI only: puts the key that signs the APK in a file and tells the next steps.
#
# In:  KEYSTORE_BASE64, KEYSTORE_PASSWORD (repository secrets, may be empty)
#      REQUIRED=true to fail when they are missing
# Out: environment ANDROID_KEYSTORE_PATH and ANDROID_KEYSTORE_PASSWORD (read by
#      android/app/build.gradle.kts); step outputs `certificate` (SHA-256) and
#      `suffix` (for the name of the APK, empty for the real key)
set -euo pipefail

fail() { echo "::error::$1"; exit 1; }

# Pasting on a phone easily adds spaces or line breaks.
encoded=$(printf '%s' "${KEYSTORE_BASE64:-}" | tr -d '[:space:]')
password=$(printf '%s' "${KEYSTORE_PASSWORD:-}" | tr -d '[:space:]')
keystore="$RUNNER_TEMP/release.p12"
suffix=""

if [ -n "$encoded" ] && [ -n "$password" ]; then
  printf '%s' "$encoded" | base64 -d > "$keystore" 2>/dev/null ||
    fail "ANDROID_KEYSTORE_BASE64 is not valid: paste the whole text again"
elif [ -n "$encoded$password" ]; then
  fail "Only one signing secret is set: both ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD are needed"
elif [ "${REQUIRED:-false}" = "true" ]; then
  fail "Set the secrets ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD (see Releasing in the README)"
else
  echo "::warning::No signing secrets: this APK gets a one-off test key and will not install over another one"
  suffix="-test"
  password=$(openssl rand -hex 16)
  keytool -genkeypair -keystore "$keystore" -storetype PKCS12 -storepass "$password" \
    -alias svg-gallery -keyalg RSA -keysize 2048 -validity 30 -dname "CN=SVG Gallery test"
fi
echo "::add-mask::$password"

certificate=$(keytool -exportcert -keystore "$keystore" -storepass "$password" -alias svg-gallery 2>/dev/null |
  sha256sum | cut -d' ' -f1) ||
  fail "The signing key does not open: paste ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD again, whole"

{
  echo "ANDROID_KEYSTORE_PATH=$keystore"
  echo "ANDROID_KEYSTORE_PASSWORD=$password"
} >> "$GITHUB_ENV"
{
  echo "certificate=$certificate"
  echo "suffix=$suffix"
} >> "$GITHUB_OUTPUT"
echo "Signing certificate SHA-256: $certificate"
