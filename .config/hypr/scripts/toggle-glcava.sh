#!/usr/bin/env bash
if pgrep -f '[c]ava -p .*sdl\.conf' >/dev/null; then
  pkill -f '[c]ava -p .*sdl\.conf'
  exit 0
fi
exec cava -p "$HOME/.config/cava/sdl.conf" >/tmp/glcava.log 2>&1
