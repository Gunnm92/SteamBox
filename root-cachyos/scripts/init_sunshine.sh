#!/bin/bash
# Crée une config Sunshine minimale si absente (persistée sur /config).
set -e

CONF_DIR="/config/.config/sunshine"
mkdir -p "${CONF_DIR}"

# Encodeur d'après le GPU (25/09) : nvenc sur NVIDIA, vaapi sur AMD (Mesa
# radeonsi), logiciel ailleurs : les pilotes Intel ont quitté l'image le
# 20/11 (le conteneur ne reçoit que le GPU NVIDIA). GPU_VENDOR
# est exporté par init-system ; recalculé si le script est lancé seul.
# shellcheck source=steambox-env.sh
. /usr/local/bin/scripts/steambox-env.sh
[ "${GPU_VENDOR}" = "auto" ] && GPU_VENDOR="$(gpu_vendor)"
case "${GPU_VENDOR}" in
    nvidia)    ENCODER=nvenc ;;
    amd)       ENCODER=vaapi ;;
    *)         ENCODER=software ;;
esac
# Langue de la Web UI Sunshine : code court de la locale (fr, de, en...).
SUNSHINE_LOCALE="${STEAMBOX_LANG%%_*}"

if [ ! -f "${CONF_DIR}/sunshine.conf" ]; then
    # csrf_allowed_origins : la Web UI de Sunshine bloque par défaut toute
    # origine hors localhost — nécessaire pour y accéder via l'IP LAN.
    # system_tray = 0 : le setcap cap_sys_nice+p sur le binaire sunshine
    # déclenche AT_SECURE côté noyau, qui casse l'auto-launch D-Bus pour
    # l'icône de zone de notification ("Cannot spawn a message bus when
    # AT_SECURE is set") — mène à un crash GTK différé (widget invalide).
    # Le tray n'a de toute façon aucun sens en headless.
    # dd_hdr_option = disabled : sans ça, Sunshine tente de négocier du HEVC
    # 10-bit (mode "display device" HDR automatique) même en contenu SDR —
    # confirmé en direct, le client Moonlight refuse purement et simplement
    # ("GPU ne prend pas en charge le décodage HEVC/AV1 10 bits pour le
    # streaming HDR") si son GPU ne décode pas le 10-bit. "disabled" laisse
    # l'affichage tel quel plutôt que de laisser Sunshine changer son état.
    #
    # encoder forcé (nvenc/vaapi selon le GPU, voir plus haut) : sans le
    # forcer, Sunshine peut retomber sur un encodeur logiciel si sa
    # détection GPU échoue silencieusement.
    # min_log_level = info (audit 2026-08-26) : par défaut Sunshine ne dit
    # jamais explicitement quelle méthode de capture d'écran il a retenue
    # (NvFBC vs. repli logiciel X11). Sans le patch keylase/nvidia-patch
    # (verrou NvFBC réservé aux Quadro, à appliquer côté HOST Unraid — les
    # libs NVIDIA sont injectées en lecture seule par le runtime, un patch
    # dans ce conteneur ne survivrait de toute façon pas), Sunshine capture
    # en logiciel (XGetImage, un des postes de CPU les plus coûteux
    # identifiés dans l'audit) sans jamais le signaler. Ce niveau de log
    # permet de vérifier dans `docker logs` quelle méthode est réellement
    # utilisée avant d'aller plus loin sur ce point.
    #
    # gamepad volontairement PAS forcé sur "ds4" (essayé puis annulé le
    # 29/08) : casse l'émulation Xbox quand une manette Xbox ET une
    # DualShock/DualSense sont utilisées en alternance sur le même client
    # (cas réel ici, Android TV) — tout se retrouve émulé en DS4 y compris
    # la manette Xbox. "auto" (défaut Sunshine) est censé détecter le bon
    # profil par manette selon ce que Moonlight négocie ; si le pavé tactile
    # DS4 ne remonte quand même pas, creuser côté client Moonlight Android
    # TV (négociation des capacités manette), pas côté ce fichier.
    #
    # ds4_back_as_touchpad_click = disabled (22/11) : activée par défaut,
    # cette option fait aussi cliquer le pavé tactile de la DualSense
    # virtuelle à chaque Select — en jeu, Select déclenchait aussi le menu
    # (Start) : relevé SDL, Select = back + touchpad. Utile seulement pour
    # une manette sans pavé ; une DualSense transmet déjà le sien.
    #
    # csrf_allowed_origins calculé (22/09) au lieu de l'IP 10.1.1.1 écrite
    # en dur : IP propre à CE déploiement, alors que ce script sert pour
    # toute installation neuve. network_mode: host -> l'IP source de la
    # route par défaut est l'IP LAN de l'hôte, celle qu'on tape dans le
    # navigateur. Repli sur localhost seul si la route est introuvable.
    LAN_IP=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1)}')
    cat > "${CONF_DIR}/sunshine.conf" <<EOF
locale = ${SUNSHINE_LOCALE}
csrf_allowed_origins = https://${LAN_IP:-localhost}:47990
system_tray = 0
dd_hdr_option = disabled
encoder = ${ENCODER}
min_log_level = info
ds4_back_as_touchpad_click = disabled
EOF
fi
# NOTE : ce bloc n'écrit sunshine.conf que s'il est absent. Depuis l'audit
# M2 (31/08), la section "Migration des configs persistées" en fin de script
# rattrape les installs existantes : clés manquantes ajoutées (jamais
# écrasées si personnalisées), prep-cmd injectés dans apps.json — versionné
# via ${CONF_DIR}/.config-version. Toute évolution future de ces fichiers
# doit passer par une nouvelle étape de migration là-bas, pas seulement ici.

if [ ! -f "${CONF_DIR}/apps.json" ]; then
    # "Desktop" : le compositeur de streaming ne lance rien lui-même (écran
    # vide sous Moonlight sans "detached", 05/09). sunshine-desktop.sh y lance
    # plasmashell (24/11 ; XFCE avant), idempotent (garde par PID file) pour
    # supporter une reconnexion sans empiler une seconde instance ;
    # stop-desktop.sh l'arrête en quittant l'appli.
    #
    # "EmulationStation" (24/09, remplace l'entrée "Pegasus" du 06/09) :
    # frontend des jeux rétro/arcade (wsquashfs-launcher, MAME/RetroArch,
    # voir init_emulationstation.sh) sous Moonlight. stream-exec.sh : le
    # compositeur de streaming (wayland-stream), pas le bureau navigateur —
    # tout jeu lancé depuis ES hérite du même affichage et s'affiche donc
    # sous Moonlight sans configuration supplémentaire.
    #
    # -gamepadui (pas "steam steam://open/bigpicture") : confirmé en direct
    # très tôt dans ce projet — l'ancien Big Picture (CEF) capturait en écran
    # noir via Steam Link/Remote Play, l'interface gamepadui (façon Steam
    # Deck) fonctionne. Régression retrouvée sur la nouvelle image Ubuntu
    # (apps.json généré avant cette correction pointait encore vers
    # steam://open/bigpicture).
    #
    # "Mode SteamOS (Gamescope)" ajouté (29/08) : gamepadui nu plein écran
    # X11 classique VS ici gamepadui hébergé dans une fenêtre gamescope
    # imbriquée (scaling FSR, limitation de frame rate) — gamescope tourne
    # comme client normal de la session existante (pas de remplacement du
    # serveur d'affichage). --backend sdl requis explicitement : le mode
    # "auto" de gamescope se trompe dans ce conteneur et bascule sur le
    # backend "headless" (aucun affichage) au lieu de nester correctement
    # (testé en direct 29/08, SOUS X11 à l'époque — SDL_VIDEODRIVER valait
    # x11). Pivot Wayland (voir Dockerfile.cachyos, point 5 de l'historique) :
    # SDL_VIDEODRIVER vaut désormais "wayland,x11", donc --backend sdl
    # devrait nester nativement en Wayland, mais ça n'a jamais été revérifié
    # en direct dans ce nouveau contexte — à confirmer avant de faire
    # confiance à cette entrée.
    #
    # Appelle scripts/steam-gamescope-launch.sh au lieu d'inliner gamescope
    # ici (audit M7, 05/09) : ce script lit désormais SUNSHINE_CLIENT_WIDTH/
    # HEIGHT/FPS (exportées par Sunshine dans l'environnement de "detached",
    # même mécanisme que prep-cmd) pour rendre à la résolution/fréquence
    # RÉELLEMENT négociée par le client, au lieu d'un 2560x1440@120 figé qui
    # chargeait GPU/NVENC pour des pixels ensuite jetés au rescale côté
    # client sur toute connexion à une résolution différente.
    # prep-cmd set-resolution.sh/reset-resolution.sh (30/08) : ajuste la
    # sortie du labwc headless (wayland-1, cible de Sunshine depuis le pivot
    # post-audit HDR/gamescope) à la résolution réelle du client Moonlight
    # à la connexion, et la remet à 1920x1080 à la déconnexion — sans ça
    # le headless reste bloqué sur son mode par défaut (1280x720) quel que
    # soit le client. Voir scripts/set-resolution.sh.
    cat > "${CONF_DIR}/apps.json" <<'EOF'
{
  "env": {},
  "apps": [
    { "name": "Bureau Plasma", "image-path": "/usr/share/steambox/sunshine/desktop-plasma.png",
      "detached": ["/usr/local/bin/scripts/sunshine-desktop.sh"],
      "prep-cmd": [ { "do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/stop-desktop.sh" } ] },
    { "name": "Steam Big Picture", "detached": ["/usr/local/bin/scripts/steam-bigpicture-launch.sh"], "image-path": "/usr/share/steambox/sunshine/steam-bigpicture.png",
      "prep-cmd": [ { "do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/stop-steam-bigpicture.sh" } ] },
    { "name": "Mode SteamOS (Gamescope)", "detached": ["/usr/local/bin/scripts/steam-gamescope-launch.sh --stream"], "image-path": "/usr/share/steambox/sunshine/steam-gamescope.png",
      "prep-cmd": [ { "do": "/usr/local/bin/scripts/steam-gamescope-session.sh start", "undo": "/usr/local/bin/scripts/steam-gamescope-session.sh stop" } ] },
    { "name": "EmulationStation", "detached": ["/usr/local/bin/scripts/stream-exec.sh /opt/batocera-es/emulationstation"], "image-path": "/usr/share/steambox/sunshine/emulationstation.png",
      "prep-cmd": [ { "do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/reset-resolution.sh" } ] }
  ]
}
EOF
fi

# ── Migration des configs persistées (audit M2, 31/08) ─────────────────────
# Les blocs ci-dessus n'écrivent sunshine.conf/apps.json que s'ils sont
# ABSENTS : un /config déjà provisionné ne recevait jamais les évolutions du
# dépôt. Deux incidents réels : prep-cmd de résolution absents du apps.json
# live (flux Moonlight figé en 1280x720, vécu le 31/08), et clés
# sunshine.conf jamais rétro-appliquées (voir NOTE historique plus haut).
# Mécanisme : un marqueur de version dans CONF_DIR, et des migrations
# idempotentes appliquées par étape — chacune ne touche QUE ce qui manque,
# jamais ce que l'utilisateur a personnalisé.
VERSION_FILE="${CONF_DIR}/.config-version"
CURRENT_VERSION=16
INSTALLED_VERSION=$(cat "${VERSION_FILE}" 2>/dev/null || echo 1)

if [ "${INSTALLED_VERSION}" -lt 2 ]; then
    # v1 -> v2 : prep-cmd set-resolution/reset-resolution sur chaque app de
    # apps.json qui n'en a pas (résolution dynamique pilotée par le client
    # Moonlight, voir scripts/set-resolution.sh). jq préserve tout le reste
    # de chaque entrée (commandes detached personnalisées incluses).
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if jq -e '.apps[] | select(has("prep-cmd") | not)' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v2"
            jq '{env, apps: [.apps[] | if has("prep-cmd") then . else . + {"prep-cmd": [{"do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/reset-resolution.sh"}]} end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v2 : prep-cmd ajoutés à apps.json (sauvegarde .bak-migration-v2)"
        fi
    fi
    # v1 -> v2 : clés sunshine.conf ajoutées depuis, appliquées seulement si
    # absentes (une valeur personnalisée existante n'est jamais écrasée).
    if [ -f "${CONF_DIR}/sunshine.conf" ]; then
        while IFS='=' read -r key value; do
            grep -q "^${key} =" "${CONF_DIR}/sunshine.conf" || {
                echo "${key} =${value}" >> "${CONF_DIR}/sunshine.conf"
                echo "[init_sunshine] migration v2 : ${key} ajouté à sunshine.conf"
            }
        done <<MIGRATE_EOF
dd_hdr_option= disabled
encoder= ${ENCODER}
min_log_level= info
system_tray= 0
MIGRATE_EOF
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 3 ]; then
    # v2 -> v3 (audit M7, 05/09) : la commande "detached" de "Mode SteamOS
    # (Gamescope)" inlinait gamescope avec une résolution 2560x1440@120
    # figée en dur — remplacée par un appel à steam-gamescope-launch.sh, qui
    # lit désormais SUNSHINE_CLIENT_WIDTH/HEIGHT/FPS pour rendre à la
    # résolution réellement négociée par le client Moonlight (au lieu de
    # toujours rendre en 1440p120 puis laisser Sunshine rescaler). Ne
    # remplace QUE cette commande précise, jamais une entrée personnalisée
    # par l'utilisateur avec un autre contenu.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_CMD='gamescope --backend sdl -W 2560 -H 1440 -r 120 -f -e -C 0 -- steam -gamepadui'
        if jq -e --arg old "${OLD_CMD}" '.apps[] | select(.detached[0]? == $old)' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v3"
            jq --arg old "${OLD_CMD}" --arg new "/usr/local/bin/scripts/steam-gamescope-launch.sh" \
                '{env, apps: [.apps[] | if .detached[0]? == $old then .detached = [$new] else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v3 : résolution gamescope pilotée par le client (sauvegarde .bak-migration-v3)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 4 ]; then
    # v3 -> v4 (06/09) : l'entrée "Desktop" n'avait ni "cmd" ni "detached" —
    # Sunshine capturait alors le labwc headless (wayland-1) tel quel, qui
    # ne lance jamais lui-même de panneau/bureau (voir svc-labwc-stream/
    # run) : écran vide sous Moonlight. Ajoute sunshine-desktop-xfce.sh en
    # "detached" pour y lancer la même session XFCE que le bureau visible.
    # Ne touche QUE l'entrée "Desktop" sans détaché existant — jamais une
    # commande personnalisée par l'utilisateur.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if jq -e '.apps[] | select(.name == "Desktop") | select(has("detached") | not)' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v4"
            jq '{env, apps: [.apps[] | if .name == "Desktop" and (has("detached") | not) then . + {"detached": ["/usr/local/bin/scripts/sunshine-desktop-xfce.sh"]} else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v4 : XFCE ajouté à l'entrée Desktop (sauvegarde .bak-migration-v4)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 5 ]; then
    # v4 -> v5 (06/09) : ajoute l'entrée "Pegasus" (jeux arcade testables
    # sous Moonlight, plus seulement via le bureau visible/VNC — voir
    # commentaire au-dessus de la génération initiale d'apps.json). N'ajoute
    # QUE si aucune entrée "Pegasus" n'existe déjà (jamais de doublon si
    # l'utilisateur en a créé une manuellement).
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if ! jq -e '.apps[] | select(.name == "Pegasus" or .name == "EmulationStation")' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v5"
            jq '.apps += [{"name": "EmulationStation", "detached": ["env DISPLAY=:1 WAYLAND_DISPLAY=wayland-1 /opt/batocera-es/emulationstation"], "image-path": "/opt/batocera-es/resources/window_icon_256.png", "prep-cmd": [{"do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/reset-resolution.sh"}]}]' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v5 : entrée EmulationStation ajoutée à apps.json (sauvegarde .bak-migration-v5)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 6 ]; then
    # v5 -> v6 (10/09, GPU consommé après la fin du stream) : l'entrée
    # "Steam Big Picture" ne tuait jamais Steam à la déconnexion (undo =
    # reset-resolution.sh seul) -- Steam est "detached", Sunshine ne gère
    # pas son cycle de vie par design. Confirmé en direct : après la fin
    # d'une session Moonlight, le GPU restait autour de 30% d'utilisation
    # (labwc headless continuant à composer l'UI animée de gamepadui pour
    # personne). stop-steam-bigpicture.sh fait le même reset de résolution
    # PUIS tue Steam (pkill -x, cf. exit-to-desktop.sh). Ne remplace QUE
    # l'undo exact d'origine -- jamais une valeur personnalisée par
    # l'utilisateur.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_UNDO="/usr/local/bin/scripts/reset-resolution.sh"
        NEW_UNDO="/usr/local/bin/scripts/stop-steam-bigpicture.sh"
        if jq -e --arg old "${OLD_UNDO}" \
            '.apps[] | select(.name == "Steam Big Picture") | select(.["prep-cmd"][0].undo? == $old)' \
            "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v6"
            jq --arg old "${OLD_UNDO}" --arg new "${NEW_UNDO}" \
                '{env, apps: [.apps[] | if .name == "Steam Big Picture" and .["prep-cmd"][0].undo? == $old then .["prep-cmd"][0].undo = $new else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v6 : Steam tué à la déconnexion pour l'entrée Steam Big Picture (sauvegarde .bak-migration-v6)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 7 ]; then
    # v6 -> v7 (24/09, Pegasus remplacé par EmulationStation) : retire
    # l'entrée "Pegasus" qui lance pegasus-fe (absent de l'image) et ajoute
    # "EmulationStation" si elle manque. Une entrée "Pegasus" personnalisée
    # (autre commande que pegasus-fe) est laissée telle quelle.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v7"
        jq --arg cmd "env DISPLAY=:1 WAYLAND_DISPLAY=wayland-1 /opt/batocera-es/emulationstation" \
            '.apps |= (map(select(.name != "Pegasus" or ((.detached // []) | tostring | test("pegasus-fe") | not)))
                       | if any(.[]; .name == "EmulationStation") then .
                         else . + [{"name": "EmulationStation", "detached": [$cmd], "prep-cmd": [{"do": "/usr/local/bin/scripts/set-resolution.sh", "undo": "/usr/local/bin/scripts/reset-resolution.sh"}]}] end)' \
            "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
            && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
            && echo "[init_sunshine] migration v7 : Pegasus remplacé par EmulationStation (sauvegarde .bak-migration-v7)"
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 8 ]; then
    # v7 -> v8 (24/09) : logo officiel d'ES (resources/window_icon_256.png)
    # comme vignette Moonlight de l'entrée "EmulationStation", si elle n'a
    # pas déjà une image. Migration séparée de v7 : une image avec v7 seule
    # a pu être déployée avant, v7 ne serait alors jamais rejouée.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if jq -e '.apps[] | select(.name == "EmulationStation" and (has("image-path") | not))' \
            "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v8"
            jq --arg icon "/opt/batocera-es/resources/window_icon_256.png" \
                '.apps |= map(if .name == "EmulationStation" and (has("image-path") | not) then . + {"image-path": $icon} else . end)' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v8 : logo EmulationStation ajouté (sauvegarde .bak-migration-v8)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 9 ]; then
    # v8 -> v9 (29/09) : l'entrée "Desktop" ne fermait jamais sa session XFCE
    # à la fin (undo = reset-resolution.sh seul) ; lancer ensuite « Steam
    # Big Picture » affichait le bureau resté ouvert. stop-desktop-xfce.sh
    # fait le même reset de résolution PUIS arrête cette session (même
    # motif que v6 pour Steam). Ne remplace QUE l'undo exact d'origine.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_UNDO="/usr/local/bin/scripts/reset-resolution.sh"
        NEW_UNDO="/usr/local/bin/scripts/stop-desktop-xfce.sh"
        if jq -e --arg old "${OLD_UNDO}" \
            '.apps[] | select(.name == "Desktop") | select(.["prep-cmd"][0].undo? == $old)' \
            "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v9"
            jq --arg old "${OLD_UNDO}" --arg new "${NEW_UNDO}" \
                '{env, apps: [.apps[] | if .name == "Desktop" and .["prep-cmd"][0].undo? == $old then .["prep-cmd"][0].undo = $new else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v9 : session XFCE arrêtée à la fin de l'entrée Desktop (sauvegarde .bak-migration-v9)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 10 ]; then
    # v9 -> v10 (30/09) : jaquettes style Wolf (Games on Whales, MIT) —
    # Desktop n'affichait aucune image dans Moonlight (Linux) et les deux
    # entrées Steam partageaient la même ; ES passe au même style. Ne
    # remplace QUE les images posées jusqu'ici (desktop.png / steam.png de
    # Sunshine, logo d'ES de la v8), jamais une image choisie à la main. L'identifiant Sunshine d'une app dépend du contenu de son
    # image : Moonlight recharge donc ces jaquettes.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        ICONS=/usr/share/steambox/sunshine
        OLD_ES=/opt/batocera-es/resources/window_icon_256.png
        if jq -e --arg oe "${OLD_ES}" '.apps[] | select((.name == "Desktop" and .["image-path"] == "desktop.png") or ((.name == "Steam Big Picture" or .name == "Mode SteamOS (Gamescope)") and .["image-path"] == "steam.png") or (.name == "EmulationStation" and .["image-path"] == $oe))' \
            "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v10"
            jq --arg d "${ICONS}/desktop-xfce.png" --arg b "${ICONS}/steam-bigpicture.png" --arg g "${ICONS}/steam-gamescope.png" \
               --arg e "${ICONS}/emulationstation.png" --arg oe "${OLD_ES}" \
                '{env, apps: [.apps[]
                  | if .name == "Desktop" and .["image-path"] == "desktop.png" then .["image-path"] = $d
                    elif .name == "Steam Big Picture" and .["image-path"] == "steam.png" then .["image-path"] = $b
                    elif .name == "Mode SteamOS (Gamescope)" and .["image-path"] == "steam.png" then .["image-path"] = $g
                    elif .name == "EmulationStation" and .["image-path"] == $oe then .["image-path"] = $e
                    else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v10 : jaquettes Desktop / Steam / ES (sauvegarde .bak-migration-v10)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 11 ]; then
    # v10 -> v11 (22/11) : « Steam Big Picture » passe par
    # steam-bigpicture-launch.sh, qui impose le pilote x11 de Wine aux jeux
    # lancés (sinon les .wsquashfs s'ouvrent en Wayland natif, Steam ne voit
    # pas leur fenêtre et Big Picture continue de naviguer à la manette
    # pendant la partie). Ne remplace QUE la commande d'origine
    # « steam -gamepadui » de cette entrée, jamais une commande personnalisée.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if jq -e '.apps[] | select(.name == "Steam Big Picture" and .detached == ["steam -gamepadui"])' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v11"
            jq '{env, apps: [.apps[] | if .name == "Steam Big Picture" and .detached == ["steam -gamepadui"] then .detached = ["/usr/local/bin/scripts/steam-bigpicture-launch.sh"] else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v11 : Big Picture lancé par steam-bigpicture-launch.sh (sauvegarde .bak-migration-v11)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 12 ]; then
    # v11 -> v12 (22/11) : « Mode SteamOS (Gamescope) » passe par
    # steam-gamescope-session.sh (prep-cmd) et steam-gamescope-launch.sh
    # --stream : avec le dongle HDMI branché, gamescope pilote seul la sortie
    # en DRM (HDR, capture KMS) le temps de la session ; sans dongle, même
    # comportement qu'avant. Ne remplace QUE la configuration d'origine de
    # cette entrée, jamais une commande personnalisée.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_PREP='[{"do":"/usr/local/bin/scripts/set-resolution.sh","undo":"/usr/local/bin/scripts/reset-resolution.sh"}]'
        SEL='.name == "Mode SteamOS (Gamescope)" and .detached == ["/usr/local/bin/scripts/steam-gamescope-launch.sh"] and .["prep-cmd"] == ($old | fromjson)'
        if jq -e --arg old "${OLD_PREP}" ".apps[] | select(${SEL})" "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v12"
            jq --arg old "${OLD_PREP}" "{env, apps: [.apps[] | if ${SEL} then .detached = [\"/usr/local/bin/scripts/steam-gamescope-launch.sh --stream\"] | .[\"prep-cmd\"] = [{\"do\": \"/usr/local/bin/scripts/steam-gamescope-session.sh start\", \"undo\": \"/usr/local/bin/scripts/steam-gamescope-session.sh stop\"}] else . end]}" \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v12 : session Steam en DRM sur le dongle HDMI (sauvegarde .bak-migration-v12)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 13 ]; then
    # v12 -> v13 (22/11) : EmulationStation lancé par stream-exec.sh, qui lui
    # donne le DISPLAY réel du Xwayland du labwc de Sunshine (stream_display)
    # au lieu de « env DISPLAY=:1 » codé en dur — numéro que l'ordre de
    # démarrage pouvait démentir (vu en direct : :1 inexistant, scan d'ES
    # bloqué). Ne remplace QUE la commande d'origine.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_ES="env DISPLAY=:1 WAYLAND_DISPLAY=wayland-1 /opt/batocera-es/emulationstation"
        NEW_ES="/usr/local/bin/scripts/stream-exec.sh /opt/batocera-es/emulationstation"
        if jq -e --arg old "${OLD_ES}" '.apps[] | select(.detached == [$old])' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v13"
            jq --arg old "${OLD_ES}" --arg new "${NEW_ES}" \
                '{env, apps: [.apps[] | if .detached == [$old] then .detached = [$new] else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v13 : EmulationStation par stream-exec.sh (sauvegarde .bak-migration-v13)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 14 ]; then
    # v13 -> v14 (22/11) : Select ne clique plus le pavé tactile de la
    # DualSense virtuelle (ds4_back_as_touchpad_click, activée par défaut
    # par Sunshine : Select déclenchait aussi le menu en jeu). Ajoutée
    # seulement si absente — une valeur réglée à la main est conservée.
    if [ -f "${CONF_DIR}/sunshine.conf" ] && ! grep -q '^ds4_back_as_touchpad_click' "${CONF_DIR}/sunshine.conf"; then
        echo "ds4_back_as_touchpad_click = disabled" >> "${CONF_DIR}/sunshine.conf"
        echo "[init_sunshine] migration v14 : ds4_back_as_touchpad_click = disabled ajouté à sunshine.conf"
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 15 ]; then
    # v14 -> v15 (24/11) : XFCE retiré, le bureau Moonlight est plasmashell —
    # sunshine-desktop-xfce.sh / stop-desktop-xfce.sh renommés
    # sunshine-desktop.sh / stop-desktop.sh. Ne remplace QUE ces deux chemins
    # d'origine, dans toutes les entrées qui les citent.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        OLD_D="/usr/local/bin/scripts/sunshine-desktop-xfce.sh"
        OLD_U="/usr/local/bin/scripts/stop-desktop-xfce.sh"
        if grep -q -e "${OLD_D}" -e "${OLD_U}" "${CONF_DIR}/apps.json"; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v15"
            jq --arg od "${OLD_D}" --arg ou "${OLD_U}" \
                --arg nd "/usr/local/bin/scripts/sunshine-desktop.sh" --arg nu "/usr/local/bin/scripts/stop-desktop.sh" \
                '{env, apps: [.apps[]
                    | if (.detached // []) == [$od] then .detached = [$nd] else . end
                    | if has("prep-cmd") then .["prep-cmd"] |= map(if .undo == $ou then .undo = $nu else . end) else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v15 : bureau Moonlight sous Plasma (sauvegarde .bak-migration-v15)"
        fi
    fi
fi

if [ "${INSTALLED_VERSION}" -lt 16 ]; then
    # v15 -> v16 (28/11) : l'entrée « Desktop », avec l'icône XFCE héritée de
    # Wolf, devient « Bureau Plasma » avec la jaquette Plasma. Ne touche QUE
    # cette entrée.
    if [ -f "${CONF_DIR}/apps.json" ] && command -v jq >/dev/null 2>&1; then
        if jq -e '.apps[] | select(.name == "Desktop")' "${CONF_DIR}/apps.json" >/dev/null 2>&1; then
            cp "${CONF_DIR}/apps.json" "${CONF_DIR}/apps.json.bak-migration-v16"
            jq --arg n "Bureau Plasma" --arg i "/usr/share/steambox/sunshine/desktop-plasma.png" \
                '{env, apps: [.apps[] | if .name == "Desktop" then .name = $n | .["image-path"] = $i else . end]}' \
                "${CONF_DIR}/apps.json" > "${CONF_DIR}/apps.json.new" \
                && mv "${CONF_DIR}/apps.json.new" "${CONF_DIR}/apps.json" \
                && echo "[init_sunshine] migration v16 : entrée Desktop renommée « Bureau Plasma » (sauvegarde .bak-migration-v16)"
        fi
    fi
fi

echo "${CURRENT_VERSION}" > "${VERSION_FILE}"

# Garde de propriétaire (audit F4, 05/09, même motif qu'init_system.sh) :
# évite un chown -R inconditionnel à chaque boot une fois déjà correct.
TARGET_OWNER="${PUID:-1000}:${PGID:-1000}"
CURRENT_OWNER=$(stat -c '%u:%g' "${CONF_DIR}" 2>/dev/null || echo "")
[ "${CURRENT_OWNER}" = "${TARGET_OWNER}" ] || chown -R "${TARGET_OWNER}" "${CONF_DIR}"
