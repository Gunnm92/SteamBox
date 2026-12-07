#!/bin/bash
# os-session-select — point d'extension appelé par steamos-session-select
# (voir ce fichier), convention officielle ChimeraOS/gamescope-session-steam
# pour la logique spécifique à CETTE distribution/ce conteneur, quand on
# choisit « Basculer vers le bureau » dans Steam. L'argument ($1,
# "plasma"/"gamescope"...) est ignoré.
#
# Ne sert plus qu'à Steam lancé sur le bureau Selkies (gamescope imbriqué,
# steam-gamescope-launch.sh) : fermer Steam suffit, gamescope s'arrête avec
# son enfant principal. Les sessions Moonlight (Moonshine, steam_integration)
# montent leur propre steamos-session-select dans le bac à sable. La session
# « Mode SteamOS » de Sunshine (gamescope seul sur le dongle, KWin de
# streaming à relancer) a disparu avec Sunshine le 07/12.
pkill -x steam 2>/dev/null
exit 0
