#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
flutter create --platforms=android --org ec.edu.taller --project-name flutter_gravity_ball .
flutter pub get
