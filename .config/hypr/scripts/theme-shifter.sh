#!/usr/bin/env bash
set -euo pipefail

THEMES_DIR="$HOME/.config/hypr-themes"
CACHE_FILE="$HOME/.cache/current-hypr-theme"
mkdir -p "$HOME/.cache" "$HOME/.cache/wal" "$HOME/.config/rofi" "$HOME/.config/kitty" \
         "$HOME/.config/alacritty" "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" \
         "$HOME/.config/cava/themes" "$HOME/.config/swaync"

if [[ "${1:-}" == "--restore" ]]; then
    THEME=$(cat "$CACHE_FILE" 2>/dev/null || echo "christmas")
else
    THEME=$(find "$THEMES_DIR" -mindepth 1 -maxdepth 1 -type d -printf "%f\n" | sort | rofi -dmenu -p "󰏘 Theme")
    [[ -z "$THEME" ]] && exit 0
fi

THEME_PATH="$THEMES_DIR/$THEME"
[[ ! -d "$THEME_PATH" ]] && exit 1

echo "$THEME" > "$CACHE_FILE"

# 1. Symlink configs
ln -sf "$THEME_PATH/colors.css" "$HOME/.config/waybar/colors.css"
ln -sf "$THEME_PATH/hypr-colors.lua" "$HOME/.config/hypr/theme-colors.lua"
[[ -f "$THEME_PATH/rofi-colors.rasi" ]] && ln -sf "$THEME_PATH/rofi-colors.rasi" "$HOME/.config/rofi/colors.rasi"
[[ -f "$THEME_PATH/kitty.conf" ]] && ln -sf "$THEME_PATH/kitty.conf" "$HOME/.config/kitty/theme.conf"
[[ -f "$THEME_PATH/alacritty.toml" ]] && ln -sf "$THEME_PATH/alacritty.toml" "$HOME/.config/alacritty/alacritty.toml"
[[ -f "$THEME_PATH/gtk3.css" ]] && ln -sf "$THEME_PATH/gtk3.css" "$HOME/.config/gtk-3.0/gtk.css"
[[ -f "$THEME_PATH/gtk4.css" ]] && ln -sf "$THEME_PATH/gtk4.css" "$HOME/.config/gtk-4.0/gtk.css"
[[ -f "$THEME_PATH/cava-theme" ]] && ln -sf "$THEME_PATH/cava-theme" "$HOME/.config/cava/themes/active"
[[ -f "$THEME_PATH/swaync-colors.css" ]] && ln -sf "$THEME_PATH/swaync-colors.css" "$HOME/.config/swaync/colors.css"

# 2. Apply wallpaper via awww
WALLPAPER=$(find "$THEME_PATH/wallpapers" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) | shuf -n 1)
if [[ -n "$WALLPAPER" ]]; then
    if ! awww query >/dev/null 2>&1; then
        nohup awww-daemon >/dev/null 2>&1 &
        sleep 0.5
    fi
    awww img "$WALLPAPER" --transition-type grow --transition-pos 0.5,0.5 --transition-fps 60 --transition-duration 1.1
fi

# 3. Reload Hyprland, Kitty, Cava
hyprctl reload >/dev/null 2>&1 || true
pkill -USR1 -x kitty 2>/dev/null || true
pkill -f "cava -p /tmp/waybar-cava.conf" 2>/dev/null || true
pkill -f "cava -p /tmp/qs-cyber-cava.conf" 2>/dev/null || true
pkill -USR1 -x cava 2>/dev/null || true

# 4. Swap Shell: Quickshell (cyberpunk) vs Waybar + SwayNC (christmas / monochrome)
if [[ -f "$THEME_PATH/quickshell/shell.qml" ]] && command -v quickshell >/dev/null 2>&1; then
    pkill -x waybar 2>/dev/null || true
    pkill -x swaync 2>/dev/null || true
    pkill -x quickshell 2>/dev/null || true
    sleep 0.25
    nohup env QT_SCALE_FACTOR_ROUNDING_POLICY=PassThrough quickshell -p "$THEME_PATH/quickshell/shell.qml" >/dev/null 2>&1 &
else
    pkill -x quickshell 2>/dev/null || true
    pkill -x waybar 2>/dev/null || true
    sleep 0.2
    nohup waybar >/dev/null 2>&1 &
    pgrep -x swaync >/dev/null 2>&1 || nohup swaync >/dev/null 2>&1 &
    sleep 0.2
    swaync-client --reload-css >/dev/null 2>&1 || true
fi

# 5. Reload GTK3 & Firefox / Zen / Spotify hooks
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' >/dev/null 2>&1 || true
fi

if [[ -f "$THEME_PATH/pywalfox.json" ]]; then
    ln -sf "$THEME_PATH/pywalfox.json" "$HOME/.cache/wal/colors.json"
    PYWALFOX=$(command -v pywalfox || echo "$HOME/.local/bin/pywalfox")
    [[ -x "$PYWALFOX" ]] && "$PYWALFOX" update >/dev/null 2>&1 || true
fi

if [[ -f "$THEME_PATH/zen-colors.css" ]]; then
    ZEN_PROFILE=$(find "$HOME/.zen" "$HOME/.var/app/app.zen_browser.zen/.zen" -maxdepth 1 -mindepth 1 -type d -iname "*release*" 2>/dev/null | head -n 1)
    [[ -z "$ZEN_PROFILE" ]] && ZEN_PROFILE=$(find "$HOME/.zen" "$HOME/.var/app/app.zen_browser.zen/.zen" -maxdepth 1 -mindepth 1 -type d -iname "*default*" 2>/dev/null | head -n 1)
    [[ -n "$ZEN_PROFILE" && -d "$ZEN_PROFILE/chrome" ]] && ln -sf "$THEME_PATH/zen-colors.css" "$ZEN_PROFILE/chrome/zen-colors.css"
    for ff_link in "$HOME"/.config/mozilla/firefox/*/chrome/glass-colors.css "$HOME"/.mozilla/firefox/*/chrome/glass-colors.css; do
        [[ -L "$ff_link" || -f "$ff_link" ]] && ln -sf "$THEME_PATH/zen-colors.css" "$ff_link"
    done
fi
# === SPICETIFY SYNC START ===
export PATH="$HOME/.spicetify:$HOME/.local/bin:/usr/local/bin:/usr/bin:$PATH"
SPICETIFY_BIN=$(command -v spicetify || true)
if [[ -n "$SPICETIFY_BIN" ]]; then
    (
        set +e
        LOG="$HOME/.cache/spicetify-sync.log"
        {
            echo "=== $(date) | Switching Spotify to: $THEME ==="
            if [[ "$THEME" == "cyberpunk" && -d "$HOME/.config/spicetify/Themes/Cyberpunk" ]]; then
                "$SPICETIFY_BIN" config current_theme Cyberpunk color_scheme cyberpunk
            elif [[ -f "$HOME/.config/spicetify/Themes/tui/color.ini" ]] && grep -qi "^\[$THEME\]" "$HOME/.config/spicetify/Themes/tui/color.ini"; then
                "$SPICETIFY_BIN" config current_theme tui color_scheme "$THEME"
            elif [[ -f "$HOME/.config/spicetify/Themes/LiquidGlass/color.ini" ]] && grep -qi "^\[$THEME\]" "$HOME/.config/spicetify/Themes/LiquidGlass/color.ini"; then
                "$SPICETIFY_BIN" config current_theme LiquidGlass color_scheme "$THEME"
            else
                echo "No matching Spicetify scheme found for: $THEME"
                exit 0
            fi

            WAS_RUNNING=0
            if pgrep -x spotify >/dev/null 2>&1; then
                WAS_RUNNING=1
            fi

            if "$SPICETIFY_BIN" apply --no-restart; then
                if [[ "$WAS_RUNNING" -eq 1 ]]; then
                    pkill -x spotify 2>/dev/null || true
                    sleep 0.8
                    setsid -f spotify >/dev/null 2>&1 </dev/null
                fi
            fi
        } >"$LOG" 2>&1
    ) &
fi
# === SPICETIFY SYNC END ===
