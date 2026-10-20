#!/usr/bin/env bash
# Install the DeepSeek Harness desktop wrapper into user-scope locations:
#   ~/.local/bin/deepseek-harness-app                 launcher
#   ~/.local/share/applications/…desktop              app menu entry
#   ~/.local/share/icons/hicolor/…                     icons (svg + png)
# No root required.
#
# Usage:
#   ./install.sh              install menu entry + icons + launcher
#   ./install.sh --desktop    also place a trusted launcher on the Desktop
#   ./install.sh --uninstall  remove everything again
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons/hicolor/scalable/apps"
APP_ID="deepseek-harness"

WITH_DESKTOP=0
DO_UNINSTALL=0
for arg in "$@"; do
  case "$arg" in
    --desktop) WITH_DESKTOP=1 ;;
    --uninstall) DO_UNINSTALL=1 ;;
    -h | --help)
      sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "install.sh: unknown option: $arg (try --help)" >&2; exit 1 ;;
  esac
done

desktop_dir() {
  local d
  if command -v xdg-user-dir >/dev/null 2>&1; then
    d="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
    [ -n "$d" ] && { printf '%s\n' "$d"; return 0; }
  fi
  printf '%s\n' "$HOME/Desktop"
}

refresh_caches() {
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" || true
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  # A stale icon-theme.cache hides newly installed icons from the desktop.
  rm -f "$HOME/.local/share/icons/hicolor/icon-theme.cache"
  if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 >/dev/null 2>&1 || true
  elif command -v kbuildsycoca5 >/dev/null 2>&1; then
    kbuildsycoca5 >/dev/null 2>&1 || true
  fi
}

if [ "$DO_UNINSTALL" = 1 ]; then
  rm -f "$BIN_DIR/deepseek-harness-app" \
    "$APP_DIR/deepseek-harness.desktop" \
    "$ICON_DIR/deepseek-harness.svg" \
    "$(desktop_dir)/deepseek-harness.desktop"
  for size in 48 128 256 512; do
    rm -f "$HOME/.local/share/icons/hicolor/${size}x${size}/apps/deepseek-harness.png"
  done
  rm -f "$HOME/.local/share/icons/hicolor/icon-theme.cache"
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" || true
  refresh_caches
  echo "uninstalled"
  exit 0
fi

# Window class Chromium really advertises for --app windows
# (chrome-<host>__-Default); must match StartupWMClass or the taskbar shows
# the generic Wayland icon. Honors DSH_APP_HOST from app.conf when present.
HOST="127.0.0.1"
if [ -f "$HOME/.config/deepseek-harness/app.conf" ]; then
  # shellcheck disable=SC1091
  . "$HOME/.config/deepseek-harness/app.conf"
  HOST="${DSH_APP_HOST:-$HOST}"
fi
WMCLASS="chrome-$(printf '%s' "$HOST" | tr '[:upper:]' '[:lower:]')__-Default"

install -Dm755 "$SRC_DIR/bin/deepseek-harness-app" "$BIN_DIR/deepseek-harness-app"
install -Dm644 "$SRC_DIR/assets/deepseek-harness.svg" "$ICON_DIR/deepseek-harness.svg"
# PNG fallbacks at standard sizes: some icon engines prefer bitmaps over SVG.
for size in 48 128 256 512; do
  install -Dm644 "$SRC_DIR/assets/png/deepseek-harness-$size.png" \
    "$HOME/.local/share/icons/hicolor/${size}x${size}/apps/deepseek-harness.png"
done
sed -e "s|@EXEC@|$BIN_DIR/deepseek-harness-app|" \
  -e "s|@ICON@|deepseek-harness|" \
  -e "s|@WMCLASS@|$WMCLASS|" \
  "$SRC_DIR/deepseek-harness.desktop" \
  >"$APP_DIR/deepseek-harness.desktop"
chmod 644 "$APP_DIR/deepseek-harness.desktop"

if [ "$WITH_DESKTOP" = 1 ]; then
  DESKTOP_FILE="$(desktop_dir)/deepseek-harness.desktop"
  mkdir -p "$(dirname "$DESKTOP_FILE")"
  cp "$APP_DIR/deepseek-harness.desktop" "$DESKTOP_FILE"
  chmod +x "$DESKTOP_FILE"
  # GNOME requires an explicit trust bit; harmless elsewhere.
  command -v gio >/dev/null 2>&1 && gio set "$DESKTOP_FILE" metadata::trusted true 2>/dev/null || true
  echo "desktop  : $DESKTOP_FILE"
fi

if command -v desktop-file-validate >/dev/null 2>&1; then
  desktop-file-validate "$APP_DIR/deepseek-harness.desktop" || true
fi

refresh_caches

echo "installed:"
echo "  launcher : $BIN_DIR/deepseek-harness-app"
echo "  menu     : $APP_DIR/deepseek-harness.desktop"
echo "  icon     : $ICON_DIR/deepseek-harness.svg (theme name: deepseek-harness)"
echo "  wmclass  : $WMCLASS"
echo "NOTE: the repository copy ./deepseek-harness.desktop is a template with"
echo "@PLACEHOLDERS@ — never copy it directly. Re-run ./install.sh instead"
echo "(add --desktop for a Desktop launcher)."
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "note: add $BIN_DIR to your PATH to launch from a terminal" ;;
esac
