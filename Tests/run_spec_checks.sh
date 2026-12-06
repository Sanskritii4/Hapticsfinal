#!/bin/sh
# Compiles the haptic language + encoder with the checks and runs them. No Xcode project needed.
set -e
cd "$(dirname "$0")/.."
OUT="${TMPDIR:-/tmp}/hapticlab-spec-checks"
swiftc HapticLab/HapticLanguage.swift HapticLab/HapticEncoder.swift HapticLab/HapticProfile.swift HapticLab/TurnRule.swift HapticLab/OffRouteRule.swift HapticLab/PlaybackRule.swift Tests/SpecChecks/main.swift -o "$OUT"
"$OUT"
