#!/bin/bash
# Lanceur des applis de Moonshine (07/12) : bus de session privé, créé DANS
# le bac à sable de la session.
#
# Moonshine passe à ses applis bus-moonshine (svc-moonshine), dont le
# dbus-daemon tourne hors du bac à sable. Un service qu'il active (portail,
# at-spi, kactivitymanagerd…) démarrait donc dehors : sans le dossier runtime
# privé de la session ni son affichage, et il survivait à la fermeture
# (at-spi-bus-launcher orphelin vu le 07/12 ; kactivitymanagerd mort faute
# d'affichage, écran noir du Bureau Plasma). Ici, dbus-run-session lance un
# bus dans le bac à sable : ses services y démarrent avec l'environnement de
# l'appli (dbus-update-activation-environment) et meurent avec la session.
#
# Usage : moonshine-app.sh <commande> [arguments…]
# Dans gamescope (Mode SteamOS), placé APRÈS moonshine-gamescope : les
# services reçoivent alors l'affichage de gamescope, pas celui de Moonshine.
# Le Bureau Plasma a son propre bus (moonshine-desktop.sh), mis à jour une
# fois le KWin imbriqué démarré.
set -uo pipefail

[ "$#" -gt 0 ] || { echo "usage : moonshine-app.sh <commande> [arguments…]" >&2; exit 2; }

# Hotkey (PS / Xbox) + Start = quitter le jeu (20/12) : svc-pad-hotkeys tourne
# hors du bac à sable, il n'en voit ni le runtime privé (fichier d'état écrit
# par game-launch.sh) ni les PID. EmulationStation reçoit donc son propre
# surveillant, dans la session ; Moonshine l'arrête avec elle.
if [[ "$1" == */emulationstation ]]; then
    PYTHONUNBUFFERED=1 /usr/local/bin/scripts/pad-exit-watcher.py &
fi

exec dbus-run-session -- /bin/bash -c '
dbus-update-activation-environment --all \
    || echo "[moonshine-app] environnement non transmis au bus de session" >&2
exec "$@"' moonshine-app "$@"
