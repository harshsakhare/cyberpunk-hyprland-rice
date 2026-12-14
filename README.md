# Cyberpunk Hyprland 0.57 Rice

A neon purple (`#9e38e8`) and electric cyan (`#00e5ff`) Arch Linux + **Hyprland 0.57** (`hyprland.lua`) desktop rice powered by **Quickshell**, **Alacritty**, **Cava**, **Rofi**, and **awww**.

![Cyberpunk Desktop](assets/2026-12-14-111416_hyprshot.png)

![Cyberpunk Desktop](assets/2026-12-14-111842_hyprshot.png)

![Cyberpunk Desktop](assets/2026-12-14-111936_hyprshot.png)

![Cyberpunk Desktop](assets/2026-12-14-111953_hyprshot.png)

![Cyberpunk Desktop](assets/2026-12-14-112009_hyprshot.png)

## Features
- **Quickshell Top Bar & HUD:** Flush `#0f081b` bar with Kanji workspaces (`一`–`十`), live Cava audio spectrum visualizer, MPRIS/Spotify track info + playback controls, volume slider, seamless notched dropdowns (Calendar, Media Controls, Notifications, Device Settings), and a centered Power Menu.
- **Hyprland 0.57 Lua Config:** Native `hyprland.lua` configuration with sharp 1px squared borders (`rounding = 0`) and modular theme switching.
- **Unified App Palette:** Coordinated colors across Quickshell, Alacritty, Kitty, Rofi, Cava, GTK 3/4, Firefox (Pywalfox), and Zen Browser.

## Dependencies

### Official Arch Repositories (`pacman`)
```bash
sudo pacman -S --needed hyprland quickshell awww waybar rofi alacritty kitty cava wireplumber playerctl brightnessctl hyprshot hyprpicker adw-gtk-theme xdg-desktop-portal-gtk kvantum qt6ct jq git curl ttf-jetbrains-mono-nerd
```

### AUR & Fonts (`yay` or `paru`)
```bash
yay -S --needed ttf-b612
```
*(Also install **Azeret Mono** via `ttf-azeret-mono` from the AUR or from [displaay/Azeret](https://github.com/displaay/Azeret).)*

## Installation
1. Clone the repository:
   ```bash
   git clone [https://github.com/harshsakhare/cyberpunk-hyprland-rice.git](https://github.com/harshsakhare/cyberpunk-hyprland-rice.git) && cd cyberpunk-hyprland-rice
   ```
2. Run the installer (backs up `~/.config` to `~/.config-backup-YYYYMMDD` and activates the theme):
   ```bash
   chmod +x install.sh && ./install.sh
   ```
3. Log out and log back in (or press `Super + M`).

## Keybindings
| Shortcut | Action |
| :--- | :--- |
| `Super + Q` | Open terminal |
| `Super + Space` / `Super + R` | Toggle Rofi app launcher |
| `Super + Shift + A` | Toggle Quickshell app launcher |
| `Alt + Tab` | Quickshell window switcher |
| `Super + Shift + T` | Open theme / wallpaper shifter |
| `Super + Shift + R` | Toggle Quickshell replay / record HUD |
| `Super + F3` | Toggle OpenGL Cava visualizer |
| `Super + Shift + S` | Area screenshot |
| `Print` | Full-monitor screenshot |
| `Super + Print` | Active window screenshot |
| `Super + M` | Exit Hyprland session |
