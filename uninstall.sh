#!/usr/bin/env bash
# Winmarchy Uninstaller — cleanly restores stock Omarchy bar, dock, and CSD defaults
set -euo pipefail

CYAN='\033[1;36m'
GREEN='\033[1;32m'
BOLD='\033[1m'
RESET='\033[0m'

info() { printf "${CYAN}==>${RESET} ${BOLD}%s${RESET}\n" "$1"; }
ok()   { printf "${GREEN}  ✓${RESET} %s\n" "$1"; }

info "Restoring Omarchy stock bar & dock..."
if command -v omarchy >/dev/null 2>&1; then
  omarchy bar use omarchy.bar >/dev/null 2>&1 || true
  omarchy dock visibility on >/dev/null 2>&1 || true
  ok "Switched back to omarchy.bar and re-enabled dock"
fi

info "Removing Winmarchy plugin and helper scripts..."
rm -rf "$HOME/.config/omarchy/plugins/varx.taskbar"
rm -f "$HOME/.local/bin/varx-window-snap" \
      "$HOME/.local/bin/varx-window-minimize" \
      "$HOME/.local/bin/varx-show-desktop" \
      "$HOME/.local/bin/varx-mini-doubletap"
rm -rf /tmp/varx-previews /tmp/varx-win-geometry.json /tmp/varx-show-desktop.json /tmp/varx-mini-doubletap.json
ok "Removed plugin and helpers"

if command -v gsettings >/dev/null 2>&1; then
  gsettings reset org.gnome.desktop.wm.preferences button-layout 2>/dev/null || true
  gsettings reset org.gnome.desktop.interface cursor-theme 2>/dev/null || true
  ok "Reset GNOME/GTK gsettings"
fi

LATEST_BACKUP="$(ls -dt "$HOME/.config/winmarchy-backups"/* 2>/dev/null | head -n 1 || true)"
if [[ -n "$LATEST_BACKUP" ]]; then
  printf "\nYour pre-install Hyprland/GTK/Firefox backups are preserved at:\n  %s\n" "$LATEST_BACKUP"
  printf "Copy any backed-up files back to ~/.config/ if you want your previous Hyprland overrides restored.\n"
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload >/dev/null 2>&1 || true
fi
if command -v omarchy >/dev/null 2>&1; then
  omarchy restart shell >/dev/null 2>&1 || true
fi

printf "\n${GREEN}${BOLD}Winmarchy uninstalled.${RESET}\n"
