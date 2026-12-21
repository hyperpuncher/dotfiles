#!/usr/bin/env dash

set -eu

case "$1" in
light) signal=USR2 ;;
dark) signal=USR1 ;;
*) exit 0 ;;
esac

ln -sfn "$1.ini" "${XDG_CONFIG_HOME:-$HOME/.config}/foot/themes/colorscheme.ini"
pkill -"$signal" -x foot 2>/dev/null || true
pkill -"$signal" -x footclient 2>/dev/null || true
