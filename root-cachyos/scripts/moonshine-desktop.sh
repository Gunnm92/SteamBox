#!/bin/bash
# Entrée « Bureau Plasma » de Moonshine (02/12), équivalent de l'entrée
# Sunshine (sunshine-desktop.sh sur le KWin de streaming). plasmashell exige
# KWin, et le compositeur de Moonshine n'en est pas un : un KWin imbriqué
# (backend wayland, fenêtre à la résolution du client) tourne dans la
# session Moonshine, et plasmashell sur lui, avec le shell à part
# org.steambox.stream (sunshine-desktop.sh, STEAMBOX_DESKTOP_NESTED=1) pour ne pas se marcher
# dessus avec le Plasma de Selkies.
#
# Lancé dans le bac à sable de Moonshine : XDG_RUNTIME_DIR et
# /tmp/.X11-unix lui sont propres (pas de conflit de socket avec le bureau
# navigateur), bus de session = bus-moonshine (svc-moonshine), distinct du
# bus du bureau navigateur (plasmashell est unique par bus).
set -uo pipefail

WIDTH="${MOONSHINE_CLIENT_WIDTH:-1920}"
HEIGHT="${MOONSHINE_CLIENT_HEIGHT:-1080}"

# WAYLAND_DISPLAY (compositeur de Moonshine) reste : KWin s'y affiche en
# client. DISPLAY retiré : KWin ferait de même avec le Xwayland de
# Moonshine ; il lance le sien (kwin-launch.py, --xwayland).
# KWIN_*_NO_PERMISSION_CHECKS : personne pour répondre aux demandes.
exec env -u DISPLAY \
    XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland STEAMBOX_DESKTOP_NESTED=1 \
    KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 \
    /usr/local/bin/scripts/kwin-launch.py --xwayland --socket wayland-plasma \
    --width "${WIDTH}" --height "${HEIGHT}" \
    --no-lockscreen --exit-with-session /usr/local/bin/scripts/sunshine-desktop.sh
