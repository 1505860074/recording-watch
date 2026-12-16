#!/usr/bin/env bash
# Install recording-watch for the current user (idempotent).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
UNIT_DIR="$HOME/.config/systemd/user"
SERVICE="recording-watch.service"

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "ERROR: ffmpeg is required but was not found in PATH." >&2
    echo "Install it first, e.g.: sudo apt install ffmpeg" >&2
    exit 1
fi

echo "==> Installing script to $BIN_DIR/recording-watch"
mkdir -p "$BIN_DIR"
install -m 0755 "$DIR/recording-watch" "$BIN_DIR/recording-watch"

echo "==> Installing systemd user unit to $UNIT_DIR/$SERVICE"
mkdir -p "$UNIT_DIR"
install -m 0644 "$DIR/$SERVICE" "$UNIT_DIR/$SERVICE"

echo "==> Enabling and (re)starting service"
systemctl --user daemon-reload
systemctl --user enable "$SERVICE"
systemctl --user restart "$SERVICE"

echo "==> Enabling lingering (boot autostart before login)"
if ! loginctl enable-linger "$USER" 2>/dev/null; then
    echo "WARNING: could not enable lingering automatically."
    echo "Run once: sudo loginctl enable-linger $USER"
else
    echo "Linger enabled for $USER."
fi

echo "==> Status"
systemctl --user --no-pager --lines=5 status "$SERVICE" || true
