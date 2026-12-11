#!/bin/bash
# Config Moonshine par défaut (02/12), posée seulement si absente (persistée
# sur /config, modifiable depuis le panneau de Moonshine, port 47990), puis
# disposition du clavier. Moonshine est le seul serveur de
# streaming depuis le 07/12 (Sunshine retiré).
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
    # Applis (02/12, reprises de l'ancienne config Sunshine) : Moonshine
    #   ouvre chaque session à la résolution du client. Steam par le wrapper
    #   /usr/local/bin/steam de l'image (-steamos3 -steamdeck, vibrations PS5).
    #   Jaquettes : /usr/share/steambox/moonshine.
    #   steam_integration : Moonshine monte son steamos-session-select dans le
    #   bac à sable (« Basculer vers le bureau » ferme Steam).
    # - Bureau Plasma : KWin imbriqué + plasmashell (moonshine-desktop.sh).
    # - Steam Big Picture : jeux Proton en Wayland natif
    #   (PROTON_ENABLE_WAYLAND=1, 07/12) : ferriscope donne à leur fenêtre
    #   l'app id Steam, et la couche WSI de moonshine-ds ds5.6 garde leurs
    #   couleurs et le HDR.
    # - Mode SteamOS : moonshine-gamescope (résolution et fréquence du
    #   client), -e pour l'intégration Steam de gamescope.
    # - EmulationStation : lancé tel quel (le bac à sable voit / et le home).
    # moonshine-app.sh (07/12) : bus de session privé dans le bac à sable
    #   (dbus-run-session) au lieu de bus-moonshine, dont les services
    #   démarraient hors du bac à sable et survivaient à la session. Dans
    #   gamescope pour le Mode SteamOS ; le Bureau Plasma a le sien.
    # stdout/stderr (07/12) : sortie de chaque appli dans
    #   ~/.cache/moonshine/<appli>.log (sinon perdue : /dev/null par défaut).
    # Son des applis (04/12) : moonshine-ds ds5.3 leur donne un dossier
    #   runtime privé même sans gestionnaire systemd ; le contournement
    #   PIPEWIRE_REMOTE + SDL_AUDIO_DRIVER (02/12) n'est plus nécessaire.
    # launch_timeout_secs = 0 (11/12) : Moonshine attendait 2 s après chaque
    #   lancement avant de laisser le client se connecter, donc avant de créer
    #   la manette, que /usr/local/bin/steam attend (TASK-005).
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
stdout = "append:/home/arcade/.cache/moonshine/bureau-plasma.log"
stderr = "append:/home/arcade/.cache/moonshine/bureau-plasma.log"
boxart = "/usr/share/steambox/moonshine/desktop-plasma.png"

[[application]]
title = "Steam Big Picture"
command = ["/usr/local/bin/scripts/moonshine-app.sh", "/usr/local/bin/steam", "-gamepadui"]
launch_timeout_secs = 0
stdout = "append:/home/arcade/.cache/moonshine/steam-big-picture.log"
stderr = "append:/home/arcade/.cache/moonshine/steam-big-picture.log"
boxart = "/usr/share/steambox/moonshine/steam-bigpicture.png"
steam_integration = true
env = { PROTON_ENABLE_WAYLAND = "1" }

[[application]]
title = "Mode SteamOS (Gamescope)"
command = ["/usr/bin/moonshine-gamescope", "-e", "--", "/usr/local/bin/scripts/moonshine-app.sh", "/usr/local/bin/steam", "-gamepadui"]
launch_timeout_secs = 0
stdout = "append:/home/arcade/.cache/moonshine/mode-steamos.log"
stderr = "append:/home/arcade/.cache/moonshine/mode-steamos.log"
boxart = "/usr/share/steambox/moonshine/steam-gamescope.png"
steam_integration = true

[[application]]
title = "EmulationStation"
command = ["/usr/local/bin/scripts/moonshine-app.sh", "/opt/batocera-es/emulationstation"]
stdout = "append:/home/arcade/.cache/moonshine/emulationstation.log"
stderr = "append:/home/arcade/.cache/moonshine/emulationstation.log"
boxart = "/usr/share/steambox/moonshine/emulationstation.png"

[[application_scanner]]
type = "steam"
library = "\$HOME/.local/share/Steam"
command = ["/usr/local/bin/scripts/moonshine-app.sh", "/usr/local/bin/steam", "-gamepadui", "steam://rungameid/{game_id}"]
launch_timeout_secs = 0
stdout = "append:/home/arcade/.cache/moonshine/steam-jeu.log"
stderr = "append:/home/arcade/.cache/moonshine/steam-jeu.log"
env = { PROTON_ENABLE_WAYLAND = "1" }
EOF
    echo "[init_moonshine] config par défaut écrite : ${CONF}"
fi

# Clavier (07/12) : KEYBOARD_LAYOUT/VARIANT (environnement du conteneur),
# disposition du compositeur de Moonshine pour les touches de Moonlight
# (ex. fr + mac pour un AZERTY Mac). Ajouté une fois, si la variable est
# donnée et que la config n'a pas encore de clavier : un réglage fait depuis
# le panneau reste tel quel. Sans cela, Moonshine prend la disposition de
# l'hôte par systemd-localed, absent du conteneur : « us ».
if [ -n "${KEYBOARD_LAYOUT:-}" ] && ! grep -q '^\[compositor\.keyboard\]' "${CONF}"; then
    printf '\n[compositor.keyboard]\nlayout = "%s"\nvariant = "%s"\n' \
        "${KEYBOARD_LAYOUT}" "${KEYBOARD_VARIANT:-}" >> "${CONF}"
    echo "[init_moonshine] clavier : ${KEYBOARD_LAYOUT}${KEYBOARD_VARIANT:+ (${KEYBOARD_VARIANT})}"
fi

# Journaux des applis : dossier créé (Moonshine l'ouvre lui-même, hors bac à
# sable) ; un journal de plus de 5 Mo passe en .old au démarrage.
LOG_DIR=/home/arcade/.cache/moonshine
install -d -o arcade -g "$(id -g arcade)" "${LOG_DIR}"
find "${LOG_DIR}" -maxdepth 1 -name '*.log' -size +5M -exec mv -f {} {}.old \;

chown -R arcade:"$(id -g arcade)" "${CONF_DIR}"
