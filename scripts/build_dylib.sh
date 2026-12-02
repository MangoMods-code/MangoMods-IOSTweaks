#!/usr/bin/env bash
# Build ModMenu.dylib for a game. Runs on macOS (GitHub Actions macos runner).
# usage: scripts/build_dylib.sh games/<game> [out_dir]
set -euo pipefail
GAME_DIR="$1"
OUT="${2:-build}"
mkdir -p "$OUT"
shopt -s nullglob
GAME_SRCS=("$GAME_DIR"/*.mm)

xcrun -sdk iphoneos clang++ \
  -arch arm64 -miphoneos-version-min=15.0 \
  -dynamiclib -std=c++17 -fobjc-arc -O2 \
  -Icore \
  -framework UIKit -framework Foundation -framework CoreGraphics \
  -install_name @executable_path/Frameworks/ModMenu.dylib \
  core/*.mm "${GAME_SRCS[@]}" \
  -o "$OUT/ModMenu.dylib"

echo "Built $OUT/ModMenu.dylib"
