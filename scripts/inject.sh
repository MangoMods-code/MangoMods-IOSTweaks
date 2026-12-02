#!/usr/bin/env bash
# Inject ModMenu.dylib into a DECRYPTED IPA. Output is unsigned; sign it with
# your own signer (Mango Signer / SideStore / AltStore) before installing.
# usage: scripts/inject.sh in.ipa ModMenu.dylib out.ipa [config.json]
set -euo pipefail
IN="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
DYLIB="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
OUT_DIR="$(mkdir -p "$(dirname "$3")" && cd "$(dirname "$3")" && pwd)"
OUT="$OUT_DIR/$(basename "$3")"
CONFIG="${4:-}"
INSERT_DYLIB="${INSERT_DYLIB:-insert_dylib}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unzip -q "$IN" -d "$WORK"
APP="$(ls -d "$WORK"/Payload/*.app | head -n1)"
PLIST="$APP/Info.plist"
EXE="$APP/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$PLIST")"

# App Store binaries are FairPlay-encrypted; injecting into those just crashes.
for BIN in "$EXE" "$APP/Frameworks/UnityFramework.framework/UnityFramework"; do
  [ -f "$BIN" ] || continue
  if otool -l "$BIN" | grep -A4 LC_ENCRYPTION_INFO | grep -q "cryptid 1"; then
    echo "::error::$(basename "$BIN") is encrypted (cryptid 1). You need a decrypted IPA." >&2
    exit 1
  fi
done

mkdir -p "$APP/Frameworks"
cp "$DYLIB" "$APP/Frameworks/ModMenu.dylib"
"$INSERT_DYLIB" --inplace --all-yes --strip-codesig \
  "@executable_path/Frameworks/ModMenu.dylib" "$EXE"

if [ -n "$CONFIG" ] && [ -f "$CONFIG" ]; then
  cp "$CONFIG" "$APP/ModMenu.json"
fi

# Expose Documents in Files app / Finder (dumps, save files, mods.json override).
for KEY in UIFileSharingEnabled LSSupportsOpeningDocumentsInPlace; do
  /usr/libexec/PlistBuddy -c "Set :$KEY true" "$PLIST" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c "Add :$KEY bool true" "$PLIST"
done
# Free dev accounts choke on device restrictions / extensions; drop them.
/usr/libexec/PlistBuddy -c "Delete :UISupportedDevices" "$PLIST" 2>/dev/null || true
rm -rf "$APP/_CodeSignature" "$APP/PlugIns" "$APP/Watch"

(cd "$WORK" && zip -qry "$OUT" Payload)
echo "Wrote $OUT"
