#!/bin/bash
# Config Moonshine par défaut (02/12), posée seulement si absente (persistée
# sur /config, modifiable depuis le panneau de Moonshine, port 47990). Écrite
# même avec STREAM_SERVER=sunshine : rien d'autre ne la lit.
set -e

CONF_DIR="/config/.config/moonshine"
CONF="${CONF_DIR}/config.toml"
mkdir -p "${CONF_DIR}"

if [ ! -f "${CONF}" ]; then
    # name : nom vu dans Moonlight (nom d'hôte du conteneur, SteamBox).
    # inhibit_sleep = false : pas de logind dans le conteneur.
    # [ui] allowed_networks : par défaut le panneau ne s'ouvre que depuis
    #   l'hôte lui-même ; les réseaux privés (LAN, WireGuard) en plus.
    # rate_control = "cbr" : réglage de l'essai moonshine-test (01/12).
    # dualsense = "usbip" : vraie DualSense USB par vhci-hcd (haptiques HD,
    #   haut-parleur), repli uhid si vhci-hcd n'est pas monté en écriture.
    # Steam : -steamos3 et steam_integration (Moonshine monte son
    #   steamos-session-select dans le bac à sable : « Basculer vers le
    #   bureau » ferme Steam). Mode Gamescope : moonshine-gamescope lance
    #   Steam à la résolution et à la fréquence du client.
    # application_scanner : jeux Steam installés listés dans Moonlight.
    cat > "${CONF}" <<EOF
name = "$(hostname 2>/dev/null || echo SteamBox)"
inhibit_sleep = false

[ui]
allowed_networks = ["127.0.0.1/32", "::1/128", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]

[stream.video]
rate_control = "cbr"

[stream.control.gamepad]
dualsense = "usbip"

[[application]]
title = "Steam Big Picture"
command = ["/usr/bin/steam", "-steamos3", "steam://open/bigpicture"]
boxart = "/usr/share/steambox/sunshine/steam-bigpicture.png"
steam_integration = true

[[application]]
title = "Mode SteamOS (Gamescope)"
command = ["/usr/bin/moonshine-gamescope", "--", "/usr/bin/steam", "-steamos3", "-gamepadui"]
boxart = "/usr/share/steambox/sunshine/steam-gamescope.png"
steam_integration = true

[[application_scanner]]
type = "steam"
library = "\$HOME/.local/share/Steam"
command = ["/usr/bin/steam", "-steamos3", "-bigpicture", "steam://rungameid/{game_id}"]
EOF
    echo "[init_moonshine] config par défaut écrite : ${CONF}"
fi

chown -R arcade:"$(id -g arcade)" "${CONF_DIR}"
