# Reste à faire

Petits chantiers à reprendre, à compléter au fur et à mesure. Les points
terminés sont retirés (historique dans git).

## Déjà repérés

- [ ] **Steam Big Picture sans gamescope** : Steam ne reconnaît pas la fenêtre des jeux lancés par un raccourci (Heroic, wsquashfs) : sons d'interface, et Steam Input garde la manette. Cause (22/11) : Wine 11 ouvre ces jeux en Wayland natif sur wayland-1, Steam (client X11) ne voit que les fenêtres X11 — réduire Big Picture ne suffit pas, il navigue encore en fond. Contournement : `steam-bigpicture-launch.sh` impose le pilote x11 de Wine (perte de l'affichage Wayland natif dans cette session). Solution définitive à trouver pour garder Wayland.
- [ ] **À valider après le prochain `make push`** (04/12) : avatar et nom affiché de Plasma gardés après la recréation du conteneur (AccountsService dans `~/.local/state/steambox`, nom remis par init-system ; à refaire une fois, l'ancienne image n'avait pas la sauvegarde). Miniatures des `.wsquashfs` dans Dolphin validées le 05/12 (ligne `Exec` corrigée dans wsquashfs-launcher 48b20ce, binaire publié avec son sha256 ; arrive par la mise à jour du lanceur, pas par l image).

## moonshine-ds

Suivi dans le dépôt : `/config/workspace/moonshine-ds/TODO.md` (validation
de la v0.21.0-ds5.4 après le prochain `make push`, monitoring DualSense,
micro, tests en jeu).

## Chantier plus tard : `steambox-games` (idée du 04/12)

Remplacer `game-systems.sh`, `game-launch.sh`, `es-systems-gen.sh` et les
`game-launch-{arcade,chihiro,lindbergh,namco2x6,ps3,psvita,supermodel}.sh`
(~1 000 lignes de shell) par une application Go qui fait le routage des jeux.
Pas de réécriture de tous les scripts : le reste (s6, sessions, init) reste en
shell.

Décidé :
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

Proposé, pas encore tranché :
- code dans le dépôt SteamBox (`tools/steambox-games/`), compilé par une étape
  `golang` du Dockerfile (plutôt qu'un dépôt à part avec releases, ou
  `Dockerfile.prebuilt`) ;
- table en YAML, conventions de Batocera (`es_systems.yml`, clés de
  `batocera.conf`).

Batocera a déjà l'équivalent (**batocera-launch**, ex-configgen, `python-src/`
de batocera.linux) : ~66 000 lignes de Python, un module par émulateur qui
réécrit sa config (manettes, résolution, options). Pas repris tel quel :
chemins figés en constantes (`/userdata`, `/usr/share/batocera`), binaires en
dur (`/usr/bin/PPSSPP`…), écrit pour les versions d'émulateurs de Batocera.
Question restée ouverte : la config automatique des manettes par émulateur
manque-t-elle ? Si oui, essai jetable de son module DuckStation (liens
`/userdata` et binaires) avant de décider.

À corriger avant ou pendant le chantier : ~10 systèmes définis **deux fois**
dans `game-systems.sh` (le second écrase le premier sans prévenir) : `naomi`,
`naomi2`, `model3`, `wii`, `gamegear`, `saturn` (yabause → kronos),
`triforce`, `scummvm`, `konamilcd`, `namco2x6`, `fbneo`. Le routeur devra
signaler les doublons.
