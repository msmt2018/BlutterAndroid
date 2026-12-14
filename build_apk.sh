#!/usr/bin/env bash
# Portable BlutterAndroid APK build entrypoint.
# Usage: bash ./build_apk.sh [assembleDebug|assembleRelease]
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

TASK="${1:-assembleRelease}"
case "$TASK" in
  assembleDebug|assembleRelease) ;;
  *)
    echo "Unsupported Gradle task: $TASK" >&2
    echo "Usage: bash $0 [assembleDebug|assembleRelease]" >&2
    exit 2
    ;;
esac

# Respect CI/local toolchain configuration. Do not hard-code a developer path.
if [[ -n "${JAVA_HOME:-}" ]]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

if [[ -z "${ANDROID_HOME:-}" && -n "${ANDROID_SDK_ROOT:-}" ]]; then
  export ANDROID_HOME="$ANDROID_SDK_ROOT"
fi
if [[ -z "${ANDROID_SDK_ROOT:-}" && -n "${ANDROID_HOME:-}" ]]; then
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
fi

if [[ -z "${ANDROID_HOME:-}" ]]; then
  echo "Android SDK not found. Set ANDROID_HOME or ANDROID_SDK_ROOT." >&2
  exit 2
fi

if [[ ! -x ./gradlew ]]; then
  echo "Gradle wrapper missing or not executable: $ROOT_DIR/gradlew" >&2
  exit 2
fi

./gradlew ":app:$TASK" --no-daemon --stacktrace

echo "APK output directory: $ROOT_DIR/app/build/outputs/apk/"
find "$ROOT_DIR/app/build/outputs/apk" -type f -name '*.apk' -print
