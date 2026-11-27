#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -d "$PROJECT_ROOT/android" || -d "$PROJECT_ROOT/ios" ]]; then
  echo "android/ or ios/ already exists. Refusing to overwrite or nest platform files." >&2
  exit 1
fi
command -v flutter >/dev/null 2>&1 || { echo "Flutter is not installed or not on PATH." >&2; exit 1; }
TEMP_ROOT="$(mktemp -d)"
cleanup() { rm -rf "$TEMP_ROOT"; }
trap cleanup EXIT
flutter create --project-name noor --org com.noor --platforms android,ios "$TEMP_ROOT"
cp -R "$TEMP_ROOT/android" "$PROJECT_ROOT/"
cp -R "$TEMP_ROOT/ios" "$PROJECT_ROOT/"
echo "Created native Android/iOS folders. Next run: flutter pub get && flutter analyze"
