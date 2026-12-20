#!/bin/bash
# Configuration de Batocera EmulationStation (24/09) — frontend des jeux
# rétro/arcade, remplace Pegasus (SDL 2.0.20 embarquée incapable de lire la
# DualSense virtuelle de Sunshine, build X11 uniquement, glue maison pour
# réécrire les metadata.pegasus.txt de RomM). ES lit directement les
# gamelist.xml de la ludothèque, médias compris (./covers/..., ./videos/...),
# tels que RomM/Batocera les écrivent.
#
# Lancé à chaque démarrage par init-system/run, en root, APRÈS
# init_retroarch (les commandes RetroArch de la table pointent vers le
# dossier de cœurs utilisateur qu'il repeuple).
set -e

ES_HOME="/config/.emulationstation"
# shellcheck source=steambox-env.sh
. /usr/local/bin/scripts/steambox-env.sh
IMAGE_THEMES="/usr/share/emulationstation/themes"
OWNER="$(id -u arcade):$(id -g arcade)"

mkdir -p "${ES_HOME}/themes"

# Thème par défaut (Carbon, celui de Batocera) : lien vers la copie de
# l'image, dans ~/.emulationstation/themes (seul dossier lu par défaut par un
# build non-Batocera ; THEMES_DIR s'y ajoute plus bas). Un thème déjà
# présent (installé ou choisi par l'utilisateur) n'est jamais remplacé.
for theme in "${IMAGE_THEMES}"/*/; do
    [ -d "${theme}" ] || continue
    name=$(basename "${theme}")
    [ -e "${ES_HOME}/themes/${name}" ] || ln -s "${theme%/}" "${ES_HOME}/themes/${name}"
done

# Thèmes de l'utilisateur dans la ludothèque (20/12), comme Batocera
# (/userdata/themes) : chemin compilé seulement pour Batocera (#if BATOCERA
# dans Paths.cpp), repris ici par emulationstation.ini, réécrit à chaque
# démarrage. root : la seule présence de ce fichier le ferait passer à
# /config ; ES y range les BIOS de RomM (root/bios) et y mesure l'espace
# libre, d'où la ludothèque, là aussi comme Batocera. Un dossier absent est
# ignoré par ES. À nom égal, ~/.emulationstation/themes l'emporte.
if [ -d "${GAMES_DIR}" ]; then
    if [ ! -d "${THEMES_DIR}" ]; then
        if mkdir -p "${THEMES_DIR}"; then
            chown "${OWNER}" "${THEMES_DIR}" || true
        else
            echo "[emulationstation] ${THEMES_DIR} non créé"
        fi
    fi
    cat > "${ES_HOME}/emulationstation.ini" <<EOF
# Écrit à chaque démarrage par init_emulationstation.sh (GAMES_DIR,
# GAMES_THEMES_DIR) : ne pas modifier ici.
root=${GAMES_DIR}
themes=${THEMES_DIR}
EOF
fi

# Réglages par défaut, uniquement au premier démarrage : ensuite c'est ES
# (menu Réglages) qui fait foi.
# subset.helpsystem=psxbuttons : barre d'aide du thème Carbon avec les
# symboles PlayStation (✕ ○ △ □) — la manette de la session est la
# DualSense virtuelle de Sunshine.
# SaveGamelistsOnExit=false : les gamelist.xml appartiennent à RomM
# (synchronisation) — ES ne doit pas les réécrire (compteurs de parties...).
if [ ! -f "${ES_HOME}/es_settings.cfg" ]; then
    cat > "${ES_HOME}/es_settings.cfg" <<'EOF'
<?xml version="1.0"?>
<config>
  <string name="ThemeSet" value="es-theme-carbon" />
  <string name="subset.helpsystem" value="psxbuttons" />
  <bool name="ParseGamelistOnly" value="false" />
  <bool name="SaveGamelistsOnExit" value="false" />
</config>
EOF
    echo "[emulationstation] es_settings.cfg par défaut créé"
fi

# Langue : ES (build non-Batocera) la lit dans ~/.emulationstation/
# batocera.conf (clé system.language), PAS dans es_settings.cfg — et le menu
# qui permet de la choisir est masqué hors Batocera. STEAMBOX_LANG par
# défaut (steambox-env.sh), une valeur déjà présente (modifiée à la main)
# est conservée.
CONF="${ES_HOME}/batocera.conf"
touch "${CONF}"
grep -q '^system.language=' "${CONF}" || echo "system.language=${STEAMBOX_LANG}" >> "${CONF}"

# es_systems.cfg régénéré à chaque démarrage depuis game-systems.sh (seule
# source de vérité des émulateurs) — un système ajouté ou un dossier de
# plateforme créé dans la ludothèque apparaît au redémarrage suivant.
if [ -d "${ROMS_DIR}" ]; then
    tmp="${ES_HOME}/es_systems.cfg.new"
    ES_HOME="${ES_HOME}" /usr/local/bin/scripts/es-systems-gen.sh > "${tmp}"
    mv -f "${tmp}" "${ES_HOME}/es_systems.cfg"
    echo "[emulationstation] es_systems.cfg : $(grep -c '<system>' "${ES_HOME}/es_systems.cfg") systèmes"
else
    echo "[emulationstation] ${ROMS_DIR} absent — es_systems.cfg non régénéré"
fi

# Manettes : es_input.cfg utilisateur jamais touché. La base (clavier,
# DualSense virtuelle Sunshine, manettes Batocera) est dans
# /opt/batocera-es/es_input.cfg, consultée par ES quand le fichier
# utilisateur ne connaît pas une manette.

chown -h "${OWNER}" "${ES_HOME}" "${ES_HOME}/themes" "${ES_HOME}"/es_*.cfg \
    "${ES_HOME}/emulationstation.ini" "${CONF}" 2>/dev/null || true
