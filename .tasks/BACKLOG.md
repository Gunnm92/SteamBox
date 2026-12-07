# Backlog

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
