#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing Arch + AUR dependencies..."
sudo pacman -S --needed hyprland quickshell awww waybar rofi kitty alacritty cava \
  adw-gtk-theme xdg-desktop-portal-gtk jq playerctl brightnessctl \
  ttf-jetbrains-mono-nerd ttf-azeret-mono

echo "Backing up existing configs to ~/.config-backup-$(date +%Y%m%d)..."
BACKUP_DIR="$HOME/.config-backup-$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR" "$HOME/.config/hypr-themes"

for dir in hypr waybar rofi kitty alacritty gtk-3.0 gtk-4.0 cava swaync; do
    [ -d "$HOME/.config/$dir" ] && cp -r "$HOME/.config/$dir" "$BACKUP_DIR/"
    mkdir -p "$HOME/.config/$dir"
done

cp -r "$REPO_DIR/.config/hypr-themes/cyberpunk" "$HOME/.config/hypr-themes/"
cp -r "$REPO_DIR/.config/hypr/"* "$HOME/.config/hypr/"
cp -r "$REPO_DIR/.config/rofi/"* "$HOME/.config/rofi/"
cp -r "$REPO_DIR/.config/kitty/"* "$HOME/.config/kitty/"
cp -r "$REPO_DIR/.config/gtk-3.0/"* "$HOME/.config/gtk-3.0/"
cp -r "$REPO_DIR/.config/gtk-4.0/"* "$HOME/.config/gtk-4.0/"
[ -d "$REPO_DIR/.config/cava" ] && cp -r "$REPO_DIR/.config/cava/"* "$HOME/.config/cava/"

chmod +x "$HOME/.config/hypr/scripts/theme-shifter.sh"
mkdir -p "$HOME/.cache"
echo "cyberpunk" > "$HOME/.cache/current-hypr-theme"
"$HOME/.config/hypr/scripts/theme-shifter.sh" --restore

echo "Done! Press Super + Shift + T anytime to switch themes."
