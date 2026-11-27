#!/usr/bin/env bash
set -euo pipefail
flutter pub get
dart format .
flutter analyze
flutter test
