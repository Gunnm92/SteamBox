# Déploiement Unraid — référence du template SteamBox

**Source de vérité du déploiement réel** (audit C3, 31/08/2026). Le conteneur
de production est créé par un template Unraid (onglet Docker), pas par
`docker-compose.yml` + `profiles/unraid-gunnm/compose.override.yml` — ces derniers sont
maintenus alignés sur ce document pour le développement. **Toute modification
du template doit être reportée ici et dans le profil `unraid-gunnm`**, et inversement : la dérive est réelle (la règle
cgroup 226 a disparu du template sans signal lors d'un ajout manuel le 31/08).

Extrait de `docker inspect SteamBox` sur le conteneur en production le
31/08/2026.

## Image

```
10.1.1.1:5003/steambox:latest
```

Publiée par `make push` depuis ce dépôt (voir Makefile). Le profil
`unraid-gunnm` envoie l'image en direct au registre sur le LAN
(`10.1.1.1:5003`, HTTP) : par `registry.elfenn.eu`, le trafic fait l'aller-retour
par le routeur (NAT loopback, ~1,7 Mo/s mesuré le 01/11). Depuis le 22/11,
Unraid tire aussi par le LAN (champ Repository du modèle ci-dessus), ce qui
exige dans `/boot/config/docker.cfg` :
`DOCKER_OPTS="--insecure-registry=10.1.1.1:5003"` (vérifier avec
`docker info | grep -A3 "Insecure Registries"`). Ne pas faire pointer
`registry.elfenn.eu` vers `10.1.1.1` (hosts/DNS) : le 443 d'Unraid sert son
propre certificat (`nas.local`) ; Nginx Proxy Manager écoute en 18443.

## Réglages de base

| Champ | Valeur |
|---|---|
| Nom du conteneur | `SteamBox` |
| Hostname | `SteamBox` (stable — un changement invalide des verrous type Chrome `SingletonLock`) |
| Network | `host` (requis : seatd/udev, découverte LAN de Moonshine/Sunshine) |
| Console shell | bash |

## Variables d'environnement

| Variable | Valeur | Rôle |
|---|---|---|
| `PUID` | `99` | UID Unraid standard (`nobody`) |
| `PGID` | `100` | GID Unraid standard (`users`) |
| `TZ` | `Europe/Paris` | |
| `NVIDIA_VISIBLE_DEVICES` | `GPU-993ff90a-304b-da13-1287-c533c1073ab4` | UUID de la RTX 3090 dédiée |
| `NVIDIA_DRIVER_CAPABILITIES` | `all` | NVENC + graphique + compute |
| `GAMES_DIR` | `/home/arcade/games/Batocera` | Ludothèque Batocera (roms/, bios/, saves/ s'en déduisent) — variable seule, aucun montage en plus |
| `KEYBOARD_LAYOUT` | `fr` | Clavier Moonlight (KWin de streaming, Sunshine) ; le bureau navigateur n'en impose aucune |
| `KEYBOARD_VARIANT` | `mac` | AZERTY Mac |
| `LANG` | `fr_FR.UTF-8` | Langue du bureau, d'ES et de Sunshine |
| `LANGUAGE` | `fr_FR:fr` | |
| `LIBVA_DRIVER_NAME` | `nvidia` | VA-API via nvidia-vaapi-driver |

**À ajouter au template avant de déployer une image postérieure au
25/09/2026** : ces valeurs étaient figées dans l'image jusque-là. Sans elles,
l'image générique démarre en QWERTY, en anglais, et cherche les ROMs sous
`/config/games/roms` (EmulationStation vide). Même contenu que le fichier
`profiles/unraid-gunnm/env`. Toutes les variables : [configuration.md](configuration.md).

## Volumes

| Hôte | Conteneur | Rôle |
|---|---|---|
| `/mnt/user/appdata/steambox/` | `/config` | Home persistant d'`arcade` (configs, Steam, Sunshine). **Jamais** `/mnt/user/appdata/arcadebox` (structure incompatible) |
| `/mnt/user/Game` | `/config/games` | Bibliothèque de jeux complète, dont `Batocera/` (ROMs, BIOS, saves — accessible aussi via `/home/arcade/games/Batocera`, `/home/arcade` étant un symlink vers `/config`) — **ne jamais `chown -R`** (centaines de milliers de fichiers, voir init_system.sh) |
| `/mnt/user/Download/` | `/config/Downloads` | |
| `/dev/input/` | `/dev/input/` | Bind du **répertoire** entier : les périphériques uinput créés par Sunshine à chaque connexion apparaissent dynamiquement |

## Devices

| Device | Rôle |
|---|---|
| `/dev/fuse` | wsquashfs-launcher (squashfuse / fuse-overlayfs) |
| `/dev/uinput` | Clavier/souris virtuels Sunshine |
| `/dev/uhid` | Manettes virtuelles Sunshine (libvirtualhid — rumble, tactile/gyro) |

`/dev/dri` n'est **pas** listé : injecté par le runtime nvidia via
`NVIDIA_VISIBLE_DEVICES`.

## Extra Parameters

```
--runtime=nvidia --ipc=host --shm-size=2g
--cap-add=SYS_NICE --cap-add=SYS_ADMIN --cap-add=NET_ADMIN
--ulimit nice=40 --ulimit stack=8388608
--group-add=71
--device-cgroup-rule='c 13:* rmw'
--device-cgroup-rule='c 226:* rmw'
--device-cgroup-rule='c 240:* rmw'
--device-cgroup-rule='c 116:* rmw'
-v /sys/devices/platform/vhci_hcd.0:/sys/devices/platform/vhci_hcd.0:rw
--security-opt apparmor=unconfined --security-opt seccomp=unconfined
--security-opt systempaths=unconfined
```

**systempaths=unconfined (02/12, Moonshine)** — le bac à sable de Moonshine
(bubblewrap) monte son propre `/proc` ; Docker masque sinon une partie de
`/proc` et `/sys` et le noyau le refuse. Le runtime nvidia masque encore
`/proc/driver/nvidia/params` : `svc-moonshine` monte en plus un `/proc`
complet dans `/run/fullproc`. Sans effet sur Sunshine (`STREAM_SERVER=sunshine`).

**NET_ADMIN (audit live, 05/09)** — sans elle, udevd (pourtant root) ne peut
pas rediffuser un uevent vers les écouteurs libudev après traitement d'une
règle (ce groupe de multicast netlink est gardé par capacité côté noyau,
indépendamment de l'UID). Confirmé en direct pendant une vraie session :
boucle continue et rapide de "Failed to broadcast event to libudev
listeners: Operation not permitted" pour chaque device de la manette
virtuelle tant qu'un client Moonlight reste connecté — consomme des cycles
CPU en continu sans jamais aboutir. N'affecte pas la création des devices
elle-même (mknod/permissions, déjà traitée par udevd avant cette étape),
mais mérite d'être ajoutée à la prochaine recréation du conteneur.

**`--ulimit stack=8388608` (30/09, à ajouter au template)** — Docker sur
Unraid donne aux conteneurs une pile **illimitée** ; Linux passe alors à la
disposition mémoire « legacy » (bibliothèques vers `0x14…` au lieu de
`0x7f…`). Conséquences constatées : proton-cachyos ne démarre pas (son
émulation seccomp tue les processus enfants chargés sous
`0x7001_0000_0000` : `wineboot` en SIGSYS), et les jeux 32 bits sous
wine-tkg n'obtiennent plus leurs grosses réservations mémoire (GTI Club,
450 Mo). Les services de session (Plasma, KWin, Sunshine) et wsquashfs-launcher
ramènent déjà la pile à 8 Mo ; ce paramètre l'applique à tout le conteneur.
Vérification : `docker exec SteamBox bash -c 'ulimit -s'` doit afficher
`8192`.

**`--ulimit nice=40` (audit 22/09, à ajouter au template)** — sans elle,
les threads d'encodage de Sunshine tournent en priorité normale : Sunshine
vide son set de capacités effectif après son initialisation, donc la
capacité de fichier `cap_sys_nice` posée sur son binaire ne lui sert
jamais (vérifié en direct : `CapEff: 0`, 18 threads en nice 0,
`setpriority failed for nice -15/-10` en continu dans `sunshine.log`). Avec
cette limite, n'importe quel process du conteneur peut descendre jusqu'à
nice -20 sans privilège. Vérification après recréation :
`grep "setpriority failed" /config/.config/sunshine/sunshine.log` ne doit
plus rien renvoyer pour la nouvelle session.

Justification des règles cgroup — **toutes sont requises** :

- `c 13:*` — `/dev/input/*` (clavier/souris/manettes, réels et virtuels).
- `c 226:*` — `/dev/dri/*`. Redondante avec le runtime nvidia mais gardée
  explicite : c'est elle qui a silencieusement disparu du template le 31/08.
- `c 240:*` — `/dev/hidraw*`. Sans elle, Steam Input ne reçoit **aucun
  bouton** des manettes PlayStation (DualShock/DualSense) alors que Sunshine
  les détecte — vécu le 31/08. Fonctionne de pair avec la règle udev
  `99-steambox-hidraw-fallback.rules` de l'image (mknod explicite du nœud).
  **Majeur dynamique** : 242 jusqu'au redémarrage d'Unraid du 01/12, 240
  depuis (règle périmée → `EPERM` sur hidraw, jeux en XInput, vibration
  classique seule). À revérifier après chaque redémarrage :
  `grep hidraw /proc/devices`.
- `c 116:*` (22/11) — `/dev/snd/*`. Carte son de la DualSense USB émulée
  par ds5-usbip (haptiques HD des jeux). Nœuds créés par la règle udev
  `99-steambox-snd-fallback.rules` de l'image, pour une carte branchée après
  le démarrage du conteneur.

**DualSense USB/IP (22/11, ds5-usbip / sunshine-ds, puis moonshine-ds le
02/12)** — Moonshine (`dualsense = "usbip"` dans son `config.toml`) comme le
Sunshine de l'image (release de Gunnm92/sunshine-ds) crée une vraie DualSense USB
(HID + carte son 4 canaux) par vhci-hcd, pour les haptiques HD. Prérequis :
- modules chargés **avant Docker**, dans `/boot/config/go` :
  `modprobe vhci-hcd` et `modprobe snd-usb-audio` ; sans vhci-hcd, la source
  du montage `-v /sys/devices/platform/vhci_hcd.0:…:rw` n'existe pas et le
  conteneur ne démarre pas ;
- le oneshot `init-sunshine-ds-vhci` ouvre `attach`/`detach` au groupe
  `input` (visible côté hôte jusqu'au rechargement du module) ;
- Sunshine seulement (Moonshine ne les lit pas : haptiques et haut-parleur
  passent par le flux Moonlight vers moonlight-qt `ds5-low-latency`) :
  variable `LIBVIRTUALHID_DUALSENSE_HAPTICS_RTP=<IP du client>:46100`
  (destination des haptiques) ; `LIBVIRTUALHID_DUALSENSE_RTP_CHANNELS=4`
  (haut-parleur de la manette en plus des haptiques, récepteur en 4 canaux) ;
  `LIBVIRTUALHID_DUALSENSE_USBIP=0` force
  l'ancienne manette uhid.

## Réglages spécifiques au déploiement (`sunshine.conf`)

Ces clés vivent sur `/config` (persistant), **pas** dans le dépôt/l'image —
elles dépendent du réseau/matériel de CE déploiement, pas du projet SteamBox
en général. `init_sunshine.sh` ne les pose jamais automatiquement.

| Clé | Valeur | Rôle |
|---|---|---|
| `packetsize` | `1346` | Limite la taille des paquets vidéo/audio pour éviter la fragmentation sur liaison VPN à faible MTU (option native Sunshine, section Network). Ajoutée le 04/09 suite à un écran noir Moonlight en se connectant via un VPN OpenVPN — calcul détaillé dans la doc officielle Sunshine (`packetsize`), ~1346 pour un tunnel OpenVPN layer-2 IPv4 classique. **À adapter/retirer si le réseau/VPN change** ; n'a aucun effet néfaste en LAN direct mais reste une valeur figée pour un cas précis, pas un défaut universel. |

## Points d'attention

- **Politique de redémarrage** : le conteneur inspecté est en `restart: no` —
  après un reboot de l'hôte ou un crash, il ne repart pas seul. Activer
  l'auto-start dans l'interface Unraid si ce n'est pas voulu.
- **Recréation vs redémarrage** : les règles cgroup et devices sont figées à
  la **création** du conteneur — un simple restart ne suffit pas après une
  modification des Extra Parameters, il faut appliquer/recréer.
- **Modèle de sécurité** : le conteneur n'est pas une frontière de sécurité
  (devices en 666, cap SYS_ADMIN) — voir README, section
  « Modèle de sécurité ». Ne jamais exposer ses ports hors du LAN.
