#!/usr/bin/env bash
# CI only: fails unless the APK is signed with EXPECTED_CERTIFICATE (SHA-256)
# and has EXPECTED_CODE as its versionCode. Usage: ./tool/verify_apk.sh app.apk
set -euo pipefail
apk=$1
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 | sort -V | tail -1)

certificate=$("$tools/apksigner" verify --print-certs "$apk" |
  sed -nE 's/.*certificate SHA-256 digest: ([0-9a-f]{64}).*/\1/p' | sort -u)
code=$("$tools/aapt2" dump badging "$apk" | sed -nE "s/^package:.* versionCode='([0-9]+)'.*/\1/p")
echo "certificate $certificate, versionCode $code"

[ "$certificate" = "$EXPECTED_CERTIFICATE" ] || { echo "::error::The APK is signed with another key"; exit 1; }
[ "$code" = "$EXPECTED_CODE" ] || { echo "::error::The APK has versionCode $code, not $EXPECTED_CODE"; exit 1; }
