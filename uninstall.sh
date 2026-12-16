#!/usr/bin/env bash
# Uninstall recording-watch for the current user. Recordings are left untouched.
set -euo pipefail

SERVICE="recording-watch.service"
BIN="$HOME/.local/bin/recording-watch"
UNIT="$HOME/.config/systemd/user/$SERVICE"

systemctl --user disable --now "$SERVICE" 2>/dev/null || true
rm -f "$UNIT"
systemctl --user daemon-reload
rm -f "$BIN"

echo "Uninstalled recording-watch. Your recordings and lock file were left untouched."
echo "To disable boot autostart as well: sudo loginctl disable-linger $USER"
