#!/bin/bash
# Session du KWin imbriqué de l'entrée « Bureau Plasma » de Moonshine
# (moonshine-desktop.sh, --exit-with-session) : lance plasmashell (panneau,
# menu, fond) sur ce KWin. Fermer plasmashell ferme KWin, puis la session
# Moonlight. Jusqu'au 07/12 : sunshine-desktop.sh, qui servait aussi le KWin
# de streaming de Sunshine (bus-stream, fichier PID pour ses reconnexions).
#
# Dans le bac à sable de Moonshine : dossier runtime privé, bus de session
# privé (dbus-run-session de moonshine-desktop.sh), WAYLAND_DISPLAY et
# DISPLAY fournis par KWin.
set -uo pipefail

export XDG_CURRENT_DESKTOP=KDE QT_QPA_PLATFORM=wayland

# Les services que le bus active (kactivitymanagerd, sans lequel plasmashell
# n'affiche rien, kded6…) ont besoin de l'affichage du KWin imbriqué, que
# KWin ne publie pas lui-même (07/12).
dbus-update-activation-environment --all \
    || echo "[moonshine-desktop-session] environnement non transmis au bus de session" >&2

# Configuration à part (24/11) : le bureau navigateur fait tourner un autre
# plasmashell avec le même HOME, et deux instances qui réécrivent le même
# plasma-org.kde.plasma.desktop-appletsrc se marchent dessus (panneaux,
# disposition par écran). Seul plasmashell est séparé, par un paquet de shell
# copié sous un autre identifiant (org.steambox.stream → fichier
# plasma-org.steambox.stream-appletsrc) : les applis lancées depuis ce bureau
# gardent le ~/.config commun (pas de XDG_CONFIG_HOME à part, qu'elles
# hériteraient). Copie refaite si celle du système a changé (mise à jour de
# Plasma).
SRC=/usr/share/plasma/shells/org.kde.plasma.desktop
SHELL_DIR="${HOME}/.local/share/plasma/shells/org.steambox.stream"
SRC_SUM=$(sha256sum "${SRC}/metadata.json" 2>/dev/null | cut -d' ' -f1)
if [ ! -e "${SHELL_DIR}/metadata.json" ] || [ "$(cat "${SHELL_DIR}/.steambox-src" 2>/dev/null)" != "${SRC_SUM}" ]; then
    rm -rf "${SHELL_DIR}"
    mkdir -p "$(dirname "${SHELL_DIR}")"
    cp -R "${SRC}" "${SHELL_DIR}"
    printf '%s' "${SRC_SUM}" > "${SHELL_DIR}/.steambox-src"
    python3 -I -c 'import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["KPlugin"]["Id"] = "org.steambox.stream"
json.dump(d, open(p, "w"), indent=4)' "${SHELL_DIR}/metadata.json"
fi
mkdir -p "${HOME}/.config" "${HOME}/.local/share"
cd "${HOME}" || exit 1

# Panneau (28/11) : le paquet Plasma de l'image n'a pas de layout.js, donc un
# fichier de configuration neuf ne reçoit que le conteneur bureau (fond
# d'écran, sans barre). Une seule fois, on reprend la disposition du bureau
# navigateur si la nôtre n'a pas de panneau.
STREAM_RC="${HOME}/.config/plasma-org.steambox.stream-appletsrc"
BROWSER_RC="${HOME}/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [ -f "${BROWSER_RC}" ] && ! grep -q "plugin=org.kde.panel" "${STREAM_RC}" 2>/dev/null; then
    cp "${BROWSER_RC}" "${STREAM_RC}"
fi

exec plasmashell --shell-plugin org.steambox.stream
