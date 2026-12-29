#!/bin/bash
# Raccourci « Steam (Steam Link) » du bureau (29/12) : Steam Big Picture dans
# un gamescope sans écran, indépendant du bureau navigateur.
#
# Steam Remote Play capture l'écran où tourne Steam. Sur le Plasma de Selkies,
# l'image avait donc la taille de la fenêtre du navigateur (1550x918 envoyé à
# un iPad qui demandait 2732x2048). Ici, l'écran n'appartient qu'à Steam Link.
#
# Taille : la dernière demandée par un appareil Steam Link, lue dans les
# journaux de Steam. gamescope ne peut pas en changer en cours de route : après
# un changement d'appareil ou de réglage, se connecter une fois, puis relancer
# ce raccourci, qui propose de rouvrir la session à la nouvelle taille.
#
# Pourquoi gamescope et pas un KWin invisible (essayé le 29/12), qui sait
# changer de taille à chaud : Steam y réduisait l'image à la fenêtre de son
# menu, et Star Wars Galactic Racer y plantait (Proton-CachyOS et GE-Proton).
#
# Steam ne tourne qu'en un exemplaire : celui qui est ouvert (bureau ou
# session Moonlight) est fermé après accord, jamais pendant un jeu. Une fois
# lancée, la session ne dépend plus du navigateur ni de Plasma. Elle se ferme
# en relançant ce raccourci.
set -uo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export XDG_RUNTIME_DIR="${RUNTIME}"
SESSION_DIR="${RUNTIME}/steam-link"
# Dossier runtime propre à la session, sans les sockets Wayland du bureau : un
# jeu s'y afficherait (même raison que steam-gamescope-launch.sh, 21/11).
SESSION_RUNTIME="${SESSION_DIR}/gamescope"
CACHE="${HOME}/.cache/steambox"
LOG="${CACHE}/steam-link.log"
DERNIERE="${CACHE}/steam-link.taille"
STEAM_LOGS="${HOME}/.local/share/Steam/logs"
TITLE="Steam (Steam Link)"
mkdir -p "${SESSION_RUNTIME}" "${CACHE}"
chmod 0700 "${SESSION_RUNTIME}"

question() { zenity --question --title="${TITLE}" --width=420 --text="$1" 2>/dev/null; }
erreur() {
    echo "[steam-link] $1" >&2
    zenity --error --title="${TITLE}" --width=420 --text="$1" 2>/dev/null
    exit 1
}
jeu_en_cours() { pgrep -x reaper >/dev/null; }

# « 1920 1080 120 » si la taille est plausible, rien sinon. Dimensions paires.
valider() {
    [[ "$1" =~ ^([0-9]{3,4})[x\ ]([0-9]{3,4})[@\ ]([0-9]{2,3})$ ]] || return 1
    local l=$((10#${BASH_REMATCH[1]} / 2 * 2)) h=$((10#${BASH_REMATCH[2]} / 2 * 2)) f=$((10#${BASH_REMATCH[3]}))
    (( l >= 320 && l <= 7680 && h >= 240 && h <= 4320 && f >= 30 && f <= 240 )) || return 1
    echo "${l} ${h} ${f}"
}

# Dernière demande, par date. Steam l'écrit dans deux journaux ; le premier,
# limité à 1 Mo, peut l'avoir perdue après une longue partie. Puis la dernière
# taille utilisée, puis 1920x1080 à 120 Hz.
taille_demandee() {
    local ligne taille
    ligne=$(grep -hE '^\[[0-9: -]{19}\].*Client resolution: [0-9]+x[0-9]+, maximum capture: [0-9]+x[0-9]+ [0-9.]+ FPS' \
        "${STEAM_LOGS}"/{streaming_log,console-linux}{.previous,}.txt 2>/dev/null \
        | sed -nE 's/^\[([0-9: -]{19})\].*Client resolution: ([0-9]+x[0-9]+), maximum capture: [0-9]+x[0-9]+ ([0-9]+)[0-9.]* FPS.*/\1|\2@\3/p' \
        | sort | tail -n 1)
    for taille in "${ligne#*|}" "$(cat "${DERNIERE}" 2>/dev/null)"; do
        valider "${taille}" && return 0
    done
    echo "1920 1080 120"
}

# Fermeture propre, 60 s au plus (synchronisation du cloud) ; jamais de force.
fermer_steam() {
    jeu_en_cours && erreur "Un jeu Steam est en cours. Quitte-le d'abord."
    pgrep -x steam >/dev/null || return 0
    # Chaque connexion Steam Link démarre un steam_monitor, qui relance Steam
    # dès qu'il se ferme (vu le 29/12) : arrêtés d'abord.
    pkill -TERM -x steam_monitor
    /usr/bin/steam -shutdown >/dev/null 2>&1 9>&-
    for _ in $(seq 1 120); do
        pgrep -x steam >/dev/null || return 0
        sleep 0.5
    done
    erreur "Steam ne s'est pas fermé après une minute."
}

read -r LARGEUR HAUTEUR FPS <<< "$(taille_demandee)"
TAILLE="${LARGEUR}x${HAUTEUR} à ${FPS} Hz"

# Verrou tenu tant que gamescope vit (descripteur 9, hérité ; fermé avant
# Steam : un programme resté ouvert ne doit pas le garder).
exec 9>> "${SESSION_DIR}/lock"
if ! flock -n 9; then
    ACTUELLE=$(cat "${SESSION_DIR}/taille" 2>/dev/null)
    if [ -n "${ACTUELLE}" ] && [ "${ACTUELLE}" != "${TAILLE}" ]; then
        question "La session Steam Link est ouverte en ${ACTUELLE}, le dernier appareil a demandé ${TAILLE}.\n\nLa rouvrir à cette taille ? Un appareil connecté sera coupé." || exit 0
        fermer_steam
        flock -w 15 9 || erreur "L'ancienne session ne s'est pas fermée."
    else
        question "La session Steam Link est déjà ouverte (${ACTUELLE:-taille inconnue}). L'arrêter ? Un appareil connecté sera coupé." && fermer_steam
        exit 0
    fi
fi

if pgrep -x steam >/dev/null; then
    question "Steam est déjà ouvert (sur ce bureau ou dans Moonlight). Le fermer pour lancer la session Steam Link ?" || exit 0
    fermer_steam
fi

for entry in pipewire-0 pipewire-0-manager pulse dconf; do
    ln -sfn "${RUNTIME}/${entry}" "${SESSION_RUNTIME}/${entry}"
done
echo "${TAILLE}" > "${SESSION_DIR}/taille"
echo "${LARGEUR}x${HAUTEUR}@${FPS}" > "${DERNIERE}"

# Affichage et bus du bureau retirés ; gamescope donne le sien à Steam.
# QT_QPA_PLATFORM=xcb : applis Qt lancées par Steam. Pile limitée à 8 Mo :
# voir svc-plasma/run. Steam garde les options du Steam Deck (son lanceur) :
# il capture alors le flux de gamescope, menus compris.
ulimit -S -s 8192 2>/dev/null || true
[ -f "${LOG}" ] && mv -f "${LOG}" "${LOG}.old"
cd "${HOME}" || exit 1
setsid env -u DISPLAY -u WAYLAND_DISPLAY -u XAUTHORITY -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="${SESSION_RUNTIME}" XDG_CURRENT_DESKTOP=gamescope \
    XDG_SESSION_TYPE=x11 QT_QPA_PLATFORM=xcb \
    dbus-run-session -- gamescope --backend headless -e \
    -W "${LARGEUR}" -H "${HAUTEUR}" -r "${FPS}" \
    -- /bin/sh -c 'exec 9>&-; exec /usr/local/bin/steam -gamepadui' \
    > "${LOG}" 2>&1 < /dev/null &

for _ in $(seq 1 60); do
    if pgrep -x steam >/dev/null; then
        # Limitée à 3 s : Plasma peut ne pas répondre (vu le 29/12), et le
        # lanceur restait alors bloqué.
        timeout 3 notify-send -a SteamBox "${TITLE}" "Session prête en ${TAILLE} : connecte-toi depuis Steam Link." 2>/dev/null
        exit 0
    fi
    sleep 0.5
done
erreur "La session n'a pas démarré. Journal : ${LOG}"
