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
    # Applis (02/12) : celles de Sunshine (init_sunshine.sh), dans le même
    #   ordre, sans les scripts du KWin de streaming (set-resolution.sh,
    #   stream-exec.sh) : Moonshine ouvre chaque session à la résolution du
    #   client. Steam par le wrapper /usr/local/bin/steam de l'image
    #   (-steamos3 -steamdeck, vibrations PS5), comme sous Sunshine.
    #   steam_integration : Moonshine monte son steamos-session-select dans le
    #   bac à sable (« Basculer vers le bureau » ferme Steam).
    # - Bureau Plasma : KWin imbriqué + plasmashell (moonshine-desktop.sh).
    # - Steam Big Picture : jeux Proton en Wayland natif
    #   (PROTON_ENABLE_WAYLAND=1, 07/12) : ferriscope donne à leur fenêtre
    #   l'app id Steam, et la couche WSI de moonshine-ds ds5.6 garde leurs
    #   couleurs et le HDR. Avant : Wine forcé en X11 (winewayland.drv=d).
    # - Mode SteamOS : moonshine-gamescope (résolution et fréquence du
    #   client), -e pour l'intégration Steam de gamescope.
    # - EmulationStation : lancé tel quel (le bac à sable voit / et le home).
    # Son des applis (04/12) : moonshine-ds ds5.3 leur donne un dossier
    #   runtime privé même sans gestionnaire systemd ; le contournement
    #   PIPEWIRE_REMOTE + SDL_AUDIO_DRIVER (02/12) n'est plus nécessaire.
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
title = "Bureau Plasma"
command = ["/usr/local/bin/scripts/moonshine-desktop.sh"]
boxart = "/usr/share/steambox/sunshine/desktop-plasma.png"

[[application]]
title = "Steam Big Picture"
command = ["/usr/local/bin/steam", "-gamepadui"]
boxart = "/usr/share/steambox/sunshine/steam-bigpicture.png"
steam_integration = true
env = { PROTON_ENABLE_WAYLAND = "1" }

[[application]]
title = "Mode SteamOS (Gamescope)"
command = ["/usr/bin/moonshine-gamescope", "-e", "--", "/usr/local/bin/steam", "-gamepadui"]
boxart = "/usr/share/steambox/sunshine/steam-gamescope.png"
steam_integration = true

[[application]]
title = "EmulationStation"
command = ["/opt/batocera-es/emulationstation"]
boxart = "/usr/share/steambox/sunshine/emulationstation.png"

[[application_scanner]]
type = "steam"
library = "\$HOME/.local/share/Steam"
command = ["/usr/local/bin/steam", "-gamepadui", "steam://rungameid/{game_id}"]
env = { PROTON_ENABLE_WAYLAND = "1" }
EOF
    echo "[init_moonshine] config par défaut écrite : ${CONF}"
fi

# Migration (07/12) : une config d'avant forçait Wine en X11 pour Steam Big
# Picture et les jeux Steam. Seule la ligne d'origine est remplacée : un env
# modifié depuis le panneau reste tel quel. Copie gardée à côté.
OLD_ENV='env = { WINEDLLOVERRIDES = "winewayland.drv=d" }'
NEW_ENV='env = { PROTON_ENABLE_WAYLAND = "1" }'
if grep -qxF "${OLD_ENV}" "${CONF}"; then
    cp -p "${CONF}" "${CONF}.avant-wayland"
    sed -i "s|^${OLD_ENV}\$|${NEW_ENV}|" "${CONF}"
    echo "[init_moonshine] Wine en Wayland natif pour Steam (copie : ${CONF}.avant-wayland)"
fi

chown -R arcade:"$(id -g arcade)" "${CONF_DIR}"
