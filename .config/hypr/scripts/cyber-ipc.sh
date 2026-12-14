#!/usr/bin/env bash
ACTION="${1:-toggleLauncher}"
SHELL_QML="$HOME/.config/hypr-themes/cyberpunk/quickshell/shell.qml"

if pgrep -x quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$SHELL_QML" call cyberpunk "$ACTION" >/dev/null 2>&1 && exit 0
fi

case "$ACTION" in
    toggleLauncher) exec rofi -show drun ;;
    toggleSwitcher) exec rofi -show window ;;
    *) exit 0 ;;
esac
