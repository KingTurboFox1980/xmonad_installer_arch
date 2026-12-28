#!/usr/bin/env bash
set -euo pipefail

FILE="/etc/sudoers.d/pwfeedback"

if sudo test -f "$FILE"; then
    echo "pwfeedback is already enabled ($FILE exists)."
    exit 0
fi

echo 'Defaults pwfeedback' | sudo tee "$FILE" >/dev/null
sudo chmod 0440 "$FILE"

if sudo visudo -c; then
    echo "Done! You'll now see asterisks when typing your sudo password."
else
    echo "Syntax check failed; removing $FILE to keep sudo safe."
    sudo rm -f "$FILE"
    exit 1
fi
