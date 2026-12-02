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
    # - Steam Big Picture : Wine sans pilote Wayland, comme
    #   steam-bigpicture-launch.sh (Steam, client X11, ne voit pas les jeux
    #   Wine ouverts en Wayland natif).
    # - Mode SteamOS : moonshine-gamescope (résolution et fréquence du
    #   client), -e pour l'intégration Steam de gamescope.
    # - EmulationStation : lancé tel quel (le bac à sable voit / et le home).
    # env PIPEWIRE_REMOTE + SDL_AUDIO_DRIVER (02/12) : sans gestionnaire
    #   systemd utilisateur (cgroup du conteneur en lecture seule), Moonshine
    #   ne donne pas aux applis de dossier runtime privé : elles voient le
    #   pipewire-0 du bureau Selkies, et SDL3 (PipeWire avant PulseAudio)
    #   y envoyait le son (Longshot : son vers « selkies », rien dans
    #   Moonlight). Socket PipeWire inexistant + SDL sur PulseAudio : tout
    #   passe par le serveur Pulse de Moonshine. À retirer quand moonshine-ds
    #   fera un runtime privé sans gestionnaire systemd.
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
env = { PIPEWIRE_REMOTE = "moonshine-sans-pipewire", SDL_AUDIO_DRIVER = "pulseaudio" }

[[application]]
title = "Steam Big Picture"
command = ["/usr/local/bin/steam", "-gamepadui"]
boxart = "/usr/share/steambox/sunshine/steam-bigpicture.png"
steam_integration = true
env = { WINEDLLOVERRIDES = "winewayland.drv=d", PIPEWIRE_REMOTE = "moonshine-sans-pipewire", SDL_AUDIO_DRIVER = "pulseaudio" }

[[application]]
title = "Mode SteamOS (Gamescope)"
command = ["/usr/bin/moonshine-gamescope", "-e", "--", "/usr/local/bin/steam", "-gamepadui"]
boxart = "/usr/share/steambox/sunshine/steam-gamescope.png"
steam_integration = true
env = { PIPEWIRE_REMOTE = "moonshine-sans-pipewire", SDL_AUDIO_DRIVER = "pulseaudio" }

[[application]]
title = "EmulationStation"
command = ["/opt/batocera-es/emulationstation"]
boxart = "/usr/share/steambox/sunshine/emulationstation.png"
env = { PIPEWIRE_REMOTE = "moonshine-sans-pipewire", SDL_AUDIO_DRIVER = "pulseaudio" }

[[application_scanner]]
type = "steam"
library = "\$HOME/.local/share/Steam"
command = ["/usr/local/bin/steam", "-gamepadui", "steam://rungameid/{game_id}"]
env = { WINEDLLOVERRIDES = "winewayland.drv=d", PIPEWIRE_REMOTE = "moonshine-sans-pipewire", SDL_AUDIO_DRIVER = "pulseaudio" }
EOF
    echo "[init_moonshine] config par défaut écrite : ${CONF}"
fi

chown -R arcade:"$(id -g arcade)" "${CONF_DIR}"
