#!/bin/bash
# Quench installer.
#   Install / update:  curl -fsSL https://raw.githubusercontent.com/prvn-22/quench/main/scripts/install.sh | bash
#   Uninstall:         curl -fsSL https://raw.githubusercontent.com/prvn-22/quench/main/scripts/install.sh | bash -s -- --uninstall
# Env overrides: QUENCH_ZIP (URL or file:// path of Quench.zip; Quench.zip.sha256 must sit next to it), QUENCH_DEST (install dir).
set -euo pipefail

REPO="prvn-22/quench"
APP_NAME="Quench"
BUNDLE_ID="app.quench.mac"
DEFAULT_ZIP="https://github.com/${REPO}/releases/latest/download/${APP_NAME}.zip"
ZIP_SRC="${QUENCH_ZIP:-$DEFAULT_ZIP}"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "Quench only runs on macOS."

DEST_DIR="${QUENCH_DEST:-/Applications}"
PERSONAL=0
if [ ! -w "$DEST_DIR" ]; then DEST_DIR="$HOME/Applications"; mkdir -p "$DEST_DIR"; PERSONAL=1; fi
APP_PATH="$DEST_DIR/$APP_NAME.app"

quit_app() {
  if pgrep -xq "$APP_NAME"; then
    say "Quitting running $APP_NAME"
    osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -xq "$APP_NAME" || break; sleep 0.5; done
    pkill -x "$APP_NAME" 2>/dev/null || true
  fi
}

if [ "${1:-}" = "--uninstall" ]; then
  say "Uninstalling $APP_NAME"
  quit_app
  for d in /Applications "$HOME/Applications" "$DEST_DIR"; do
    if [ -x "$d/$APP_NAME.app/Contents/MacOS/$APP_NAME" ]; then
      "$d/$APP_NAME.app/Contents/MacOS/$APP_NAME" --cleanup >/dev/null 2>&1 || true   # removes the login item
      rm -rf "$d/$APP_NAME.app"
    fi
  done
  rm -rf "$HOME/Library/Application Support/$APP_NAME"
  defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
  rm -f "$HOME/Library/Preferences/$BUNDLE_ID.plist"
  say "Done. $APP_NAME and its data were removed."
  exit 0
fi

MACOS_MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
[ "$MACOS_MAJOR" -ge 13 ] || fail "Quench needs macOS 13 or newer (found $(sw_vers -productVersion))."

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say "Downloading $APP_NAME"
curl -fsSL "$ZIP_SRC" -o "$TMP/$APP_NAME.zip" || fail "Download failed: $ZIP_SRC"
curl -fsSL "$ZIP_SRC.sha256" -o "$TMP/$APP_NAME.zip.sha256" || fail "Checksum download failed."

say "Verifying checksum"
EXPECTED="$(awk '{print $1}' "$TMP/$APP_NAME.zip.sha256")"
ACTUAL="$(shasum -a 256 "$TMP/$APP_NAME.zip" | awk '{print $1}')"
[ -n "$EXPECTED" ] && [ "$EXPECTED" = "$ACTUAL" ] || fail "Checksum mismatch — refusing to install."

say "Unpacking"
ditto -x -k "$TMP/$APP_NAME.zip" "$TMP/out"
[ -d "$TMP/out/$APP_NAME.app" ] || fail "Archive did not contain $APP_NAME.app."

quit_app
say "Installing to $APP_PATH"
rm -rf "$APP_PATH"
ditto "$TMP/out/$APP_NAME.app" "$APP_PATH"
xattr -dr com.apple.quarantine "$APP_PATH" 2>/dev/null || true

say "Launching $APP_NAME"
open "$APP_PATH"
say "Installed: $APP_PATH"
if [ "$PERSONAL" = 1 ]; then
  say "Note: /Applications needs admin rights, so Quench was installed for your user only (in ~/Applications)."
  say "Open it from Spotlight/Launchpad, or run:  open \"$DEST_DIR\""
fi
say "Look for the 💧 in your menu bar. If it's missing, your menu bar may be full: quit a few other menu-bar apps, or open Quench from Spotlight to reach Settings."
