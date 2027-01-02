# Done

## TASK-025: Traductions françaises manquantes des paquets de l'image de base (glibc, systemd, tar)
**Priority:** P3 | **Tags:** image, locale
**Updated:** 2027-01-02 17:03

Constaté le 02/01/2027 dans le conteneur : « No such file or directory » reste en anglais. Quatre traductions manquent : glibc (libc.mo), gnulib-l10n, systemd, tar. Ces paquets viennent de l'image de base CachyOS, installée sans traductions, et ne sont réextraits que s'ils sont mis à jour pendant le build.

### Plan

- `Dockerfile.cachyos`, étape 1 : les paquets à qui un `.mo` français manque sont réinstallés, à la version exacte déjà en place et dans le dépôt qui la propose (`core/glibc`…). Réinstallés par leur seul nom, glibc et binutils étaient rétrogradés (cachyos-v3 en retard sur core).
- Simple avertissement si ça échoue : une traduction ne bloque pas un build.
- Essai sur l'image de base dans un conteneur jetable : 5 paquets réinstallés, aucune version changée, « Aucun fichier ou dossier de ce nom ». Pas de build.
- `make lint` : shellcheck OK ; hadolint échoue sur DL3007 (`cachyos-v3:latest`), déjà le cas avant ce changement.
- Effet dans SteamBox au prochain `make push`.

---
## TASK-024: Le français disparaît après une mise à jour de glibc dans le conteneur
**Priority:** P1 | **Tags:** image, locale
**Updated:** 2027-01-02 06:54

Après un `pacman -Syu` dans le conteneur (02/01/2027, 01:46), toute l'interface passe en anglais au redémarrage suivant.

Cause : le Dockerfile compile les locales avec `localedef` sans les inscrire dans `/etc/locale.gen`. Le hook pacman de glibc relance `locale-gen`, qui efface `locale-archive` et ne recrée que les locales inscrites : aucune. `en_US.UTF-8`, langue par défaut de l'image, n'y est pas compilée non plus.

### Plan

- Dockerfile.cachyos, étape 1a2 : en_US et EXTRA_LOCALES inscrites dans /etc/locale.gen, compilées par locale-gen ; le build échoue si l'une manque
- EXTRA_LOCALES réduit à fr_FR : anglais et français seulement, à la demande de l'utilisateur
- docs/configuration.md et profiles/example/env mis à jour
- Conteneur en service réparé de la même façon (sans recréation)
- Vérifié dans un conteneur jetable : les locales survivent à un nouveau locale-gen, comme après une mise à jour de glibc
- Reste : make push pour publier l'image

---
## TASK-023: Priorités de Selkies et WirePlumber refusées, message /proc/0 au démarrage
**Priority:** P3
**Updated:** 2026-12-29 12:30

- `[pixelflux] Thread priority -15 refused` : `runuser` passe par PAM (`pam_limits`), qui remet à 0 les limites `nice` et `rtprio` du conteneur. Même cause pour WirePlumber, sans temps réel.
- `./run: ligne 40: /proc/0/cmdline: Aucun fichier ou dossier` : `svc-moonshine` lit le PID 0 quand il n'y a pas d'ancien bus.

### Plan

- Livré le 29/12 (ba67d31, image `sha256:355c53c51c2f…`) : `svc-selkies` et `svc-wireplumber` par `s6-setuidgid` au lieu de `runuser` ; `svc-moonshine` ne sort plus d'erreur sans ancien bus.
- Vérifié dans SteamBox : fils de Selkies en nice -15, `data-loop.0` de WirePlumber en `FF 83`, messages `pixelflux` et `/proc/0` disparus, bureau navigateur diffusé.
- Laissé : `driverInitFileInfo` (runtime nvidia), systemd, polkit, clavier X11.

---
## TASK-022: Son du bureau : pipewire-pulse et WirePlumber démarrés avant PipeWire
**Priority:** P3
**Updated:** 2026-12-29 12:18

Aux démarrages de 12 h 53 et 13 h 06 le 29/12, `pipewire-pulse` s'est lancé avant que `pipewire` accepte des connexions : le puits « selkies » n'était pas créé (`can't run command load-module`), et WirePlumber s'arrêtait une première fois. Sans gravité : Selkies recrée le puits à l'ouverture du bureau, le son marchait.

### Plan

- Livré le 29/12 (5fe0a6d, image `sha256:b3950afa7a5b…`) : `wait_socket` dans `steambox-env.sh` ; `svc-pipewire` attend le bus de session, `svc-pipewire-pulse` et `svc-wireplumber` attendent `pipewire-0` (15 s au plus, puis s6 relance).
- Vérifié en jetable avec l'ordre de démarrage inversé, puis dans SteamBox au démarrage de 13 h 17 : puits « selkies » créé, aucune erreur de connexion à PipeWire ou au bus.

---
## TASK-020: Moonshine 0.24 : image à jour, DualSense USB par défaut
**Priority:** P2
**Updated:** 2026-12-29 10:21

La DualSense USB est dans Moonshine depuis hgaiser/moonshine#347, active par défaut. L'ancienne valeur `dualsense = "usbip"` écrite par `init_moonshine.sh` n'existe plus : une installation neuve ne lirait pas sa configuration. L'image prend la dernière release `v*-ds*` de Gunnm92/moonshine-ds : la release issue du `main` de hgaiser (5683393) doit être publiée avant `make push`.

### Plan

- Livré le 29/12 : `dualsense = "usbip"` retiré de `init_moonshine.sh` (3f6e602), release `v0.24.0-ds6` de moonshine-ds, puis `make push` : image `sha256:807048234e0d…`, binaire Moonshine vérifié dans la couche envoyée.
- Image d'avant : `sha256:4e79d87987bf9c93b5b508b67b7890b00dbb393a5b110b4d59b21b1b25aa9f54` (sans tag, récupérable tant que le registre n'est pas nettoyé).
- Reste à recréer le conteneur dans Unraid ; essais en jeu suivis dans moonshine-ds, TASK-023.

---
## TASK-019: Steam Link : session à part, à la dernière résolution demandée par le client
**Priority:** P2 | **Tags:** steam-link, gamescope, selkies
**Updated:** 2026-12-29 02:26

Demandé le 29/12. Steam Link passe par « Steam (Bureau) » sur le Plasma de Selkies, et l'image ne s'affiche pas correctement.

**Causes (journaux des essais iPad du 29/12, 2 h 13 à 2 h 18)**
- Steam capture le bureau entier, qui a la taille de la fenêtre du navigateur : l'iPad demande 2732x2048, Steam envoie 1550x918.
- À l'ouverture du menu Steam, Steam ne capture plus que la fenêtre du menu (`MainMenu`, 960 px de large) : `setting capture size 960x1080` à chaque ouverture.

**Décisions de l'utilisateur**
- La session prend la résolution demandée par Steam Link à la connexion.
- Démarrage à la demande, par un raccourci.

### Plan

- Livré : raccourci « Steam (Steam Link) » (`steam-link-launch.sh`), Steam dans `gamescope --backend headless -e`, à la dernière résolution demandée par un appareil (journaux de Steam). Changer de taille = relancer le raccourci (choix de l'utilisateur, 29/12).
- Abandonné : KWin invisible (`--virtual`) avec résolution à chaud. Steam y réduisait l'image à la fenêtre de son menu, même sans les options du Steam Deck ; Star Wars Galactic Racer y plantait (Proton-CachyOS et GE-Proton).
- Validé sur l'iPad (29/12) : flux 1920x1080 à 119 images/s, Galactic Racer (jusqu'à 7 min 30) et God of War Ragnarök sans plantage ; session rouverte par le lanceur, flux reçu en 2732x2048.
- `kwin-launch.py` : recherche d'un affichage libre sans blocage (défaut antérieur, trouvé pendant les essais).
- Dockerfile (raccourci), README. Dans l'image au prochain `make push`.

---
## TASK-018: GE-Proton en priorité partout (run-exe, documentation)
**Priority:** P1 | **Tags:** proton, shaders
**Updated:** 2026-12-27 09:11

Demande du 27/12/2026 : proton-cachyos sur le bureau et GE-Proton sous Steam, chaque changement de Proton relance le calcul des shaders. GE-Proton en priorité partout. Le choix pour les jeux est dans wsquashfs-launcher (tâche du même jour dans son dépôt) ; ici : `run-exe.sh`, README, commentaires du Dockerfile.

### Plan

Fait le 27/12 : `run-exe.sh` prend le GE-Proton le plus récent, puis proton-cachyos ; `proton.conf` l'emporte toujours (4 cas essayés avec un faux umu, shellcheck OK). README et commentaire du Dockerfile à jour. Effectif au prochain `make push`. Les jeux `.wsquashfs` dépendent de TASK-055 de wsquashfs-launcher.

---
## TASK-017: Masquer vkcube et vkcubepp du menu du bureau
**Priority:** P3
**Updated:** 2026-12-21 22:26

vulkan-tools 1.4.370 (17/12) installe désormais vkcube.desktop et vkcubepp.desktop : deux entrées « Vulkan Cube » sont apparues dans le menu après le build du 20/12. Garder les commandes (diagnostic Vulkan), masquer seulement les raccourcis avec NoDisplay=true.

### Plan

Fait : Dockerfile.cachyos ajoute NoDisplay=true à vkcube.desktop et vkcubepp.desktop (fichier absent ignoré, NoDisplay existant forcé à true), avant update-desktop-database. sed testé sur des copies, make lint OK. Appliqué aussi dans le conteneur en cours (kbuildsycoca6). Commandes vkcube/vulkaninfo conservées.

---
## TASK-016: Thèmes d'EmulationStation dans /userdata/themes, comme Batocera
**Priority:** P3 | **Tags:** emulationstation, stockage
**Updated:** 2026-12-20 14:01

Les thèmes (7,6 Go) sont dans `~/.emulationstation/themes`, donc dans l'appdata, hors du mover. Batocera les lit dans `/userdata/themes` (`#if BATOCERA` dans `Paths.cpp`) ; notre build accepte le même chemin par `emulationstation.ini` (`themes=…`).

### Plan

Fait le 20/12 :
- `THEMES_DIR` (`GAMES_THEMES_DIR`, défaut `$GAMES_DIR/themes`) dans `steambox-env.sh`, suivi par `es-systems-gen.sh` et `rgs-update.sh` (`~/.emulationstation/themes` reste lu, prioritaire).
- `init_emulationstation.sh` écrit `emulationstation.ini` : `themes=` et `root=` (sinon `root` passerait à `/config`).
- 7 705 fichiers copiés, comparés octet par octet, originaux retirés. Scripts posés dans le conteneur en place.
- Vérifié : ES hors écran affiche ckau-book-PixN depuis `/userdata/themes`, `es_systems.cfg` inchangé, `rgs-update theme` réel sans écart, sauvegarde rclone entre volumes.
- Reste : `make push` par l'utilisateur, essai en session Moonlight.

---
## TASK-014: Start + Select pour quitter un jeu, partout
**Priority:** P2 | **Tags:** manette, retroarch, arcade
**Updated:** 2026-12-20 09:36

Demandé le 20/12 : un seul raccourci de sortie. Le loader d'arcade de RGS utilise déjà Select + Start ; le reste utilisait PS + Start.

### Plan

Fait le 20/12, validé en vrai (RetroArch, arcade, jeux Windows) :
- pad-exit-watcher.py : Start + Select remplace PS + Start ; le loader de RGS (.squashfs, .windowsloader) se ferme lui-même, repli après 10 s.
- init_retroarch.sh : input_quit_gamepad_combo = 4 (Start + Select), PS + Options retiré, quit_press_twice désactivé. PS garde menu et sauvegardes.
- Jeux Windows : le prefix visé avait déménagé le 06/12. game-launch.sh écrit launcher=wsquashfs, le surveillant envoie SIGUSR1 à wsquashfs-launcher (mécanisme de --stop) ; processus Wine restants tués après 30 s. Vaut aussi pour Alt + F4.

---
## TASK-013: Windows arcade loader : jeux .squashfs et manette dans EmulationStation lancée par Moonshine
**Priority:** P1 | **Tags:** arcade, moonshine, manette
**Updated:** 2026-12-20 09:05

Signalé le 20/12 : contrôles muets. Les essais étaient dans l'ES du bureau Selkies : le clavier du navigateur n'atteint pas /dev/input (lu par arcade-launcher) et la manette tactile était déconnectée avant la 2e partie.

Voie à garantir : ES lancée par Moonshine. Son bac à sable (bwrap, NoNewPrivs) empêche fusermount3 de monter le .squashfs : reproduit avec un bac à sable simulé, « fusermount: mount failed: Operation not permitted ». /dev/input n'y contient que les manettes de la session, aucun clavier.

### Plan

Fait le 20/12, validé par Moonlight (lancement, manette, PS + Start, son des vidéos) :
- game-launch-arcade.sh : dans le bac à sable de Moonshine (NoNewPrivs), arcade-launcher lancé par `unshare --user --map-current-user --mount --keep-caps` (fusermount3 y est refusé).
- moonshine-app.sh : pad-exit-watcher.py lancé dans la session d'EmulationStation (svc-pad-hotkeys ne voit ni son runtime privé ni ses PID).
- Dockerfile : vlc-plugin-pulse (VLC n'avait que ALSA → PipeWire, absent du bac à sable). Exige aussi le correctif moonshine-ds TASK-015, installé à chaud : publier la release et passer MOONSHINE_DS_TAG avant le prochain make push.
- Boutons de VF eSports : disposition borne de RGS gardée (choix de l'utilisateur).
- Limites : pas de clavier ni souris pour le loader sous Moonshine ; PS + Start non traité pour ES ouverte depuis « Bureau Plasma » de Moonshine ; pas de musique de fond (/userdata/music absent).

---
## TASK-012: Caches NVIDIA/DXVK invisibles dans le bac à sable pressure-vessel
**Priority:** P1 | **Tags:** nvidia, proton
**Updated:** 2026-12-13 02:26

__GL_SHADER_DISK_CACHE_PATH et DXVK_STATE_CACHE_PATH pointent vers /var/cache/steambox, absent du bac à sable pressure-vessel (umu, Steam Linux Runtime) : vérifié le 13/12, Z:\var\cache n'y contient pas steambox. Le pilote ne garde rien : VODKA/GTA6 recompilait ~45 000 pipelines à chaque lancement, cache nv-shader à 2 Mo. Touche tous les jeux lancés par umu.

### Plan

Fait le 13/12 : Dockerfile.cachyos ENV PRESSURE_VESSEL_FILESYSTEMS_RW=/var/cache/steambox, __GL_SHADER_DISK_CACHE_SIZE 10 Go, __GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1, commentaire de l'audit complété. Testé dans le conteneur (prefix jetable, umu) : Z:\var\cache\steambox visible avec la variable, absent sans. wsquashfs-launcher non concerné (ses propres caches). Effectif au prochain build ; make lint OK, pas de build. gta6 (VODKA) garde son cache /config/.cache/vodka-nvidia.

---
## TASK-011: NGX : copier nvngx_update.exe du pilote pour Proton
**Priority:** P2 | **Tags:** nvidia, dlss
**Updated:** 2026-12-13 01:54

install-nvidia-userspace.sh ne copie que nvngx.dll/_nvngx.dll dans nvidia/wine. Proton y cherche aussi nvngx_update.exe (présent dans le .run 620.85.02, manifeste WINE_LIB MODULE:ngx). Sans lui : « Error while copying ... nvngx_update.exe » au premier lancement d'un prefix et « NGX Updater not available. OTA downloads are disabled » côté Streamline (vu avec VODKA le 13/12).

### Plan

Fait le 13/12 : install-nvidia-userspace.sh copie aussi nvngx_update.exe (présent dans le .run 620.85.02) ; need_dlss se déclenche s'il manque, repère .sans-nvngx_update si un .run ne le fournit pas (pas de retéléchargement à chaque démarrage). Appliqué dans le conteneur en root : fichier posé, second passage « rien à faire ». Copié aussi dans le prefix VODKA. Pas de build.

---
## TASK-005: Manette vue deux fois par Steam sous Moonshine : chaque appui est doublé (propriétés des jeux inaccessibles)
**Priority:** P2 | **Tags:** moonshine, steam, manette, bug
**Updated:** 2026-12-11 17:58

Dans une session Moonshine, impossible d'ouvrir les propriétés d'un jeu à la manette : le menu de la roue (Big Picture) se referme aussitôt. Constaté le 06/12, attribué à tort à Decky puis à CSS Loader ; reproduit et expliqué le 11/12 : Steam ouvrait la même DualSense deux fois.

### Plan

**Cause :** Steam ouvrait la DualSense par evdev puis par hidraw, donc chaque appui comptait double (37 sur 41 enregistrés). Le 1er ✕ ouvrait le menu, le 2e validait la 1re ligne et le refermait. La manette, créée par Moonshine à la connexion du client, arrivait pendant le démarrage de Steam.

**Correctif :**
- `root-cachyos/usr/local/bin/steam` (remplace le printf du Dockerfile) : avec `-gamepadui`, attend un hidraw Sony utilisable, 3 s au plus.
- `init_moonshine.sh` : `launch_timeout_secs = 0` pour les 3 entrées Steam ; Moonshine gardait le client 2 s avant de créer la manette. Les configs existantes sont à modifier à la main (fait sur SteamBox).

**Vérifié :** 3 démarrages sur 3 avec une seule ouverture (controller.txt, hidraw seul) ; attente de 3,1 s, puis 1,4 s avec le délai à 0. Version finale confirmée à la manette par l'utilisateur. `make lint` OK.

**Essai sans effet :** SDL_JOYSTICK_HIDAPI_PS5=1.

**Non expliqué :** l'utilisateur ne voyait pas le bug sans les thèmes CSS.

---
## TASK-010: Ludothèque sur /userdata, Steam sur /Steam, fin de /config/games
**Priority:** P2
**Updated:** 2026-12-10 19:02

Tous les outils dépendaient de /config/games, et ce dossier à côté du lien /config/Games faisait échouer les installeurs FitGirl (Razor met son chemin en minuscules).

### Plan
- Montages : Game/Batocera → /userdata (GAMES_DIR), Game/Steam → /Steam.
- 3 444 chemins convertis dans 42 fichiers (sauvegarde : /config/.sauvegarde-userdata-20261210) ; lien Games gardé vers /userdata/roms/win ; /config/games supprimé.
- Vérifié : Razor réussit par Games ; identifiants des 318 raccourcis Steam inchangés. Heroic non converti, sauvegardes à migrer depuis Game/Prefix.

---
## TASK-002: À valider après le prochain make push
**Priority:** P1 | **Tags:** validation
**Updated:** 2026-12-07 22:07

Points à vérifier une fois l'image reconstruite par `make push` (notés le 04/12) :

- [ ] Nom affiché de Plasma gardé après la recréation du conteneur. L'avatar est bien gardé (validé le 07/12), mais pas le nom : la sauvegarde de `cont-finish.d` passait après le SIGKILL de Docker. Corrigé par TASK-006 (oneshot `save-accountsservice`). Pour valider : régler le nom, recréer le conteneur, vérifier `~/.local/state/steambox/AccountsService/realname`, puis recréer une seconde fois et vérifier le nom dans Paramètres → Utilisateurs.

Déjà fait :
- miniatures des `.wsquashfs` dans Dolphin validées le 05/12 (ligne `Exec` corrigée dans wsquashfs-launcher 48b20ce, binaire publié avec son sha256 ; arrive par la mise à jour du lanceur, pas par l'image) ;
- moonshine-ds v0.21.0-ds5.4 validée en jeu le 07/12, sans souci particulier.

### Plan

Validé (07/12, après le make push du soir) :
- Nom affiché de Plasma gardé après recréation du conteneur (confirmé par l'utilisateur ; `realname` = « Arcade », remis dans le compte au démarrage) — correctif TASK-006.
- Avatar gardé (07/12), miniatures .wsquashfs dans Dolphin (05/12), moonshine-ds ds5.4 en jeu (07/12).

---
## TASK-001: Steam Big Picture sans gamescope
**Priority:** P2 | **Tags:** steam, wayland
**Updated:** 2026-12-07 22:01

Steam ne reconnaît pas la fenêtre des jeux lancés par un raccourci (Heroic,
wsquashfs) : sons d'interface, et Steam Input garde la manette.

**Cause (22/11) :** Wine 11 ouvre ces jeux en Wayland natif sur wayland-1,
Steam (client X11) ne voit que les fenêtres X11 — réduire Big Picture ne suffit
pas, il navigue encore en fond.

**Contournement actuel :** `steam-bigpicture-launch.sh` impose le pilote x11 de
Wine (perte de l'affichage Wayland natif dans cette session).

À faire : trouver une solution définitive qui garde Wayland.

### Plan

Fait (07/12) :
- Big Picture et jeux Steam en Wayland natif par défaut sous Moonshine (PROTON_ENABLE_WAYLAND=1, migration dans init_moonshine.sh, commit 62a1b77) ; Steam garde la partie (FC 27 : Completed, manette au jeu), HDR et couleurs corrects depuis moonshine-ds ds5.6 (ferriscope 0.5.1 + couche WSI corrigée).
- Contournement X11 (steam-bigpicture-launch.sh, winewayland.drv=d) retiré avec Sunshine (TASK-009).
- Non vérifié, jugé inutile par l'utilisateur : un jeu Wine 11 sans Proton (tkg) dans Big Picture.

---
## TASK-004: Doublons de systèmes dans game-systems.sh
**Priority:** P3 | **Tags:** emulation, steambox-games
**Updated:** 2026-12-07 22:00

~10 systèmes sont définis **deux fois** dans `game-systems.sh` (le second
écrase le premier sans prévenir) : `naomi`, `naomi2`, `model3`, `wii`,
`gamegear`, `saturn` (yabause → kronos), `triforce`, `scummvm`, `konamilcd`,
`namco2x6`, `fbneo`.

À corriger avant ou pendant le chantier `steambox-games` (TASK-003) ; le
routeur devra signaler les doublons.

### Plan

Fait (07/12) :
- 11 premières définitions retirées de game-systems.sh (fbneo, gamegear, konamilcd, model3, namco2x6, naomi, naomi2, saturn, scummvm, triforce, wii) ; les secondes, voulues et commentées, restent. Table chargée identique avant/après (148 systèmes) : aucun changement de comportement.
- `make lint` échoue désormais si une clé SYSTEMS[...] est définie deux fois (vérifié sur une copie avec doublon) ; --help à jour.
- Reste pour TASK-003 : le futur routeur devra garder ce contrôle.

---
## TASK-009: Suppression de Sunshine : Moonshine seul serveur de streaming, scripts revus pour Moonshine
**Priority:** P1
**Updated:** 2026-12-07 21:44

Décision utilisateur du 07/12 : Moonshine fonctionne très bien, Sunshine (sunshine-ds, KWin de streaming, dongle HDMI, Avahi, STREAM_SERVER) est retiré de l'image. Revoir au passage les scripts restants pour Moonshine.

### Plan

Fait (07/12) :
- Retirés : svc-sunshine, svc-kwin-stream, svc-avahi, init_sunshine.sh et les scripts propres à Sunshine (stream-exec, set/reset-resolution, steam-bigpicture-launch, steam-gamescope-session, drm-output-fb, steam-link-launch, kde-settings, stop-*), paquets sunshine/avahi, SUNSHINE_DS_TAG, STREAM_SERVER/STREAM_OUTPUT/AVAHI_INTERFACE, entrées Steam Link et Réglages de l'écran.
- Gardés pour Moonshine : oneshot init-vhci (attach/detach vhci-hcd au groupe input), 52-ds5-usbip.conf (WirePlumber), jaquettes déplacées dans /usr/share/steambox/moonshine (chemins migrés par init_moonshine.sh), sunshine-desktop.sh → moonshine-desktop-session.sh.
- init_moonshine.sh : KEYBOARD_LAYOUT/VARIANT écrits dans [compositor.keyboard].
- Scripts restants relus (steambox-env, os-session-select, steam-gamescope-launch, svc-*), README, docs, compose, profil Unraid mis à jour ; make lint OK.
- À faire après make push : retirer LIBVIRTUALHID_* du template Unraid, /config/.config/sunshine, rappairage inutile (Moonshine déjà en place).

---
## TASK-008: Applis Moonshine : bus de session privé dans le bac à sable (fin de bus-moonshine pour les applis)
**Priority:** P1
**Updated:** 2026-12-07 21:35

Les services D-Bus activés par les applis de Moonshine (Steam, ES…) le sont par bus-moonshine, dont le dbus-daemon tourne hors du bac à sable : ils démarrent sans le runtime privé ni l'affichage de la session et survivent à sa fermeture (at-spi-bus-launcher orphelin constaté le 07/12). Suite de TASK-007.

### Plan

Fait et validé en direct le 07/12 (scripts copiés dans le conteneur, config de prod migrée ; l'image les aura au prochain make push) :
- scripts/moonshine-app.sh : dbus-run-session + dbus-update-activation-environment --all ; services (at-spi, portail, gvfs) dans le bac à sable, rien ne survit à la session.
- init_moonshine.sh : config par défaut et migration (copie .avant-bus) — Big Picture, ES, scanner Steam, Mode SteamOS (lanceur après moonshine-gamescope) ; stdout/stderr de chaque appli en append dans ~/.cache/moonshine/<appli>.log, .old au-delà de 5 Mo au démarrage.
- bus-moonshine gardé pour Moonshine lui-même.
- Son intermittent pendant les essais (6 lancements) : sans lien avec le lanceur → tâche moonshine-ds.

---
## TASK-007: Bureau Plasma Moonshine : écran noir (kactivitymanagerd hors bac à sable)
**Priority:** P1
**Updated:** 2026-12-07 21:14

L'entrée « Bureau Plasma » de Moonshine affiche un écran noir. plasmashell abandonne (« kactivitymanagerd is not running ») : bus-moonshine (dbus-daemon de svc-moonshine) l'active HORS du bac à sable, sans WAYLAND_DISPLAY/DISPLAY → Qt abort (SIGABRT). Le runtime privé de moonshine-ds (ds5.3+) rend de toute façon le socket wayland-plasma invisible pour un service activé dehors.

Second défaut : kwin-launch.py écrit des verrous /tmp/.X<n>-lock avec le PID 2 du bac à sable (/tmp partagé), jamais nettoyés → +2 affichages perdus par lancement.

### Plan

Fait et validé en direct le 07/12 (scripts copiés dans le conteneur, l'image les aura au prochain make push) :
- moonshine-desktop.sh : `dbus-run-session` autour de kwin-launch.py, bus privé à la session dans le bac à sable ; kactivitymanagerd/kded6 y tournent et meurent avec la session.
- sunshine-desktop.sh (mode imbriqué) : `dbus-update-activation-environment --all` avant plasmashell.
- kwin-launch.py : vivacité d'un affichage = son socket X (chemin ou abstrait), pas le PID du verrou ; verrou périmé en lecture seule (monté par Moonshine) réutilisé sans en créer un neuf → plus de fuite de verrous.
- Reste ouvert : tout service activé sur bus-moonshine (Steam Big Picture…) démarre hors du bac à sable et lui survit (constaté : at-spi-bus-launcher orphelin).

---
## TASK-006: Nom affiché de Plasma perdu à la recréation du conteneur
**Priority:** P2 | **Tags:** plasma
**Updated:** 2026-12-07 00:04

Signalé le 07/12 (TASK-002) : l'avatar est gardé après la recréation, pas le nom affiché. Aucun fichier `realname` dans `~/.local/state/steambox/AccountsService`, alors que `cont-finish.d/accountsservice` fonctionne lancé à la main (PATH avec /command).

Cause probable : s6 ne lance `cont-finish.d` qu'après l'arrêt de tous les services (6 couches jusqu'à init-system, sans délai d'arrêt), et Docker envoie SIGKILL au bout de 10 s : la sauvegarde n'a jamais lieu.

### Plan

Fait le 07/12 : oneshot `save-accountsservice` (bundle user, dépend d'init-system), `up` = true, `down` = script `save` qui écrit `realname`. Il part dès le début de l'arrêt. `cont-finish.d/accountsservice` retiré, commentaire d'init-system et README mis à jour. Compilation s6-rc vérifiée dans le conteneur (seul legacy-services en dépend), make lint OK. Reste à valider après make push : régler le nom, recréer deux fois (TASK-002).

---
