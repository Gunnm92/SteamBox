# SteamBox 🎮

Console de jeu conteneurisée (Unraid ou tout hôte Docker Linux) : **CachyOS + KDE Plasma/KWin
(Wayland) + Steam**, streamée vers **Moonlight** par **Moonshine** (moonshine-ds)
à la résolution et à la fréquence du client, et administrable au navigateur
via **Selkies**.

Successeur d'ArcadeBox (X11) puis Waybox — l'historique complet des
architectures essayées et des raisons de chaque pivot vit en tête de
[Dockerfile.cachyos](Dockerfile.cachyos), et chaque contournement du dépôt
est commenté avec sa date et sa validation (« confirmé en direct »).

---

## Architecture

Le bureau d'administration et le flux de jeu sont séparés :

```
                    ┌────────────────────────── conteneur SteamBox ─────────────────────────┐
                    │                                                                       │
 Navigateur ──────► │ Selkies :6080 (HTTPS) ─► compositeur Selkies (wayland-1)              │
 (admin LAN)        │                            └─ KWin imbriqué (wayland-N) ─► Plasma     │
                    │                                                                       │
 Moonlight ───────► │ Moonshine :47984-48010 ─► son compositeur, une session par client     │
 (jeu)              │      (bac à sable bwrap) ─► Steam, ES, Bureau Plasma, jeux, Proton    │
                    │      └─ DualSense USB par vhci-hcd (USB/IP), repli uhid               │
                    │                                                                       │
                    │ s6-overlay supervise le tout (voir root-cachyos/etc/s6-overlay/)      │
                    └───────────────────────────────────────────────────────────────────────┘
```

- **Bureau d'administration** (`svc-selkies` + `svc-plasma`) : Selkies sert le
  bureau sur `https://<hôte>:6080` (certificat auto-signé dans `~/.config/selkies`, à accepter une fois)
  et fait tourner son propre compositeur (`wayland-1`, encodage NVENC) ;
  **Plasma** s'y imbrique (`startplasma-wayland`, son KWin sur le premier `wayland-N` libre,
  Xwayland à la demande). Le bureau prend la taille de la fenêtre du
  navigateur en pixels CSS (HiDPI coupé : 1920x1080 sur un écran 4K à 200 %,
  débit réduit) ; l'interrupteur « HiDPI (Pixel Perfect) » de la barre rend la
  pleine définition, pour jouer. Le pointeur est peint par KWin dans l'image (un seul pointeur,
  animations de Plasma comprises). La barre de Selkies (en haut) démarre
  cachée : **Ctrl+Maj+M** l'affiche ou la cache. L'environnement de la session (`DISPLAY`, `WAYLAND_DISPLAY`,
  bus, `XAUTHORITY`) est publié dans `$XDG_RUNTIME_DIR/steambox-desktop-session.env`.
  Sert à l'administration (fichiers, réglages, lancement manuel des apps),
  ou de stream web direct, **son compris** : Selkies capture le puits virtuel
  `selkies` (créé par pipewire-pulse, sortie par défaut). Le micro du
  navigateur est coupé (il changerait la sortie par défaut du bureau). Les
  sessions Moonlight ont leur propre serveur Pulse (celui de Moonshine) et ne
  touchent pas au son du bureau.
- **Sessions Moonlight** (`svc-moonshine`) : voir la section suivante.
- **Xwayland** : `/tmp/.X11-unix` est recréé en `1777` au démarrage (sans le
  sticky bit, KWin refuse ses sockets X). Le KWin imbriqué du **Bureau Plasma**
  de Moonshine passe par [kwin-launch.py](root-cachyos/scripts/kwin-launch.py),
  qui prépare les sockets X comme `kwin_wayland_wrapper` tout en gardant un
  nom de socket Wayland fixe, et ne juge un affichage occupé que si son socket
  répond (les PID des verrous ne veulent rien dire dans le bac à sable).

## Moonshine (serveur de streaming)

Depuis le 02/12, Moonlight se connecte à **Moonshine**, version
[moonshine-ds](https://github.com/Gunnm92/moonshine-ds) (release récupérée au
build, `MOONSHINE_DS_TAG`), lancé par `svc-moonshine` ; Sunshine a été retiré
de l'image le 07/12. Moonshine fait son propre compositeur (une session à la
résolution et à la fréquence du client), son serveur Pulse, sa découverte mDNS
et son bac à sable (bubblewrap) : ni dongle HDMI ni Avahi. La DualSense du
client devient une vraie DualSense **USB** par USB/IP (vhci-hcd : haptiques HD,
haut-parleur, gâchettes ; le oneshot `init-vhci` ouvre `attach`/`detach` au
groupe `input`), avec repli uhid ; sans le passage en USB, les jeux à
`libScePad` de 2022 (F1 22…) ignorent la manette. Steam Input marche sans CUSE
(vrai `/dev/uinput` donné au bac à sable).

| | |
|---|---|
| Configuration | `/config/.config/moonshine/config.toml`, écrite par [init_moonshine.sh](root-cachyos/scripts/init_moonshine.sh) si absente, modifiable depuis le panneau web (port `47990`) |
| Applications | **Bureau Plasma** (KWin imbriqué + plasmashell, [moonshine-desktop.sh](root-cachyos/scripts/moonshine-desktop.sh)), **Steam Big Picture**, **Mode SteamOS (Gamescope)** (`moonshine-gamescope`), **EmulationStation**, et les jeux Steam installés (scanner) |
| Bus de session | chaque appli passe par [moonshine-app.sh](root-cachyos/scripts/moonshine-app.sh) (`dbus-run-session` dans le bac à sable) : les services D-Bus qu'elle active (portail, at-spi, kactivitymanagerd…) démarrent avec son affichage et meurent avec la session. `bus-moonshine` ne sert qu'à Moonshine lui-même |
| Son des applis | chaque appli a son dossier runtime privé (moonshine-ds ds5.3, même sans gestionnaire systemd) : son son va au serveur Pulse de Moonshine, jamais au PipeWire du bureau |
| Clavier | `KEYBOARD_LAYOUT`/`KEYBOARD_VARIANT` écrits dans `[compositor.keyboard]` à la création de cette section |
| Journaux | Moonshine : `docker logs`, niveau `MOONSHINE_LOG` (défaut `info` ; `info,moonshine=debug` pour diagnostiquer). Applis : `~/.cache/moonshine/<appli>.log` (clés `stdout`/`stderr`, renommés en `.old` au démarrage au-delà de 5 Mo) |
| Docker | `--security-opt systempaths=unconfined` en plus (bac à sable) ; `svc-moonshine` monte un second `/proc` (`/run/fullproc`), sans quoi bwrap échoue sous le runtime nvidia |
| Client | moonlight-qt `ds5-low-latency` pour les haptiques HD et le haut-parleur de la manette |

Jaquettes Moonlight dans le style de Wolf (Games on Whales, MIT) :
`/usr/share/steambox/moonshine/`.

### Steam Remote Play / Steam Link

Lancer **Steam (Steam Link)** depuis le menu du bureau navigateur, puis se
connecter depuis l'appareil. Steam Big Picture s'ouvre dans un gamescope sans
écran, indépendant du navigateur (qui peut être fermé ensuite), à la dernière
résolution et fréquence demandées par un appareil Steam Link (1920x1080 à
120 Hz la première fois).

| | |
|---|---|
| Script | [steam-link-launch.sh](root-cachyos/scripts/steam-link-launch.sh) |
| Changer de résolution ou d'appareil | se connecter une fois, puis relancer le raccourci : il propose de rouvrir la session à la nouvelle taille (Steam est fermé puis relancé) |
| Arrêt | relancer le raccourci (quitter Steam depuis l'appareil ne suffit pas : Steam se relance tout seul) |
| Un seul Steam | la session ferme, après accord, le Steam du bureau ou de Moonlight ; tant qu'elle est ouverte, Steam n'est pas disponible ailleurs |
| Proton | sous gamescope, wsquashfs-launcher remplace Proton-CachyOS choisi par défaut par GE-Proton (écran noir sinon) |
| Journal | `~/.cache/steambox/steam-link.log` |

**Steam (Bureau)** reste utilisable avec Steam Link, mais l'image y a la taille
de la fenêtre du navigateur.

## Contenu de l'image

- **Jeux** : Steam (+ gamescope), Heroic (Epic/GOG/Amazon, AppImage via AppManager), Wine-tkg +
  DXVK + VKD3D-Proton, wsquashfs-launcher (paquets Batocera) avec wine-tkg
  (arcade) et umu (jeux PC ; DualSense et vibration). Les Proton ne sont pas
  dans l'image : `wsquashfs-launcher --setup ge-proton` (Proton par défaut, le
  même au bureau et sous Steam) et `--setup proton-cachyos` les installent dans
  `/config/.local/share/Steam/compatibilitytools.d`, vus aussi par Steam.
- **Génération d'images** : [MAKO Renderer](https://github.com/eugeniosegala/MAKO),
  couche Vulkan (jeux Vulkan, DXVK et VKD3D-Proton, émulateurs en rendu
  Vulkan ; pas l'OpenGL), 64 et 32 bits. Modèle MAKO FG libre, sans DLL
  (modèles LSFG de Lossless Scaling en option avec un `Lossless.dll` à soi,
  en FP32 : `allow_fp16 = false`), upscaling (MAKO Scaler, ou LS1 avec ce
  même DLL) et shaders. Vérifier un DLL : `mako-cli inspect-dll --dll <chemin>
  --ls1 ls1` ou `--lsfg --no-fp16`. Profils dans `mako-ui` (menu « MAKO Renderer
  Configuration »), fichier `~/.config/mako-render/conf.toml` ; MAKO n'agit
  que sur un programme lancé par `mako-launch` ET visé par un profil
  (« Processus associés » : `duckstation-qt`, `retroarch`, `pcsx2-qt`, exe
  Windows…), ou imposé par `MAKO_PROFILE`. Depuis EmulationStation : option
  « Génération d'images (MAKO) » par système (Réglages des jeux >
  Configuration avancée par système) ou par jeu (Options avancées du jeu),
  avec « Profil MAKO » pour imposer un profil.
- **Émulateurs standalone** : Cemu (Wii U), PCSX2, RPCS3, DuckStation, Xemu,
  Xenia, melonDS, PPSSPP, Flycast, Vita3K (PS Vita), DOSBox Staging, ShadPS4,
  Eden (Switch), Dolphin, ScummVM, Lindbergh Loader, Supermodel (Model 3).
  Les AppImage (Cemu, PCSX2, RPCS3, DuckStation, Xemu, Xenia, melonDS, PPSSPP,
  Flycast, Vita3K, ShadPS4, Eden, Lindbergh, Steam ROM Manager) ne sont pas dans
  l'image : elles s'installent avec AppManager dans `~/Applications` (persistant),
  et `/usr/local/bin/<nom>` les lance via `root-cachyos/scripts/appimage-launch.sh`
  (nom du fichier reconnu sans tenir compte de la casse : `shadPS4`, `Xenia Canary`…).
  Si l'une manque, EmulationStation affiche laquelle installer.
- **RetroArch** (paquet du système, à jour à chaque rebuild) + cores (FBNeo,
  MAME, snes9x, mGBA, melonDS, Flycast, Dolphin, PPSSPP, Beetle PSX/PCE,
  mupen64plus…).
- **Frontends** : Steam gamepadui (jeux PC), Batocera EmulationStation (jeux rétro/arcade, entrée Moonlight « EmulationStation »).
- **Bureau** : KDE Plasma (Dolphin avec miniatures (jaquettes des `.wsquashfs` comprises, limite des fichiers distants relevée pour la ludothèque shfs) et accès aux partages réseau `smb://`, Konsole, Kate, Mission Center (gestionnaire de tâches façon Windows : applications, processus, ressources), volume par plasma-pa, pavucontrol pour le volume par canal — dosage du surround —, notifications de Plasma, avatar et nom affiché modifiables dans Paramètres → Utilisateurs (AccountsService gardé dans `~/.local/state/steambox/AccountsService`, nom sauvegardé dès le début de l'arrêt du conteneur et remis au démarrage)), thème GTK, icônes et curseur WhiteSur sombres pour les applis GTK (GTK 2/3/4 et libadwaita),
  disposition clavier : `KEYBOARD_LAYOUT`/`KEYBOARD_VARIANT` pour Moonlight (section `[compositor.keyboard]` de Moonshine) ; le bureau navigateur n'en impose aucune, le navigateur envoyant déjà les caractères tapés (un choix fait dans les Paramètres de Plasma est gardé).
- **Divers** : Steam ROM Manager, Flips, Google Chrome, AppManager (gestion des AppImage).

## Déploiement

Tout ce qui dépend d'une installation (GPU, chemins de l'hôte, clavier,
langue, registre) vit dans un **profil** `profiles/<nom>/` ; le reste du
dépôt est générique.

- **[docs/configuration.md](docs/configuration.md)** — profils et variables
  du conteneur (ludothèque, clavier, langue, GPU).
- **[docs/deploiement-unraid.md](docs/deploiement-unraid.md)** — exemple de
  déploiement réel sur Unraid (profil `unraid-gunnm`) : template, devices,
  Extra Parameters, règles cgroup.

### Build

```bash
make build                 # build local (--load)
make push                  # build + push vers le REGISTRY du profil
                           # (ou PUSH_REGISTRY : même registre en direct sur le LAN)
make push GITHUB_TOKEN=…   # recommandé : évite le rate-limit API GitHub
                           # (~18 requêtes/build, limite anonyme 60/h/IP)
make lint                  # shellcheck + hadolint (via Docker, rien à installer)
```

### Composants précompilés

Rien n'est compilé par `make push` : chaque composant compilé vient de la
release d'un dépôt à part, la dernière par défaut, résolue par le Makefile.

| Composant | Dépôt | Variable |
|---|---|---|
| Batocera EmulationStation + freeimage | [batocera-es](https://github.com/Gunnm92/batocera-es) | `ES_TAG` |
| Moonshine | [moonshine-ds](https://github.com/Gunnm92/moonshine-ds) | `MOONSHINE_DS_TAG` |

`make push ES_TAG=batocera-es-…` revient à une release précédente. Les
archives sont installées par [prebuilt-fetch](root-cachyos/build/prebuilt-fetch).

Une nouvelle version d'ES se publie dans batocera-es (`make check`, puis
`make build && make publish`), puis `make push` ici. À faire aussi si le build
de l'image échoue sur « bibliothèque manquante pour emulationstation » :
CachyOS est une distribution rolling, une bibliothèque peut changer de soname.
batocera-es part de la même base, `cachyos/cachyos-v3:latest`, revérifiée à
chaque build (`--pull`).

`wsquashfs-launcher` n'est pas dans l'image : il vit dans `/config/.local/bin`
(le home persistant), installé par l'installeur de son dépôt, et son updater
le met à jour, pas un redémarrage du conteneur.
Les `.wsquashfs` sont reconnus par leur extension sur le bureau (type
`application/x-wsquashfs`) : un double-clic les ouvre avec le lanceur.

Les systèmes d'arcade PC (segare, segarw, segaalls, segaer, seganu, typex,
typex2, type-x2, nesicax, konamipc, rawthrills, namcoes3, unis, arcadepc,
adrenaline, globalvr) acceptent
aussi, comme le pack RGS, les dumps `.squashfs` / `.windowsloader` :
`game-launch-arcade.sh` les confie au **Windows arcade loader** de RGS
(`arcade-launcher`, émulation des cartes d'E/S, dongles, retour de force), les
`.wsquashfs` restant à `wsquashfs-launcher`. Le loader n'est pas dans
l'image : copier le dossier `system/rgs/emulators/windows-arcade-loader` du
pack RGS dans `/config/.local/share/windows-arcade-loader`, son GE-Proton
(`system/wine/custom/GE-Proton…`) dans son sous-dossier `runners/`, et
adapter `launcher.yaml` (`runners_dir: runners`,
`squashfs_saves: /userdata/saves`).
Ensuite, `docker exec -it -u arcade SteamBox rgs-update` (`rgs-update.sh`,
équivalent de `rgs_upgrade` / `rgs_theme_upgrade` de RGS) le met à jour :
il lit en flux l'archive `update/v43/update.tar.gz` de RGS (seulement si elle
a changé), n'en garde que le loader et son GE-Proton, conserve
`launcher.yaml` (ligne `runner:` alignée sur RGS), `userprofiles/` et les
prefixes extraits, puis synchronise par rclone les thèmes RGS installés
(ckau-book-PixN…, dans `themes/` de la ludothèque, comme Batocera ;
`~/.emulationstation/themes` reste lu). `rgs-update --check` dit s'il y a du neuf ; `loader` ou
`theme` pour une seule partie. Dans EmulationStation, le système RGS
propose « Mise à jour RGS » (`roms/rgs/Mise à jour RGS.steambox`, lancé
par `rgs-update-es.sh` dans un terminal plein écran ; le contenu du fichier
donne les arguments). Fichiers remplacés gardés dans
`~/.local/share/steambox/rgs-backup/`. BIOS et bezels restent à la main.
exaarcadia (jeux PC de la borne Exa-Arcadia, `.wsquashfs` seulement) passe
directement par `wsquashfs-launcher`.

Sega Lindbergh suit la convention Batocera : un dossier par jeu, et un
fichier `<jeu>.game` à côté de l'exécutable (`2spicy/elf/2spicy.game`).
EmulationStation ne liste que ces `.game` ; `game-launch-lindbergh.sh` lance
l'AppImage Lindbergh Loader (2.x) depuis ce dossier, où elle détecte
l'exécutable. Elle lit `lindbergh.ini` (créé en plein écran au premier
lancement s'il manque), pas l'ancien `lindbergh.conf` de Batocera.
Le loader et les jeux sont en 32 bits : sur le partage Unraid (inodes au-delà
de 2^32), ils ne peuvent pas lire les dossiers. Le jeu est donc monté par
fuse-overlayfs (`ino32_t`) ; ses écritures (EEPROM, SRAM, `lindbergh.ini`)
vont dans `~/.local/share/steambox/lindbergh/<jeu>/upper`, la ludothèque
reste intacte. Les exécutables du jeu y reçoivent aussi le droit d'exécution,
souvent absent sur la ludothèque.

## Accès

| Service | Port | Authentification |
|---|---|---|
| Selkies (bureau navigateur, HTTPS auto-signé) | `6080` | aucune par défaut ; `DESKTOP_PASSWORD` active l'authentification basique (identifiant `arcade`) |
| Panneau Moonshine | `47990` | réseaux de `[ui] allowed_networks` (privés par défaut), PIN d'appairage |
| Flux Moonlight | `47984-48010` | appairage Moonshine |
| Découverte Moonlight (mDNS) | `5353/udp` | aucune (annonce seulement : répondeur mDNS de Moonshine) |
| decky-loader | `1337` | écoute sur `127.0.0.1` uniquement (utilisé par Steam, pas joignable du LAN) |

## Modèle de sécurité

**Le conteneur n'est pas une frontière de sécurité.** C'est une console de
salon : les devices d'entrée (manettes, `uinput`, `uhid`) sont ouverts au
groupe `input`, Moonshine pilote vhci-hcd (USB/IP), et le bureau navigateur
n'a pas de mot de passe sauf `DESKTOP_PASSWORD`. `/dev/input`
est un bind mount du répertoire de l'**hôte** : les règles udev du conteneur
(permissions des manettes virtuelles) s'appliquent donc aussi aux
nœuds côté Unraid. Ce qui le
rend acceptable : réseau **LAN uniquement** — aucun de ces ports ne doit être
exposé sur Internet, directement ou via redirection. Pour un accès distant,
passer par un VPN ou un reverse proxy authentifié en amont.

## Structure du dépôt

```
Dockerfile.cachyos          # l'image — historique des architectures en tête
Makefile                    # build/push/run (PROFILE, REGISTRY/IMAGE/TAG/GITHUB_TOKEN/ES_TAG)
docker-compose.yml          # compose générique, complété par l'override du profil
docs/                       # configuration (profils, variables), déploiement Unraid
profiles/
  example/                  # modèle de profil commenté
  unraid-gunnm/             # déploiement réel : override, env, compat wsquashfs
root-cachyos/
  etc/s6-overlay/           # services s6 (selkies, plasma, moonshine, init-vhci…)
  etc/udev/rules.d/         # règles manettes (hidraw fallback)
  scripts/                  # sessions Plasma/KWin, init_*, lanceurs, steambox-env.sh (variables)
  build/                    # outils de build (gh-asset-url, install-appimage, prebuilt-fetch)
  usr/local/bin/            # install driver NVIDIA userspace (matché à l'hôte)
```

## Dépannage express

- **Appli Moonlight qui affiche un écran noir ou se ferme** → journal de
  l'appli dans `~/.cache/moonshine/<appli>.log`, journal de Moonshine dans
  `docker logs` (`MOONSHINE_LOG=info,moonshine=debug` pour plus de détails).
  Une commande d'appli ajoutée à la main doit passer par `moonshine-app.sh`,
  sinon ses services D-Bus démarrent hors du bac à sable, sans affichage.
- **Manette PlayStation détectée mais boutons morts** → vérifier la règle
  cgroup hidraw (`c 240:* rmw` aujourd'hui, majeur dynamique : `grep hidraw /proc/devices` sur l'hôte) et l'existence de
  `/dev/hidrawN` dans le conteneur.
- **Clavier faux (pas AZERTY), presse-papiers muet ou touches non ASCII
  perdues dans le navigateur** → Selkies n'envoie pas les entrées au KWin de
  Plasma. Son journal (`docker logs`) doit dire « Wayland app compositor
  'wayland-N' (auto-detected) » avec le socket de Plasma (celui de
  `steambox-desktop-session.env`). Il ne doit y avoir à la racine de
  `/run/user/<uid>` que `wayland-1` (Selkies) et celui de Plasma : tout autre
  `wayland-N` serait adopté par Selkies au démarrage (vu le 25/11 avec
  l'ancien KWin de streaming ; les sessions Moonshine ont leur propre dossier
  runtime).
- **Bureau navigateur vide ou figé** → `s6-svc -r /run/service/svc-plasma`
  (la session Plasma) ; `svc-selkies` relance aussi Plasma derrière lui.
- **Appli de `~/.config/autostart` jamais lancée** → Plasma lit l'autostart
  XDG lui-même ; une AppImage Qt sans greffon Wayland passe en X11
  (`QT_QPA_PLATFORM="wayland;xcb"` dans la session).
- **SteamBox absent de la liste de Moonlight** (ajout manuel par IP OK) →
  Moonshine s'annonce lui-même (répondeur mDNS, voir son journal) ; le port
  `5353/udp` doit être joignable depuis le LAN.
- **Émulateur Qt (Lichii, Eden…) qui se ferme aussitôt dans Steam gamepadui** →
  journal de l'émulateur : « Failed to initialize Wayland surface ». La session
  gamescope (`steam-gamescope-launch.sh`) force `QT_QPA_PLATFORM=xcb` ; sur une
  image plus ancienne, mettre `QT_QPA_PLATFORM=xcb %command%` dans les options
  de lancement du raccourci.
- **Jeu Wine (.wsquashfs) qui plante aussitôt dans Steam gamepadui** (Unreal :
  « CreateSwapChainResult failed », log Steam : « [Gamescope WSI] Failed to get
  Wayland objects », fenêtre d'erreur visible sur le bureau) → Wine s'était ouvert
  en Wayland sur le bureau au lieu de gamescope. La session
  gamescope a désormais son propre `XDG_RUNTIME_DIR`
  (`/run/user/<uid>/gamescope-session`, liens vers bus, PipeWire, Pulse…, sans
  `wayland-*`) : les jeux passent en X11 dans gamescope. Sur une image plus
  ancienne : `WINEDLLOVERRIDES=winewayland.drv=d %command%` dans les options de
  lancement.
- **Un jeu ne se lance pas depuis EmulationStation** → ES affiche la cause
  (émulateur ou BIOS absent, format non pris en charge…) dans une boîte
  d'erreur : convention Batocera, code de sortie 250 et message dans
  `/tmp/launch_error.log` (`root-cachyos/scripts/launch-error.sh`), doublé
  d'une notification sur le bureau. Détails :
  `$XDG_RUNTIME_DIR/game-launch.log` (commandes) et `game-launch-last.log`
  (sortie du dernier jeu).
- **Alt + F4 ferme le jeu** (clavier, Alt gauche ou droit) : même service
  `svc-pad-hotkeys`, qui lit les claviers dans `/dev/input` pendant une
  partie. Il faut que `arcade` puisse lire ces périphériques (groupe
  `steambox-input`).
- **Start + Select (Options + Share) ferme le jeu**, partout : émulateurs, jeux
  Wine, arcade et RetroArch (PS + Rond y ouvre toujours le menu). S'il ne ferme
  pas le jeu, hors RetroArch → service `svc-pad-hotkeys`
  (journal dans `docker logs`, préfixe `[pad-hotkeys]`) ; le jeu en cours
  est décrit dans `$XDG_RUNTIME_DIR/steambox-game` par `game-launch.sh`.
  Relance manuelle :
  `s6-svc -r /run/service/svc-pad-hotkeys`.
- **Chrome refuse de démarrer** (« profile in use by another computer ») →
  verrou `SingletonLock` d'un ancien hostname, nettoyé à chaque démarrage de
  session depuis le 31/08.

<!-- TASKPLANNER:ATTRIBUTION:START -->
This project uses [TaskPlanner](https://github.com/smekai/taskplanner) for task planning.
<!-- TASKPLANNER:ATTRIBUTION:END -->
