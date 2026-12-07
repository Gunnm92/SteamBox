#!/bin/bash
# Entrée « Bureau Plasma » de Moonshine (02/12). plasmashell exige KWin, et
# le compositeur de Moonshine n'en est pas un : un KWin imbriqué (backend
# wayland, fenêtre à la résolution du client) tourne dans la session
# Moonshine, et plasmashell sur lui (moonshine-desktop-session.sh), avec le
# shell à part org.steambox.stream pour ne pas se marcher dessus avec le
# Plasma de Selkies.
#
# Lancé dans le bac à sable de Moonshine : XDG_RUNTIME_DIR et
# /tmp/.X11-unix lui sont propres (pas de conflit de socket avec le bureau
# navigateur).
#
# Bus de session privé (07/12, dbus-run-session) et non bus-moonshine
# (svc-moonshine) : un service activé par un bus lancé HORS du bac à sable
# démarre hors du bac à sable, sans le runtime privé ni le KWin imbriqué.
# kactivitymanagerd y mourait (Qt sans affichage, SIGABRT) et plasmashell
# abandonnait (« kactivitymanagerd is not running ») : écran noir. Lancé
# ici, le dbus-daemon active ses services dans la session, avec
# l'environnement que moonshine-desktop-session.sh lui transmet
# (dbus-update-activation-environment), et meurt avec le bac à sable :
# rien ne survit à la fermeture de la session. Il reste distinct du bus du
# bureau navigateur (plasmashell est unique par bus).
set -uo pipefail

WIDTH="${MOONSHINE_CLIENT_WIDTH:-1920}"
HEIGHT="${MOONSHINE_CLIENT_HEIGHT:-1080}"

# WAYLAND_DISPLAY (compositeur de Moonshine) reste : KWin s'y affiche en
# client. DISPLAY retiré : KWin ferait de même avec le Xwayland de
# Moonshine ; il lance le sien (kwin-launch.py, --xwayland).
# KWIN_*_NO_PERMISSION_CHECKS : personne pour répondre aux demandes.
exec env -u DISPLAY \
    XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland \
    KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 \
    dbus-run-session -- /usr/local/bin/scripts/kwin-launch.py --xwayland --socket wayland-plasma \
    --width "${WIDTH}" --height "${HEIGHT}" \
    --no-lockscreen --exit-with-session /usr/local/bin/scripts/moonshine-desktop-session.sh
