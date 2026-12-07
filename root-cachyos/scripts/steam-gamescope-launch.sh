#!/bin/bash
# Raccourci « Steam » du bureau Plasma (Selkies) : Steam (gamepadui) niché
# dans gamescope, en fenêtre plein écran sur le bureau. Décision utilisateur
# du 29/08 : Steam en Big Picture pour les jeux PC ; les jeux rétro/arcade
# passent par Batocera EmulationStation. Les sessions Moonlight ne passent
# plus par ici depuis le retrait de Sunshine (07/12) : Moonshine lance Steam
# et moonshine-gamescope lui-même (init_moonshine.sh).
set -e

# --backend sdl explicite : "auto" bascule sur le backend "headless" (aucun
# affichage) dans ce conteneur (audit 29/08) ; --backend sdl passe par le
# driver SDL wayland (SDL_VIDEODRIVER=wayland,x11). -e : intégration
# Steam-gamescope (statistiques de perf, contrôle de la résolution depuis
# Steam). --force-grab-cursor --immediate-flips (05/09) : curseur gardé dans
# la fenêtre gamescope, latence de présentation réduite.
#
# Définition et fréquence : 2560x1440@120 par défaut (plein écran -f :
# gamescope met l'image à l'échelle de la fenêtre), réglables par
# STEAM_GAMESCOPE_WIDTH/HEIGHT/FPS. Jusqu'au 07/12, l'entrée « Mode SteamOS »
# de Sunshine passait aussi par ici avec SUNSHINE_CLIENT_* (la résolution du
# client Moonlight).
WIDTH="${STEAM_GAMESCOPE_WIDTH:-2560}"
HEIGHT="${STEAM_GAMESCOPE_HEIGHT:-1440}"
FPS="${STEAM_GAMESCOPE_FPS:-120}"

# Applis Qt (Lichii, Eden, PCSX2, RPCS3, DuckStation…) en X11 dans gamescope
# (15/11) : l'image exporte QT_QPA_PLATFORM=wayland, mais gamescope ne donne
# pas de WAYLAND_DISPLAY à ses clients. Qt retombait alors sur wayland-0 (le
# bureau), hors de gamescope : la surface Vulkan échouait (Lichii :
# « Failed to initialize Wayland surface », VK_ERROR_INITIALIZATION_FAILED)
# et le jeu se fermait aussitôt. En xcb, elles s'affichent dans le Xwayland
# de gamescope (DISPLAY fourni par gamescope). Sans effet sur gamescope
# lui-même (SDL) ni sur Steam.
export QT_QPA_PLATFORM=xcb

# XDG_RUNTIME_DIR distinct pour la session gamescope (21/11), comme une
# session de jeu Bazzite/SteamOS où aucun bureau ne tourne derrière gamescope.
# Ici le bureau navigateur (Selkies wayland-1, Plasma sur le premier libre)
# reste actif : tout client Wayland lancé dans
# gamescope sans WAYLAND_DISPLAY retombait sur wayland-0 et s'affichait sur le
# bureau. Wine 11 (winewayland) y créait sa fenêtre, la couche Vulkan de
# gamescope refusait la surface (« Failed to get Wayland objects ») et le jeu
# plantait à la création de la swapchain (Tetris Effect Connected, .wsquashfs).
# Le dossier de session ne reprend que bus, D-Bus, PipeWire, Pulse, dconf,
# at-spi et doc (liens), jamais wayland-* : les clients basculent en X11,
# dans le Xwayland de gamescope. gamescope lui-même atteint son compositeur
# par un chemin absolu (accepté par libwayland) ; ses sockets gamescope-0 et
# limiteurs sont créés dans le dossier de session.
RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
SESSION_RUNTIME="${RUNTIME}/gamescope-session"
mkdir -p "${SESSION_RUNTIME}"
chmod 0700 "${SESSION_RUNTIME}"
for entry in bus dbus-1 pipewire-0 pipewire-0-manager pulse dconf at-spi doc; do
    ln -sfn "${RUNTIME}/${entry}" "${SESSION_RUNTIME}/${entry}"
done
# Sans WAYLAND_DISPLAY : celui du bureau Plasma, publié par desktop-session.sh
# (son nom n'est pas fixe : premier libre choisi par le wrapper KWin).
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    WAYLAND_DISPLAY=$(sed -n 's/^WAYLAND_DISPLAY=//p' "${RUNTIME}/steambox-desktop-session.env" 2>/dev/null)
fi
case "${WAYLAND_DISPLAY:-wayland-0}" in
    /*) ;;
    *) export WAYLAND_DISPLAY="${RUNTIME}/${WAYLAND_DISPLAY:-wayland-0}" ;;
esac
# Forcés (24/11) : bus du bureau Plasma, et XDG_CURRENT_DESKTOP=KDE (portails
# KDE), quel que soit l'environnement d'où le raccourci est lancé.
export DBUS_SESSION_BUS_ADDRESS="unix:path=${RUNTIME}/bus"
export XDG_CURRENT_DESKTOP=KDE

export XDG_RUNTIME_DIR="${SESSION_RUNTIME}"

exec gamescope --force-grab-cursor --backend sdl -W "${WIDTH}" -H "${HEIGHT}" -r "${FPS}" -f -e -C 0 --immediate-flips -- /usr/local/bin/steam -gamepadui
