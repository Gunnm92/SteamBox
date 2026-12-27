# Backlog


## TASK-015: Sortir du SSD les fichiers peu utilisés du home (appdata jamais déplacé par le mover Unraid)
**Priority:** P3 | **Tags:** unraid, stockage
**Updated:** 2026-12-20 14:05

Demandé le 20/12, analyse seulement : rien n'a été modifié.

**Problème.** Le home d'`arcade` (`/config`) est dans l'appdata, qui reste sur le SSD. Les fichiers peu sollicités ne descendent donc jamais sur l'array.

**Constat (20/12)**
- Partage `appdata` : `shareUseCache="only"`, pool `cache`. Le mover l'ignore.
- `/config` est monté depuis `/mnt/cache/appdata/steambox` (btrfs), pas `/mnt/user` comme l'écrivent `profiles/unraid-gunnm/compose.override.yml` et `docs/deploiement-unraid.md`. Un fichier déplacé sur l'array **disparaîtrait de `/config`** avec ce montage.
- `Game` (`/userdata`, `/Steam`) est en `shareUseCache="yes"` (cache puis array) : le mover s'en occupe déjà.
- Greffon `ca.mover.tuning` installé, passage le 5 du mois à 3 h 40. Aucun filtre d'âge vu dans sa configuration, à confirmer dans l'interface.
- SSD : 3,8 To, 1,9 To libres. Pas d'urgence.

**Taille du home : 217 Go, environ 900 000 fichiers.** 46 Go n'ont pas été modifiés depuis 30 jours. Le disque est en `noatime` : impossible de savoir ce qui a été *lu* récemment, donc cette mesure ne prouve pas qu'un fichier est inutilisé.

| Dossier | Taille | Nature |
|---|---|---|
| `.local/share/orbitals-launcher/profiles` | 46 Go | une copie d'`Orbitals_code.so` (2,6 Go) par lancement, dans `runs/` |
| `.cache/vodka` | 26,5 Go | cache, 215 000 petits fichiers |
| `.local/share/baloo/index` | 19 Go | index de recherche de Plasma, régénérable |
| `.cache/wsquashfs/shaders` | 12 Go | cache de shaders |
| `.local/share/orbitals-launcher` (reste) | 9,6 Go | cache de shaders, 316 000 fichiers |
| `.local/share/Steam/steamapps/shadercache` | 9 Go au moins | cache de shaders |
| `.wine/drive_c` | 9,7 Go | prefix par défaut, surtout ancien |
| `.emulationstation/themes` | 7,6 Go | ancien, lu par EmulationStation |
| `.local/share/wsquashfs/saves` | 6,2 Go | sauvegardes et prefixes |
| `.config/google-chrome/OptGuideOnDeviceModel` | 4 Go | modèle IA de Chrome, régénérable |
| `.config/heroic` | 2,2 Go | Heroic n'est plus utilisé, sauvegardes à migrer avant |

Le plus gros est donc **régénérable ou en double**, pas « froid » : le mover n'y changerait presque rien.

**Options**
1. **Tout le home sur un partage avec mover** : déconseillé. Il faudrait le monter par `/mnt/user` (shfs). Risques connus ou à craindre : inodes > 2^32 qui cassent les programmes 32 bits (déjà vu avec Lindbergh ; Steam en a), couches hautes d'overlay des `.wsquashfs`, 70 000 liens physiques, bases SQLite, lenteur sur 900 000 petits fichiers, disques réveillés au moindre accès. Le mover travaille par partage, il ne distingue pas les dossiers chauds.
2. **Home sur SSD, dossiers froids sur un partage avec mover** (recommandé) : même principe que `/userdata` et `/Steam`. Candidats : thèmes d'EmulationStation (vers `/userdata/themes`, qui existe), bibliothèque Steam locale (jeux vers `/Steam`), anciennes sauvegardes et archives.
3. **Nettoyage seul** : le meilleur gain immédiat, jusqu'à environ 70 Go (Orbitals, baloo, modèle Chrome), sans toucher à l'architecture.

**Proposition : 3 puis 2.**

**À vérifier avant d'agir**
- Place réelle des copies d'Orbitals : sur btrfs elles peuvent partager leurs blocs (`btrfs filesystem du`).
- Si l'index baloo est utile ; sinon le limiter ou le couper, réglage à mettre dans l'image.
- Que les sauvegardes d'Orbitals ne sont pas dans `runs/`.
- ES avec ses thèmes sur shfs : temps de démarrage, disque en veille.
- Liens ou montages : Docker ne suit pas un lien dont la cible n'est pas montée dans le conteneur.

**Décisions à prendre par l'utilisateur**
- Nouveau partage dédié, ou sous-dossier de `Game` ?
- Suppressions à valider une par une.
- Âge minimal avant déplacement dans Mover Tuning (réglage commun à tous les partages, sauf exception).

**Au passage :** corriger le chemin de `/config` dans la doc et l'override, ou le template Unraid.

### Plan

Fait le 20/12, home de 204 à environ 134 Go :
- 16 copies d'`Orbitals_code.so` supprimées (42 Go) ; dernier lancement, journaux et `save/` gardés. Le lanceur en recrée une à chaque lancement.
- Baloo désactivé et index supprimé (19 Go). Retour : `balooctl6 enable`. Réglage dans `/config/.config/baloofilerc`, pas dans l'image.
- Modèle IA de Chrome supprimé (4 Go) ; Chrome peut le retélécharger.
- Thèmes d'EmulationStation déplacés vers `/userdata/themes` (7,6 Go, TASK-016).

Décision de l'utilisateur le 20/12 : on s'arrête là, tâche gardée pour plus tard, peu de gain restant.

Pistes à la reprise : cache VODKA (25 Go, si GTA 6 n'est plus joué), shaders `.wsquashfs` (12 Go), `.wine` (9,7 Go, à inspecter), Heroic (2,2 Go, sauvegardes à migrer d'abord), puis option 2 si elle garde un intérêt.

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
