#!/usr/bin/env bash
# Winmarchy — Apple Liquid Glass × Windows 11 Pro Dotfiles Installer for Omarchy / Hyprland
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.config/winmarchy-backups/$STAMP"

BOLD='\033[1m'
CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RESET='\033[0m'

info()  { printf "${CYAN}==>${RESET} ${BOLD}%s${RESET}\n" "$1"; }
ok()    { printf "${GREEN}  ✓${RESET} %s\n" "$1"; }
warn()  { printf "${YELLOW}  !${RESET} %s\n" "$1"; }

backup_if_exists() {
  local src="$1"
  if [[ -e "$src" ]]; then
    local rel="${src#"$HOME"/}"
    mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
    cp -a "$src" "$BACKUP_DIR/$rel"
  fi
}

printf "\n${BOLD}Winmarchy Installer${RESET} — Windows 11 Pro × Apple Liquid Glass for Omarchy\n"
printf "Backups will be saved to: %s\n\n" "$BACKUP_DIR"

# 1. Dependency checks
info "Checking dependencies..."
for cmd in hyprctl omarchy python3 jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    warn "Required command '$cmd' not found in PATH — continuing, but some features require Omarchy + Hyprland."
  else
    ok "Found $cmd"
  fi
done
command -v grim >/dev/null 2>&1 && ok "Found grim (minimized window hover thumbnails enabled)" || warn "grim not found (minimized window previews will use icon fallback)"

# 2. Install helper scripts
info "Installing window lifecycle & Aero Snap helpers to ~/.local/bin..."
mkdir -p "$HOME/.local/bin"
for script in "$REPO_DIR"/bin/varx-*; do
  name="$(basename "$script")"
  backup_if_exists "$HOME/.local/bin/$name"
  install -m 0755 "$script" "$HOME/.local/bin/$name"
  ok "Installed ~/.local/bin/$name"
done

# 3. Install Hyprland Lua overrides
info "Installing Hyprland configuration to ~/.config/hypr..."
mkdir -p "$HOME/.config/hypr"
for f in hyprland.lua looknfeel.lua bindings.lua input.lua; do
  backup_if_exists "$HOME/.config/hypr/$f"
  cp "$REPO_DIR/config/hypr/$f" "$HOME/.config/hypr/$f"
  ok "Installed ~/.config/hypr/$f"
done

# 4. Install Omarchy shell full-bar plugin (varx.taskbar) & Winmarchy Halo theme
info "Installing varx.taskbar Omarchy shell plugin..."
mkdir -p "$HOME/.config/omarchy/plugins" "$HOME/.config/omarchy/themes"
backup_if_exists "$HOME/.config/omarchy/plugins/varx.taskbar"
rm -rf "$HOME/.config/omarchy/plugins/varx.taskbar"
cp -r "$REPO_DIR/config/omarchy/plugins/varx.taskbar" "$HOME/.config/omarchy/plugins/varx.taskbar"
ok "Installed ~/.config/omarchy/plugins/varx.taskbar"

if [[ -d "$REPO_DIR/config/omarchy/themes" ]]; then
  for theme_dir in "$REPO_DIR"/config/omarchy/themes/*; do
    [[ -d "$theme_dir" ]] || continue
    tname="$(basename "$theme_dir")"
    backup_if_exists "$HOME/.config/omarchy/themes/$tname"
    rm -rf "$HOME/.config/omarchy/themes/$tname"
    cp -r "$theme_dir" "$HOME/.config/omarchy/themes/$tname"
    ok "Installed Omarchy theme: $tname"
  done
fi

# 5. Install Win11-Fluent Hyprcursor + Xcursor theme
info "Installing Win11-Fluent cursor theme..."
mkdir -p "$HOME/.local/share/icons/default"
rm -rf "$HOME/.local/share/icons/Win11-Fluent"
cp -r "$REPO_DIR/icons/Win11-Fluent" "$HOME/.local/share/icons/Win11-Fluent"
cat > "$HOME/.local/share/icons/default/index.theme" <<'EOF'
[Icon Theme]
Inherits=Win11-Fluent
EOF
ok "Installed ~/.local/share/icons/Win11-Fluent"

# 6. Configure GTK3 / GTK4 (hide redundant CSD buttons + set Win11-Fluent cursor)
info "Configuring GTK3 & GTK4 (hiding redundant in-app window buttons)..."
for ver in gtk-3.0 gtk-4.0; do
  target="$HOME/.config/$ver/settings.ini"
  mkdir -p "$HOME/.config/$ver"
  backup_if_exists "$target"
  if [[ -f "$target" ]]; then
    if grep -q '^gtk-decoration-layout=' "$target"; then
      sed -i 's/^gtk-decoration-layout=.*/gtk-decoration-layout=:/' "$target"
    else
      printf '\ngtk-decoration-layout=:\n' >> "$target"
    fi
    if grep -q '^gtk-cursor-theme-name=' "$target"; then
      sed -i 's/^gtk-cursor-theme-name=.*/gtk-cursor-theme-name=Win11-Fluent/' "$target"
    else
      printf 'gtk-cursor-theme-name=Win11-Fluent\n' >> "$target"
    fi
  else
    cp "$REPO_DIR/config/$ver/settings.ini" "$target"
  fi
  ok "Updated $target"
done

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.wm.preferences button-layout ':' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-theme 'Win11-Fluent' 2>/dev/null || true
  gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true
  ok "Applied GNOME/Wayland gsettings (CSD-free button-layout + Win11-Fluent cursor)"
fi

# 7. Configure Firefox profile(s) to hide redundant CSD titlebar buttons
info "Configuring Firefox profile(s) for clean borderless tabs..."
ff_count=0
for ff_base in "$HOME/.config/mozilla/firefox" "$HOME/.mozilla/firefox"; do
  [[ -d "$ff_base" ]] || continue
  for prof in "$ff_base"/*.default*; do
    [[ -d "$prof" ]] || continue
    mkdir -p "$prof/chrome"
    backup_if_exists "$prof/user.js"
    backup_if_exists "$prof/chrome/userChrome.css"
    if [[ -f "$prof/user.js" ]]; then
      grep -q 'toolkit.legacyUserProfileCustomizations.stylesheets' "$prof/user.js" || \
        cat "$REPO_DIR/config/firefox/user.js" >> "$prof/user.js"
    else
      cp "$REPO_DIR/config/firefox/user.js" "$prof/user.js"
    fi
    cp "$REPO_DIR/config/firefox/userChrome.css" "$prof/chrome/userChrome.css"
    ok "Configured Firefox profile: $(basename "$prof")"
    ff_count=$((ff_count + 1))
  done
done
[[ $ff_count -eq 0 ]] && warn "No Firefox profile detected yet (skipped Firefox userChrome.css)"

# 8. Activate in Omarchy & reload Hyprland + Shell
info "Activating Winmarchy in Omarchy..."
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin validate "$HOME/.config/omarchy/plugins/varx.taskbar" && ok "Plugin validated"
  omarchy dock visibility off >/dev/null 2>&1 || true
  omarchy bar use varx.taskbar >/dev/null 2>&1 || true
  omarchy theme set winmarchy-halo >/dev/null 2>&1 || true
  ok "Disabled stock dock, activated varx.taskbar & applied Winmarchy Halo theme"
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl setcursor Win11-Fluent 24 >/dev/null 2>&1 || true
  hyprctl reload >/dev/null 2>&1 || true
  ok "Reloaded Hyprland & applied Win11-Fluent cursor"
fi

if command -v omarchy >/dev/null 2>&1; then
  info "Restarting Omarchy shell..."
  omarchy restart shell >/dev/null 2>&1 || true
  ok "Shell restarted"
fi

printf "\n${GREEN}${BOLD}Winmarchy installed successfully!${RESET}\n"
printf "Tip: Right-click the taskbar or empty wallpaper for instant presets (Zen / Win 11 / Liquid / Clear).\n"
printf "Restart Firefox once if it was already open to hide its titlebar buttons.\n\n"
