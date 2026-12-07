# Backlog

## TASK-001: Steam Big Picture sans gamescope
**Priority:** P2 | **Tags:** steam, wayland
**Updated:** 2026-12-07 18:24

Steam ne reconnaît pas la fenêtre des jeux lancés par un raccourci (Heroic,
wsquashfs) : sons d'interface, et Steam Input garde la manette.

**Cause (22/11) :** Wine 11 ouvre ces jeux en Wayland natif sur wayland-1,
Steam (client X11) ne voit que les fenêtres X11 — réduire Big Picture ne suffit
pas, il navigue encore en fond.

**Contournement actuel :** `steam-bigpicture-launch.sh` impose le pilote x11 de
Wine (perte de l'affichage Wayland natif dans cette session).

À faire : trouver une solution définitive qui garde Wayland.

### Plan

Test du 07/12 sous Moonshine (appli « Steam Big Picture », compositeur ferriscope v0.4.0) :
- Steam ne gère toujours pas Wayland : seule son interface CEF peut passer en Wayland (`--ozone-platform=wayland`). Le suivi des fenêtres de jeu reste X11.
- Les jeux wsquashfs passent par Proton (umu), qui reste en X11 sans `PROTON_ENABLE_WAYLAND=1` : Steam les reconnaît (FC 27 : WaitingGameWindow → Completed). Le problème ne touche que les Wine 11 sans Proton (tkg).
- Forcé en Wayland, FC 27 était tué au bout de 15 s (`wp_color_manager_v1`) : corrigé par ferriscope 0.5.1 (moonshine-ds ds5.5, TASK-010).

Suite du 07/12 (moonshine-ds ds5.6) :
- En Wayland natif, couleurs criardes et pas de HDR : la couche WSI de ferriscope écrasait le pass-through de Wine (moonshine-ds TASK-012, PR hgaiser/ferriscope#7). Corrigé dans la ds5.6 : FC 27 en Wayland natif, couleurs normales, HDR, Steam garde la partie (Completed, manette activée pour le jeu).
- **Wayland par défaut** : `init_moonshine.sh` met `PROTON_ENABLE_WAYLAND=1` à la place de `winewayland.drv=d` (Steam Big Picture et jeux Steam), avec migration d'une config existante (copie `config.toml.avant-wayland`). Appliqué en prod le 07/12 ; pris en compte à la prochaine relance de Moonshine.
- Reste : vérifier un jeu Wine 11 sans Proton (tkg), désormais en Wayland lui aussi (plus de `winewayland.drv=d`).

---
## TASK-005: Un plugin Decky ferme la page des propriétés des jeux dans Steam
**Priority:** P2 | **Tags:** decky, steam, bug
**Updated:** 2026-12-06 23:04

Constaté le 06/12 dans une session Moonshine : la roue des propriétés d'un jeu (Big Picture ou overlay) affiche la page un instant, puis elle disparaît. Pareil sous gamescope. Avec Decky coupé (`/command/s6-svc -d /run/service/svc-decky-loader`, puis Steam relancé), la page reste ouverte. C'est donc Decky.

Decky Loader 3.3.1 est la dernière version stable (la 4.0.0 n'existe qu'en préversion) : le coupable est probablement un plugin. Leurs journaux (`~arcade/.local/var/opt/decky-loader/logs/`) ne montrent aucune erreur à ce moment-là.

**Plugins installés** (`~arcade/.local/var/opt/decky-loader/plugins`) :
- SDH-CssLoader 2.1.3 (thèmes CSS) — suspect n° 1
- decky-steamgriddb 1.8.1 (ajoute des entrées aux pages de jeux) — suspect n° 2
- Decky-Framegen 0.11.15, LetMeReShade 1.8
- Mako 5.0.0, en double (`pluginOrder` le nomme « MAKO - Frame Generation »)

**Méthode :** désactiver les plugins par moitiés. Chaque essai demande de relancer Steam (nouvelle session Moonlight).

---
## TASK-004: Doublons de systèmes dans game-systems.sh
**Priority:** P3
**Tags:** emulation, steambox-games
**Updated:** 2026-12-06 04:36

~10 systèmes sont définis **deux fois** dans `game-systems.sh` (le second
écrase le premier sans prévenir) : `naomi`, `naomi2`, `model3`, `wii`,
`gamegear`, `saturn` (yabause → kronos), `triforce`, `scummvm`, `konamilcd`,
`namco2x6`, `fbneo`.

À corriger avant ou pendant le chantier `steambox-games` (TASK-003) ; le
routeur devra signaler les doublons.

---

## TASK-003: Chantier steambox-games (routeur de jeux en Go)
**Priority:** P3
**Tags:** emulation, steambox-games
**Updated:** 2026-12-06 04:36

Idée du 04/12. Remplacer `game-systems.sh`, `game-launch.sh`,
`es-systems-gen.sh` et les
`game-launch-{arcade,chihiro,lindbergh,namco2x6,ps3,psvita,supermodel}.sh`
(~1 000 lignes de shell) par une application Go qui fait le routage des jeux.
Pas de réécriture de tous les scripts : le reste (s6, sessions, init) reste en
shell.

**Décidé :**
- binaire à part, **`steambox-games`** : wsquashfs-launcher reste générique
  (une simple cible du routeur) ;
- lancement générique (une seule commande dans `es_systems.cfg`), les
  spécificités par paramétrage : table des systèmes dans un fichier de
  configuration (défaut dans l'image, surcharge dans `/config`), pas dans le
  code ; les scripts spéciaux deviennent des étapes réutilisables (monter un
  squashfs, attendre la fin, démonter) ;
- **un seul émulateur par système**, pas de choix dans les menus
  d'EmulationStation pour l'instant ;
- garder le comportement actuel : erreurs claires (`launch-error.sh`),
  `game-launch.log`, fichier d'état lu par `pad-exit-watcher.py`, options
  MAKO de `batocera.conf`, alias de thème ES.

**Proposé, pas encore tranché :**
- code dans le dépôt SteamBox (`tools/steambox-games/`), compilé par une étape
  `golang` du Dockerfile (plutôt qu'un dépôt à part avec releases, comme
  batocera-es) ;
- table en YAML, conventions de Batocera (`es_systems.yml`, clés de
  `batocera.conf`).

**Batocera :** il a déjà l'équivalent (**batocera-launch**, ex-configgen,
`python-src/` de batocera.linux) : ~66 000 lignes de Python, un module par
émulateur qui réécrit sa config (manettes, résolution, options). Pas repris tel
quel : chemins figés en constantes (`/userdata`, `/usr/share/batocera`),
binaires en dur (`/usr/bin/PPSSPP`…), écrit pour les versions d'émulateurs de
Batocera.

**Question ouverte :** la config automatique des manettes par émulateur
manque-t-elle ? Si oui, essai jetable de son module DuckStation (liens
`/userdata` et binaires) avant de décider.

Prérequis lié : TASK-004 (doublons de `game-systems.sh`).

---
