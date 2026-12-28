#!/usr/bin/env bash
set -euo pipefail

UNIT="/usr/lib/systemd/user/plasma-login-kwin_wayland.service"
OVERRIDE_DIR="/etc/systemd/user/plasma-login-kwin_wayland.service.d"
OVERRIDE_FILE="$OVERRIDE_DIR/override.conf"

if [[ ! -f "$UNIT" ]]; then
  echo "Unit file not found: $UNIT"
  exit 1
fi

ORIG_EXEC=$(grep '^ExecStart=' "$UNIT" | head -n1 | cut -d= -f2-)
if [[ -z "$ORIG_EXEC" ]]; then
  echo "Could not find ExecStart in $UNIT"
  exit 1
fi

NEW_EXEC=$(printf '%s' "$ORIG_EXEC" | sed -E 's/ --inputmethod[= ][^ ]+//g')

sudo mkdir -p "$OVERRIDE_DIR"
printf '[Service]\nExecStart=\nExecStart=%s\n' "$NEW_EXEC" | sudo tee "$OVERRIDE_FILE" >/dev/null

echo "Updated $OVERRIDE_FILE"
echo "New ExecStart: $NEW_EXEC"
echo "Reboot (or run 'sudo systemctl restart plasmalogin' from a TTY) to apply."
