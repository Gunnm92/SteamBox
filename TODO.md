# Reste à faire

Petits chantiers à reprendre, à compléter au fur et à mesure.

## Affichage

- [x] **Bureau navigateur Selkies + Plasma (24/11)** — à valider après le rebuild (liste de la tâche 7 de `docs/superpowers/plans/2026-11-24-selkies-plasma.md`) : un seul pointeur, clavier Mac (« @ », « < », « € », accents), copier-coller, Steam sur le bureau, Moonlight « Desktop » et session Gamescope, relance de `svc-selkies`.
- [x] **Son du bureau navigateur** — réactivé et validé le 25/11 : puits dédié `selkies` créé par pipewire-pulse (`/etc/pipewire/pipewire-pulse.conf.d/50-steambox-selkies.conf`), sortie par défaut hors session Moonlight, capturé par Selkies (`selkies.monitor`). Micro de Selkies coupé : lui seul change la sortie par défaut (il détournerait le son de Sunshine). Limite : pas de son dans le navigateur pendant une session Moonlight.
- [x] **Sunshine en boucle après « Basculer vers le bureau »** — résolu le 25/11 : dans la session Moonlight Gamescope, `os-session-select` ne faisait que tuer Steam ; gamescope fermé sans l'undo du prep-cmd, Sunshine tombé à la réinitialisation de sa capture HDR, KWin de streaming jamais relancé, puis Sunshine en boucle sur « wayland-stream absent ». Désormais `os-session-select` joue `steam-gamescope-session.sh stop`, et `svc-sunshine` le joue aussi à son démarrage si KWin est arrêté. Testé à chaud (les deux cas). Reste : pourquoi Sunshine tombe quand la sortie perd son maître DRM (sunshine-ds).
- [x] **HDR dans la session Steam** — en place le 22/11, validé : HDR détecté dans les jeux, 1440p120. labwc de Sunshine (`svc-labwc-stream`) en DRM sur le dongle HDMI, capture KMS, session Steam = gamescope seul en DRM HDR (bascule par `steam-gamescope-session.sh`), bureau noVNC toujours headless, profil Lua du dongle dans `~/.config/gamescope/scripts/steambox-dummy-hdr.lua` (hors image). Piège : `gamescope -- %command%` dans les options d'un raccourci lance un second gamescope headless, invisible dans la session.
- [x] **Hookshot en HDR (exception)** : écran noir dans la session Steam HDR. Hookshot choisit le format HDR10 `A2R10G10B10`, que la couche Vulkan de gamescope annonce mais que le pilote NVIDIA refuse sur la surface Wayland de gamescope (« Refusing to make swapchain (unsupported VkFormat) … flip: true ») ; le pilote accepte `A2B10G10R10` et `R16G16B16A16_SFLOAT`, et Hookshot ne se rabat sur aucun. Contournement : `hdr=0` dans `hookshot_options.ini`. En attente d'une correction côté Hookshot.
- [x] **Première connexion Moonlight toujours en échec** (« Mode SteamOS (Gamescope) ») : la session échoue au premier lancement ; en se reconnectant 2-3 s plus tard, ça marche. Cause (journal Sunshine du 23/11, 00:54 et 01:28) : le do-cmd `steam-gamescope-session.sh start` arrête le labwc de Sunshine, puis Sunshine lance gamescope (`detached`) et démarre la capture KMS ~1 s après, avant que gamescope ait allumé la sortie → « Couldn't find monitor [0] », session coupée. À la reconnexion, gamescope tourne déjà (« Mapped 'HDMI-A-1' to kmsgrab monitor index 0 »). Corrigé le 23/11 (à valider en direct après `make push`) : `start` lance gamescope lui-même et attend qu'il affiche une image sur la sortie (`drm-output-fb.py`, 20 s au plus) ; la commande « detached » de l'appli ne fait plus rien si gamescope tourne déjà.

## Manettes

- [x] **DualSense : audio, haptiques HD, gâchettes adaptatives** — résolu le 22-23/11 par le projet `/config/workspace/ds5-usbip` (plan et journal dans `docs/plan.md`). Sunshine vient désormais de la release `sunshine-ds` : à chaque connexion Moonlight il crée une vraie DualSense USB par USB/IP (`vhci-hcd`, parent USB, carte son 4 canaux), que Wine associe à la manette. Haptiques HD de F1 25 et RIDE 6 ressenties sur le client, haut-parleur de la manette transmis (RTP 4 canaux), gâchettes, LED et vibration classique OK, destination RTP automatique, page « DualSense » dans l'interface web de Sunshine, latence côté client ~25 ms (AIBox). Remplace l'étape `sunshine-usb` du Dockerfile (profil `dualsense_usb` de libvirtualhid, 02/10) et l'ancienne piste PipeWire/rapports Bluetooth `0x32`+.
- [x] **Select déclenche aussi Start en jeu** — résolu le 22/11 : relevé SDL, Select envoyait back + clic du pavé tactile (le jeu ouvre son menu sur ce clic). Cause : option Sunshine `ds4_back_as_touchpad_click`, activée par défaut, désactivée dans sunshine.conf (migration v14).
- [x] **`HIDRAW=1` inopérant sur des jeux « compatibles DualSense »** (F1 22, The Devil in Me) — résolu le 02/10 : leurs `libScePad` de 2022 refusent la DualSense **Bluetooth** et n'acceptent qu'une DualSense USB (aujourd'hui fournie par sunshine-ds). wsquashfs-launcher, distribué à part, garde son pont (`dualsense-usb-bridge`, `HIDRAW=1`), qui ne s'active qu'en présence d'une DualSense **Bluetooth** : jamais dans SteamBox.
- [x] **DualSense remplacée par une manette Xbox au hasard** : surtout au lancement, il faut se reconnecter plusieurs fois depuis Moonlight pour retrouver la DualSense. Cause probable (lecture du code de Sunshine 745f95a, `src/input.cpp`, le 23/11) : (1) si un paquet d'état de manette arrive avant le paquet d'arrivée (qui porte le type « PS »), Sunshine crée la manette par le chemin hérité, sans métadonnées → « Gamepad will be Xbox Series controller (default) » ; (2) Sunshine garde la manette virtuelle d'une connexion à l'autre (« retained input sessions », « Rebound retained controller feedback after arrival ») et, à l'arrivée suivante, se contente de la rebrancher sans regarder le type annoncé → l'Xbox survit aux reconnexions tant que la session est reprise. Corrigé le 23/11 par le correctif sunshine-ds `0003` (à valider en direct après release sunshine-ds et `make push` ; à proposer en amont) : une manette créée sans métadonnées, ou retenue avec un autre type, est recréée à l'arrivée (« Recreating controller [0] from its arrival metadata » dans le journal). `gamepad = ds5` n'est qu'un pansement (réglable dans l'interface). À confirmer : la ligne « (default) » dans le journal lors du prochain repli.
- [ ] **Sortie son par défaut rendue à la DualSense** : à chaque déconnexion, Sunshine remet comme sortie par défaut `alsa_output.usb-Sony_…DualSense…` (la sortie par défaut d'avant la session), malgré la priorité minimale de la règle WirePlumber. À vérifier.
- [x] **Fichier `go` d'Unraid** : `modprobe vhci-hcd snd-usb-audio` avant le démarrage de Docker (sans `vhci-hcd`, le montage `vhci_hcd.0` manque et SteamBox ne démarre pas) — à faire côté hôte, voir `docs/deploiement-unraid.md`.
- [x] **Hookshot et la carte son émulée** — validé le 25/11 : ses haptiques HD passent par la sortie SDL « DualSense » à 4 canaux de la DualSense USB/IP (sunshine-ds), avec RenHDrum 0.4.x dans `bin/renhdrum.so`.
- [ ] **Page « DualSense » de Sunshine** (dans sunshine-ds / ds5-usbip) : la rendre plus attrayante (état en direct de la manette, retour visuel des réglages) et renommer « Port vhci », pris pour un port réseau (ex. « Emplacement USB (vhci) »).
- [ ] **Conflit ArcadeBox** : ArcadeBox et SteamBox sont en réseau hôte et partagent les ports Sunshine (47984-48010), le bureau navigateur (6080) et le socket X — ArcadeBox lancé, Sunshine de SteamBox boucle sur « Couldn't bind RTSP server to port 48010 ». Un seul des deux à la fois pour l'instant.

## Outils

- [x] **Application de gestion des wsquashfs (vraie interface graphique)** — terminée (validée le 25/11) : dépôt `wsquashfs-manager` (`/config/workspace/wsquashfs-manager`), conteneur `WS-manager`. Création / modification des `.wsquashfs`, édition des `autorun.cmd`, retouches en place et sauvegardes versionnées ; le lanceur (`wsquashfs-launcher`) reste tel quel. Spec : `docs/wsquashfs-manager.md` du dépôt wsquashfs-launcher.

## Déjà repérés

- [ ] **Steam Big Picture sans gamescope** : Steam ne reconnaît pas la fenêtre des jeux lancés par un raccourci (Heroic, wsquashfs) : sons d'interface, et Steam Input garde la manette. Cause (22/11) : Wine 11 ouvre ces jeux en Wayland natif sur wayland-1, Steam (client X11) ne voit que les fenêtres X11 — réduire Big Picture ne suffit pas, il navigue encore en fond. Contournement : `steam-bigpicture-launch.sh` impose le pilote x11 de Wine (perte de l'affichage Wayland natif dans cette session). Solution définitive à trouver pour garder Wayland.

## Passage à moonshine-ds (noté le 02/12)

moonshine-ds = Moonshine + DualSense USB/IP (release
https://github.com/Gunnm92/moonshine-ds/releases/tag/v0.20.0-ds5.2, détails et
pièges Docker dans `docs/plan.md` du dépôt moonshine-ds, branche `dualsense`).
Validé dans un conteneur d'essai issu de l'image SteamBox (`moonshine-test`).

- [x] Steam Input sans CUSE (02/12) : option B retenue. moonshine-ds
  v0.20.0-ds5.2 donne le vrai `/dev/uinput` au bac à sable quand `/dev/cuse`
  manque, et y fait entrer les manettes virtuelles de Steam. Validé avec
  Clair Obscur. Il faut seulement que `/dev/uinput` soit accessible au
  groupe input (déjà fait par `run-test.sh` : `chgrp input` + `chmod 660`).
- [x] Release moonshine-ds dans l'image (02/12) : étape 1a7f du Dockerfile
  (`gh-asset-url`, archive `.tar.gz` hors format `prebuilt-fetch`),
  `MOONSHINE_DS_TAG` résolu par le Makefile. Groupe `moonshine` (arcade).
- [x] Service `svc-moonshine` (02/12, comme `moonshine-ds/test-local/run-test.sh`) :
  second `/proc` monté en root (`mount -t proc proc /run/fullproc`, sinon bwrap
  échoue sous le runtime nvidia), groupe input de l'hôte, udevd, lancement en
  arcade, `MOONSHINE_LOG`.
- [x] Choix `STREAM_SERVER=moonshine|sunshine` (02/12, défaut moonshine).
- [x] Avec Moonshine (02/12) : `svc-kwin-stream`, `svc-sunshine` et `svc-avahi`
  dorment (sleep infinity). Restent dans l'image pour Sunshine : `setcap`,
  règle WirePlumber. Ancien point : plus de `svc-kwin-stream`, de dongle HDMI, de `setcap`
  ni de règle WirePlumber `52-ds5-usbip.conf` (le son de la manette passe par
  le serveur Pulse de Moonshine). Selkies/Plasma inchangés.
- [x] Config par défaut `~/.config/moonshine/config.toml` (02/12, `init_moonshine.sh`,
  si absente ; celle de l'essai, avec « Steam DS » en `host_gamepads`, reste) :
  `[stream.control.gamepad] dualsense = "usbip"`, `[ui] allowed_networks`,
  appli Steam Big Picture (+ mode gamescope via `moonshine-gamescope`).
- [x] Modèle Unraid : ajouter `--security-opt systempaths=unconfined` (documenté
  le 02/12 dans `docs/deploiement-unraid.md` et le compose ; reste le template ; déjà
  en place : `--ipc host`, règles cgroup 13/226/240/116 — majeur hidraw
  dynamique, à revérifier après un redémarrage —, uhid, uinput, vhci_hcd.0).
- [x] Applis de Sunshine reprises (02/12) : Bureau Plasma (KWin imbriqué,
  `moonshine-desktop.sh`), Steam Big Picture, Mode SteamOS, EmulationStation.
- [x] Son des jeux SDL3 vers le bureau Selkies (Longshot, 02/12) : sans
  gestionnaire systemd, le bac à sable voyait `pipewire-0` du bureau.
  Contournement : `PIPEWIRE_REMOTE` + `SDL_AUDIO_DRIVER=pulseaudio` dans l'`env`
  des applis ; correctif moonshine-ds (runtime privé sans gestionnaire,
  `launcher.rs`) publié en `v0.20.0-ds5.3` (02/12), validé en direct (plus de
  `pipewire-0` dans le bac à sable). Image vérifiée sur ds5.3 le 04/12 (même
  empreinte de binaire) : contournement retiré d'`init_moonshine.sh` et de la
  config en place.
- [x] moonshine-ds : l'arrêt restait bloqué tant qu'un onglet du panneau web
  était ouvert (« Redémarrer » du panneau bloquait toujours). Corrigé en
  `v0.20.0-ds5.3` (02/12), validé : arrêt immédiat avec une WebSocket ouverte.
- [ ] Haut-parleur de la DualSense dans Longshot : non géré sous Linux
  (`hos_sdl_pad_audio_endpoint` renvoie -1), ticket envoyé avec correctif.
- [ ] Micro de la DualSense en jeu (idée du 02/12, plus tard) : aujourd'hui le
  micro de Moonshine ne vient que du flux navigateur (`session/browser.rs`) ; le
  protocole Moonlight n'a pas de canal pour le micro. Piste :
  - moonshine-ds : une source Pulse par manette, imitée de la carte USB
    (`alsa_input.usb-Sony_…DualSense…`, comme la sortie déjà imitée dans
    `pulse_server`), mise en source par défaut tant que la manette est là ;
    paquets Opus reçus du client sur le canal ENet 8 (nouveau type, p. ex.
    `0x5603`, décodage repris de `audio/microphone.rs`) ; signal « une appli
    enregistre » renvoyé au client ;
  - moonlight-qt : capter l'entrée audio USB du DS5Dongle, encoder en Opus,
    envoyer, annoncer un `featureFlag` ;
  - d'abord vérifier que le dongle expose bien une entrée (`arecord -l` sur le
    client). Limite : les jeux qui cherchent le micro rattaché à la manette
    (et non le micro par défaut) ne le trouveront pas, comme pour le
    haut-parleur de Longshot.
- [ ] Mineur, moonshine-ds : l'avertissement « Sleep inhibit » (`ServiceUnknown`
  sur `org.freedesktop.login1`, avec le conseil « groupe moonshine ») revient à
  chaque démarrage. `check_inhibit` (`src/healthcheck.rs`) interroge logind
  sans regarder `inhibit_sleep = false`. Or il n'y a pas de logind dans
  l'image, exprès. Sans effet sur le streaming. Correctif : ne lancer ce
  contrôle que si `inhibit_sleep` vaut `true`, à mettre dans la prochaine
  release.
- [x] Rappairer Moonlight (certificats propres à Moonshine).
- [ ] Validation : F1 25, God of War, RIDE 6, un jeu Steam Input, HDR,
  latence (`ds5-usbip/tests/latency/measure.py`), petits bips en jeu comparés à
  sunshine-ds.
- [ ] Client moonlight-qt ds5.7 (maintien du flux du dongle) : vaut aussi pour
  sunshine-ds, à vérifier en jeu sous SteamBox actuel.
