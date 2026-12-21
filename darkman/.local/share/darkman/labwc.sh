#!/usr/bin/env dash

set -eu

case "$1" in
light | dark) ;;
*) exit 0 ;;
esac

ln -sfn "$1" "${XDG_DATA_HOME:-$HOME/.local/share}/themes/labwc"
pkill -HUP -x labwc 2>/dev/null || true
