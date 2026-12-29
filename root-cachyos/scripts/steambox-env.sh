#!/bin/bash
# Variables d'installation de SteamBox (25/09), à sourcer — le SEUL endroit
# où les scripts lisent ce qui dépend de l'installation (chemins de la
# ludothèque, clavier, langue, GPU). Valeurs fournies par l'environnement du
# conteneur (env_file du profil, voir profiles/), valeurs par défaut
# génériques sinon. Les services s6 les reçoivent via with-contenv.
# shellcheck disable=SC2034  # variables lues par les scripts qui sourcent

# Ludothèque : GAMES_DIR/{roms,bios,saves,themes} par défaut (arborescence
# Batocera). Chaque dossier peut être placé ailleurs individuellement —
# GAMES_ROMS_DIR existait déjà avant ce fichier, gardé tel quel.
GAMES_DIR="${GAMES_DIR:-/config/games}"
ROMS_DIR="${GAMES_ROMS_DIR:-${GAMES_DIR}/roms}"
BIOS_DIR="${GAMES_BIOS_DIR:-${GAMES_DIR}/bios}"
SAVES_DIR="${GAMES_SAVES_DIR:-${GAMES_DIR}/saves}"
THEMES_DIR="${GAMES_THEMES_DIR:-${GAMES_DIR}/themes}"

# Clavier (XKB) des sessions Moonlight seulement : [compositor.keyboard] de
# Moonshine, écrit une fois par init_moonshine.sh (07/12 ; XKB_DEFAULT_* du
# KWin de streaming de Sunshine avant). Le bureau Plasma de Selkies n'a pas
# de disposition imposée : le navigateur lui envoie déjà les caractères
# tapés. Ex. fr + mac pour un AZERTY Mac, us + vide pour un QWERTY.
KEYBOARD_LAYOUT="${KEYBOARD_LAYOUT:-us}"
KEYBOARD_VARIANT="${KEYBOARD_VARIANT:-}"

# Langue : variable standard LANG du conteneur (ex. fr_FR.UTF-8, avec
# LANGUAGE=fr_FR:fr), lue telle quelle par le bureau et les applis ;
# STEAMBOX_LANG = même valeur sans l'encodage, pour EmulationStation
# (system.language). Locales compilées dans l'image : en_US et
# celles d'EXTRA_LOCALES (Dockerfile).
STEAMBOX_LANG="${LANG:-en_US.UTF-8}"
STEAMBOX_LANG="${STEAMBOX_LANG%%.*}"
if [[ "${STEAMBOX_LANG}" == "C" || "${STEAMBOX_LANG}" == "POSIX" ]]; then
    STEAMBOX_LANG=en_US
fi

# GPU : nvidia | amd | intel, "auto" = détection (voir gpu_vendor). NVIDIA
# demande aussi LIBVA_DRIVER_NAME=nvidia dans l'environnement (VA-API via
# nvidia-vaapi-driver) ; AMD : libva trouve seule radeonsi. Intel : détecté,
# mais plus de pilote dans l'image (20/11), encodage logiciel.
GPU_VENDOR="${GPU_VENDOR:-auto}"

# Fabricant du GPU passé au conteneur. NVIDIA : module du pilote visible
# (/proc/driver/nvidia, injecté par le runtime nvidia). Sinon identifiant
# PCI du premier /dev/dri/card* réellement présent — /sys/class/drm liste
# aussi les GPU de l'hôte non passés au conteneur (voir wayland-session.sh).
gpu_vendor() {
    local card id
    if [[ "${GPU_VENDOR}" != "auto" ]]; then
        echo "${GPU_VENDOR}"; return
    fi
    if [[ -e /proc/driver/nvidia/version ]]; then
        echo nvidia; return
    fi
    for card in /dev/dri/card*; do
        [[ -e "${card}" ]] || continue
        id=$(cat "/sys/class/drm/$(basename "${card}")/device/vendor" 2>/dev/null)
        case "${id}" in
            0x10de) echo nvidia; return ;;
            0x1002) echo amd; return ;;
            0x8086) echo intel; return ;;
        esac
    done
    echo unknown
}

# DISPLAY du Xwayland du bureau Plasma (22/11) : noté dans $XDG_RUNTIME_DIR
# (steambox-desktop-display) par desktop-session.sh, et lu au lancement de
# chaque appli plutôt que codé en dur : l'ordre de démarrage, ou un
# redémarrage du compositeur, change le numéro. Repli sur :0 si le fichier
# manque.
desktop_display() {
    local d
    d=$(cat "${XDG_RUNTIME_DIR:-/run/user/$(id -u arcade)}/steambox-desktop-display" 2>/dev/null)
    echo "${d:-:0}"
}
# desktop_session_env : exporte les variables de la session Plasma du bureau
# (steambox-desktop-session.env, écrit par desktop-session.sh : DISPLAY,
# WAYLAND_DISPLAY, bus, XAUTHORITY — le Xwayland de Plasma exige son
# xauth). Retour 1 si le fichier manque ou si son socket Wayland est mort
# (session en cours de redémarrage). Lu ligne à ligne, sans évaluation.
desktop_session_env() {
    local d="${XDG_RUNTIME_DIR:-/run/user/$(id -u arcade)}" k v w
    local f="${d}/steambox-desktop-session.env"
    [[ -r "${f}" ]] || return 1
    w=$(sed -n 's/^WAYLAND_DISPLAY=//p' "${f}")
    [[ -n "${w}" && -S "${d}/${w}" ]] || return 1
    while IFS='=' read -r k v; do
        if [[ -n "${k}" ]]; then
            export "${k}=${v}"
        fi
    done < "${f}"
}
# clear_kxkbrc_layout (25/11) : retire une seule fois de ~/.config/kxkbrc la
# disposition qu'écrivait write_kxkbrc (24/11) à chaque démarrage. Elle
# s'appliquait aussi au Plasma de Selkies, qui reçoit déjà du navigateur les
# caractères tapés : une seconde traduction (fr/mac par-dessus) donnait de
# mauvaises touches, jusqu'à suppression de la disposition dans les
# Paramètres, revenue au démarrage suivant. Retirée seulement si elle vaut
# KEYBOARD_LAYOUT/VARIANT (un choix différent fait dans les Paramètres reste),
# puis marqueur [SteamBox] LayoutCleared : plus jamais touchée ensuite. En
# arcade (runuser si root).
clear_kxkbrc_layout() {
    local run=()
    [[ "$(id -u)" == 0 ]] && run=(runuser -u arcade -- env HOME=/home/arcade)
    [[ "$("${run[@]}" kreadconfig6 --file kxkbrc --group SteamBox --key LayoutCleared)" == true ]] && return 0
    if [[ "$("${run[@]}" kreadconfig6 --file kxkbrc --group Layout --key LayoutList)" == "${KEYBOARD_LAYOUT:-us}" &&
          "$("${run[@]}" kreadconfig6 --file kxkbrc --group Layout --key VariantList)" == "${KEYBOARD_VARIANT:-}" ]]; then
        "${run[@]}" kwriteconfig6 --file kxkbrc --group Layout --key LayoutList --delete
        "${run[@]}" kwriteconfig6 --file kxkbrc --group Layout --key VariantList --delete
    fi
    "${run[@]}" kwriteconfig6 --file kxkbrc --group SteamBox --key LayoutCleared true
}

# socket_live <chemin> : vrai si un socket Unix accepte une connexion
# maintenant (24/11) — un wayland-N resté après la mort de son compositeur
# n'est qu'un fichier, que -S ne distingue pas d'un socket vivant.
socket_live() {
    python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(0.5)
try:
    s.connect(sys.argv[1])
except OSError:
    sys.exit(1)' "$1" 2>/dev/null
}

# wait_socket <chemin> <service> : attend 15 s au plus que <chemin> réponde
# (29/12). Une dépendance s6 garantit que le service d'avant est lancé, pas
# qu'il est prêt (pas de notification-fd).
wait_socket() {
    local tries=150
    until socket_live "$1"; do
        tries=$((tries - 1))
        if [ "${tries}" -le 0 ]; then
            echo "[$2] $1 absent après 15 s — s6 va relancer."
            return 1
        fi
        sleep 0.1
    done
}
