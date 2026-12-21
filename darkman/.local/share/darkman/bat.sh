#!/usr/bin/env dash

set -eu

case "$1" in
light | dark) ;;
*) exit 0 ;;
esac

ln -sfn "$1.conf" "${XDG_CONFIG_HOME:-$HOME/.config}/bat/config"
