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
| Network | `host` (requis : seatd/udev, découverte LAN de Moonshine) |
| Console shell | bash |

## Variables d'environnement

| Variable | Valeur | Rôle |
|---|---|---|
| `PUID` | `99` | UID Unraid standard (`nobody`) |
| `PGID` | `100` | GID Unraid standard (`users`) |
| `TZ` | `Europe/Paris` | |
| `NVIDIA_VISIBLE_DEVICES` | `GPU-993ff90a-304b-da13-1287-c533c1073ab4` | UUID de la RTX 3090 dédiée |
| `NVIDIA_DRIVER_CAPABILITIES` | `all` | NVENC + graphique + compute |
| `GAMES_DIR` | `/userdata` | Ludothèque Batocera (roms/, bios/, saves/ s'en déduisent) |
| `KEYBOARD_LAYOUT` | `fr` | Clavier Moonlight (`[compositor.keyboard]` de Moonshine, posé une fois) ; le bureau navigateur n'en impose aucune |
| `KEYBOARD_VARIANT` | `mac` | AZERTY Mac |
| `LANG` | `fr_FR.UTF-8` | Langue du bureau et d'ES |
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
| `/mnt/user/appdata/steambox/` | `/config` | Home persistant d'`arcade` (configs, Steam, Moonshine). **Jamais** `/mnt/user/appdata/arcadebox` (structure incompatible) |
| `/mnt/user/Game/Batocera` | `/userdata` | Ludothèque (ROMs, BIOS, saves), même chemin que sous Batocera — **ne jamais `chown -R`** (centaines de milliers de fichiers, voir init_system.sh) |
| `/mnt/user/Game/Steam` | `/Steam` | Bibliothèque Steam |
| `/mnt/user/Download/` | `/config/Downloads` | |
| `/dev/input/` | `/dev/input/` | Bind du **répertoire** entier : les périphériques créés par Moonshine à chaque connexion apparaissent dynamiquement |

`/config/Games` est un simple lien vers `/userdata/roms/win` (raccourci du bureau).
Ne jamais créer à côté un dossier du même nom à la casse près (`/config/games`) :
Razor, un décompresseur des installeurs FitGirl, met son chemin en minuscules et
cherche alors ses fichiers dans l'autre dossier (« archive data corrupted » en fin
d'installation, constaté le 10/12 avec trois versions de Wine).

## Devices

| Device | Rôle |
|---|---|
| `/dev/fuse` | wsquashfs-launcher (squashfuse / fuse-overlayfs) |
| `/dev/uinput` | Clavier/souris virtuels de Moonshine |
| `/dev/uhid` | Manettes virtuelles de Moonshine en repli, sans vhci-hcd (rumble, tactile/gyro) |

### NTSYNC (facultatif)

Wine et Proton récents synchronisent plus vite par `/dev/ntsync`, créé par un module
du noyau de l'hôte. Dans un terminal Unraid :

```
modprobe ntsync && ls -l /dev/ntsync
```

- `Module ntsync not found` : ce noyau Unraid ne le fournit pas, s'arrêter là.
- Le fichier existe : ajouter `modprobe ntsync` à `/boot/config/go` (chargé avant
  Docker à chaque démarrage), **puis** le device `/dev/ntsync` au conteneur. Dans
  l'ordre inverse, Docker refuse de démarrer SteamBox tant que le fichier manque.

Rien à régler dans les jeux : wine-tkg et les Proton installés s'en servent dès qu'il
est là (`PROTON_NO_NTSYNC=1` dans `ENV=` pour un jeu sous GE-Proton qui ne le supporte pas).

`/dev/dri` n'est **pas** listé : injecté par le runtime nvidia via
`NVIDIA_VISIBLE_DEVICES`.

## Extra Parameters

```
--runtime=nvidia --ipc=host --shm-size=2g
--cap-add=SYS_NICE --cap-add=SYS_ADMIN --cap-add=NET_ADMIN
--ulimit nice=40 --ulimit rtprio=95 --ulimit stack=8388608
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
complet dans `/run/fullproc`.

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
450 Mo). Les services de session (Plasma, KWin, Moonshine) et wsquashfs-launcher
ramènent déjà la pile à 8 Mo ; ce paramètre l'applique à tout le conteneur.
Vérification : `docker exec SteamBox bash -c 'ulimit -s'` doit afficher
`8192`.

**`--ulimit nice=40` (audit 22/09)** — n'importe quel process du conteneur
peut descendre jusqu'à nice -20 sans privilège. Ajoutée pour les threads
d'encodage de Sunshine (qui vidait ses capacités après son initialisation),
retiré le 07/12 ; gardée pour Moonshine et les jeux.

**`--ulimit rtprio=95` et `rt_group_sched=0` (29/12)** — priorité temps réel
de PipeWire (bureau et sessions Moonshine). Il faut **les deux** :
- le noyau d'Unraid est compilé avec `CONFIG_RT_GROUP_SCHED=y` : hors du
  cgroup racine, donc dans tout conteneur, `SCHED_FIFO` est refusé (EPERM),
  même en root avec `SYS_NICE`. Ajouter `rt_group_sched=0` à la ligne `append`
  de l'entrée « Unraid OS » (Main > Flash > Syslinux Configuration), puis
  redémarrer Unraid ;
- `--ulimit rtprio=95` le permet ensuite aux processus sans capacité
  (WirePlumber, clients PipeWire). rtkit n'est pas nécessaire.

Sans cela, PipeWire se rabat sur nice -11. Vérification :
`docker exec -u arcade SteamBox chrt -f 20 true` ne doit rien afficher.

Justification des règles cgroup — **toutes sont requises** :

- `c 13:*` — `/dev/input/*` (clavier/souris/manettes, réels et virtuels).
- `c 226:*` — `/dev/dri/*`. Redondante avec le runtime nvidia mais gardée
  explicite : c'est elle qui a silencieusement disparu du template le 31/08.
- `c 240:*` — `/dev/hidraw*`. Sans elle, Steam Input ne reçoit **aucun
  bouton** des manettes PlayStation (DualShock/DualSense) alors que le serveur
  de streaming les détecte — vécu le 31/08. Fonctionne de pair avec la règle udev
  `99-steambox-hidraw-fallback.rules` de l'image (mknod explicite du nœud).
  **Majeur dynamique** : 242 jusqu'au redémarrage d'Unraid du 01/12, 240
  depuis (règle périmée → `EPERM` sur hidraw, jeux en XInput, vibration
  classique seule). À revérifier après chaque redémarrage :
  `grep hidraw /proc/devices`.
- `c 116:*` (22/11) — `/dev/snd/*`. Carte son de la DualSense USB émulée
  par ds5-usbip (haptiques HD des jeux). Nœuds créés par la règle udev
  `99-steambox-snd-fallback.rules` de l'image, pour une carte branchée après
  le démarrage du conteneur.

**DualSense USB/IP (22/11, ds5-usbip ; Moonshine depuis le 02/12)** —
Moonshine (par défaut, pour un client à haptiques HD) crée une vraie
DualSense USB (HID + carte son 4 canaux) par vhci-hcd, pour les haptiques HD ;
haptiques et haut-parleur passent par le flux Moonlight. Prérequis :
- modules chargés **avant Docker**, dans `/boot/config/go` :
  `modprobe vhci-hcd` et `modprobe snd-usb-audio` ; sans vhci-hcd, la source
  du montage `-v /sys/devices/platform/vhci_hcd.0:…:rw` n'existe pas et le
  conteneur ne démarre pas ;
- le oneshot `init-vhci` ouvre `attach`/`detach` au groupe `input` (visible
  côté hôte jusqu'au rechargement du module) ; sans vhci-hcd utilisable,
  Moonshine retombe sur une manette uhid.

Les variables `LIBVIRTUALHID_DUALSENSE_*` (haptiques par RTP) ne servaient
qu'à Sunshine, retiré le 07/12 : à enlever du template.

## Réglages spécifiques au déploiement (config de Moonshine)

Ces clés vivent sur `/config` (`~/.config/moonshine/config.toml`,
persistant, modifiable depuis le panneau de Moonshine, port 47990), **pas**
dans le dépôt/l'image — elles dépendent du réseau/matériel de CE
déploiement. `init_moonshine.sh` ne les pose jamais automatiquement.

| Clé | Valeur | Rôle |
|---|---|---|
| `[stream.video]` `max_packet_size` | selon le tunnel | Plafonne la taille des paquets vidéo demandée par le client, pour éviter la fragmentation sur liaison VPN à faible MTU (0 = sans plafond). Paquet UDP = valeur + 16 octets ; ex. 1376 pour un MTU WireGuard de 1420 en IPv4. Équivalent du `packetsize = 1346` que `sunshine.conf` avait pour un tunnel OpenVPN (04/09, écran noir Moonlight par VPN). **À adapter si le réseau/VPN change** ; sans effet néfaste en LAN direct. |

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
