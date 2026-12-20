#!/bin/bash
# SteamBox — Corrige des réglages RetroArch par défaut incompatibles avec
# ce conteneur (confirmés en direct sur la prod).
set -e

CFG="/config/.config/retroarch/retroarch.cfg"
mkdir -p "$(dirname "${CFG}")"
[ -f "${CFG}" ] || touch "${CFG}"

set_cfg() {
    local key="$1" value="$2"
    if grep -q "^${key} = " "${CFG}"; then
        sed -i "s#^${key} = .*#${key} = \"${value}\"#" "${CFG}"
    else
        echo "${key} = \"${value}\"" >> "${CFG}"
    fi
}

# video_vsync : le swap GLX se bloque indéfiniment en attendant un signal
# vblank sur ce GPU/affichage virtuel — confirmé en direct : un jeu se
# lance, charge son BIOS, puis reste figé sur la première image (0% CPU,
# 0% GPU, aucune erreur). Désactiver le vsync règle le problème
# entièrement (confirmé : jeu Dreamcast plein écran et réactif ensuite).
set_cfg "video_vsync" "false"

# video_driver vulkan (18/11) : le défaut "gl" ne lit que les shaders .glslp,
# or l'image n'installe que libretro-shaders-slang (2 500 .slangp) — le
# navigateur de shaders montrait des dossiers vides. Vulkan est aussi requis
# par la génération d'images MAKO. Seulement si le pilote est encore "gl" ou
# absent : un autre choix fait dans RetroArch (glcore…) est respecté.
current_driver=$(sed -n 's/^video_driver = "\(.*\)"$/\1/p' "${CFG}")
if [ -z "${current_driver}" ] || [ "${current_driver}" = "gl" ]; then
    set_cfg "video_driver" "vulkan"
fi

# pause_nonactive : RetroArch se met en pause dès que sa fenêtre perd le
# focus. Pegasus (et les frontends en général) ne garantissent pas
# toujours le transfert de focus vers le jeu qu'ils viennent de lancer —
# confirmé en direct : la partie se fige immédiatement dans ce cas.
set_cfg "pause_nonactive" "false"

# system_directory : les BIOS de l'utilisateur vivent dans la ludothèque
# au format Batocera (BIOS_DIR, voir steambox-env.sh), pas dans le dossier
# par défaut de RetroArch (~/.config/retroarch/system, toujours vide ici).
# shellcheck source=steambox-env.sh
. /usr/local/bin/scripts/steambox-env.sh
set_cfg "system_directory" "${BIOS_DIR}"

# Cœurs : hybride entre les ~30 cœurs installés par pacman (groupe
# "libretro", voir Dockerfile — /usr/lib/libretro, propriété root, non
# inscriptible par l'utilisateur arcade) et le Core Downloader intégré de
# RetroArch, désactivé par défaut sur ce paquet Arch/CachyOS
# (menu_show_core_updater=false — confirmé en direct, aucun réglage de ce
# script ne le touchait). Pointer libretro_directory directement sur
# /usr/lib/libretro empêcherait tout téléchargement (permission refusée) ;
# on le fait pointer vers un dossier utilisateur repeuplé à chaque
# démarrage par des liens symboliques vers les cœurs pacman (idempotent,
# ln -sf) — un cœur téléchargé depuis RetroArch lui-même reste un fichier
# réel dans ce même dossier, jamais touché par ce repeuplage sauf mise à
# jour volontaire du même nom de fichier depuis le Core Downloader.
CORES_DIR="/config/.config/retroarch/cores"
mkdir -p "${CORES_DIR}"
for so in /usr/lib/libretro/*.so; do
    [ -e "${so}" ] || continue
    ln -sf "${so}" "${CORES_DIR}/$(basename "${so}")"
done
set_cfg "libretro_directory" "${CORES_DIR}"
set_cfg "menu_show_core_updater" "true"

# Base de données ("Scan Directory"/Manual Scan ne créait aucune liste,
# 18/09) : content_database_path par défaut (~/.config/retroarch/database/
# rdb) reste vide tant que personne n'a lancé "Online Updater > Update
# Databases" à la main — confirmé en direct. Pointée à la place vers le
# dossier système peuplé au build (voir Dockerfile), données statiques de
# référence, pas de raison d'en avoir une copie par-utilisateur.
set_cfg "content_database_path" "/usr/share/retroarch/database/rdb"

# Profils de manettes (24/09) : dossier d'autoconfig vide jusqu'ici — la
# DualSense (y compris la virtuelle de Sunshine, reconnue par
# vendeur/produit 054c:0ce6) n'avait aucun mapping dans les jeux. Profils
# officiels libretro copiés depuis l'image, SANS écraser un profil existant
# (RetroArch y enregistre aussi ceux créés depuis son menu).
AUTOCONF_DIR="$(dirname "${CFG}")/autoconfig"
mkdir -p "${AUTOCONF_DIR}"
[ -d /usr/share/libretro/autoconfig ] && cp -Rn /usr/share/libretro/autoconfig/. "${AUTOCONF_DIR}/" 2>/dev/null || true
chown -R "$(id -u arcade):$(id -g arcade)" "${AUTOCONF_DIR}" 2>/dev/null || true
set_cfg "joypad_autoconfig_dir" "${AUTOCONF_DIR}"

# Pilote de manettes sdl2, pas udev (24/09) : le noyau Unraid n'a pas de
# pilote PlayStation (hid-playstation absent, confirmé en direct) — la
# DualSense virtuelle de Sunshine est prise par hid-generic, qui ne décode
# pas ses rapports Bluetooth (0x31) : son périphérique evdev reste muet
# (0 événement), seul hidraw reçoit les données. Le pilote udev de RetroArch
# (evdev) ne voyait donc AUCUN bouton ; SDL lit directement hidraw (HIDAPI),
# comme EmulationStation et Steam, qui fonctionnent.
set_cfg "input_joypad_driver" "sdl2"

# Raccourcis manette façon Batocera (24/09, demande utilisateur) : sans eux,
# impossible de quitter un jeu RetroArch à la manette pour revenir à
# EmulationStation. Bouton de raccourci = PS (transmis par Moonlight,
# vérifié en direct). Numéros = pilote sdl2 (profil officiel "PS5
# Controller") : 1 Rond, 4 Share, 5 PS, 6 Options, 9 L1, 10 R1.
#   PS + Rond    : menu RetroArch
#   PS + R1      : sauvegarder    PS + L1   : charger
set_cfg "input_enable_hotkey_btn" "5"
set_cfg "input_menu_toggle_btn" "1"
set_cfg "input_save_state_btn" "10"
set_cfg "input_load_state_btn" "9"
# Quitter : Start + Select, comme partout ailleurs (20/12, demande
# utilisateur ; avant : PS + Options). 4 = INPUT_COMBO_START_SELECT, lu sans
# touche de raccourci. Un seul appui : quit_press_twice en demandait deux.
set_cfg "input_exit_emulator_btn" "nul"
set_cfg "input_quit_gamepad_combo" "4"
set_cfg "quit_press_twice" "false"

# Garde de propriétaire (audit F4, 05/09, même motif qu'init_system.sh) :
# ce chown -R tournait inconditionnellement à CHAQUE boot sur un dossier
# qui contient thumbnails et shaders RetroArch, potentiellement volumineux
# et sur FUSE (/config) — coûteux pour rien une fois déjà correct.
CFG_DIR="$(dirname "${CFG}")"
TARGET_OWNER="${PUID:-1000}:${PGID:-1000}"
CURRENT_OWNER=$(stat -c '%u:%g' "${CFG_DIR}" 2>/dev/null || echo "")
[ "${CURRENT_OWNER}" = "${TARGET_OWNER}" ] || chown -R "${TARGET_OWNER}" "${CFG_DIR}" 2>/dev/null || true
