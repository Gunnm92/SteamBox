# Work Log

Top-level trace of completed work and key decisions. One entry per task moved to Done — newest at top. Keep entries short (3–5 lines); detailed steps stay in each task's `### Plan` in `DONE.md`.

**Entry template** (insert after this header, before existing entries):

```markdown
## TASK-### — YYYY-MM-DD
**What:** One-line summary of what was delivered.
**Decisions:** Key choices made and why (skip if none).
**Outcome:** Result or follow-ups (skip if obvious from What).

---
```

## TASK-025 — 2027-01-02
**What:** Traductions françaises de glibc, systemd, tar, binutils et gnulib-l10n rétablies dans l'image (absentes de la base CachyOS).
**Decisions:** Réinstallation à la version exacte en place : par leur seul nom, glibc et binutils étaient rétrogradés. Simple avertissement en cas d'échec.
**Outcome:** Essayé sur l'image de base, effectif au prochain `make push`. hadolint échoue déjà sur DL3007 (`:latest`), sans rapport.

---

## TASK-024 — 2027-01-02
**What:** Les langues de l'image survivent aux mises à jour de glibc dans le conteneur (un `pacman -Syu` faisait passer l'interface en anglais).
**Decisions:** Locales inscrites dans `/etc/locale.gen` et compilées par `locale-gen`, au lieu de `localedef` seul ; anglais et français seulement (`EXTRA_LOCALES="fr_FR"`).
**Outcome:** Conteneur en service réparé ; étape du Dockerfile rejouée dans un conteneur jetable. Image à publier (`make push`).

---

## TASK-023 — 2026-12-29
**What:** Selkies et WirePlumber gardent les limites de priorité du conteneur ; plus de message `/proc/0` au démarrage de Moonshine.
**Decisions:** `s6-setuidgid` au lieu de `runuser`, dont PAM remet `nice` et `rtprio` à 0.
**Outcome:** Vérifié au démarrage de 13 h 29 : Selkies en nice -15, WirePlumber en temps réel 83, bureau navigateur diffusé.

---

## TASK-022 — 2026-12-29
**What:** `pipewire-pulse` et WirePlumber attendent que PipeWire réponde, PipeWire attend le bus de session (`wait_socket`).
**Decisions:** Attente d'une vraie connexion, comme `svc-plasma` : une dépendance s6 ne garantit pas qu'un service est prêt.
**Outcome:** Vérifié au démarrage de la nouvelle image : puits « selkies » créé, plus d'erreur de connexion au journal.

---

## TASK-020 — 2026-12-29
**What:** Image envoyée avec Moonshine 0.24 (`v0.24.0-ds6`, `main` de hgaiser sans modification) ; `dualsense = "usbip"` retiré de la configuration par défaut.
**Decisions:** La DualSense USB est le comportement par défaut de Moonshine, rien à régler.
**Outcome:** Conteneur à recréer dans Unraid ; essais en jeu dans moonshine-ds, TASK-023.

---

## TASK-019 — 2026-12-29
**What:** Raccourci « Steam (Steam Link) » : Steam dans un gamescope sans écran, à la dernière résolution demandée par l'appareil.
**Decisions:** gamescope plutôt qu'un KWin invisible (menu qui coupait l'image, plantages de Galactic Racer) ; changer de taille = relancer le raccourci.
**Outcome:** Validé sur l'iPad en 1920x1080 et 2732x2048. Dans l'image au prochain `make push`.

---

## TASK-018 — 2026-12-27
**What:** `run-exe` prend le GE-Proton le plus récent, proton-cachyos en repli ; README et Dockerfile à jour.
**Decisions:** Même Proton au bureau et sous Steam, pour ne pas recalculer les shaders ; les jeux dépendent de TASK-055 de wsquashfs-launcher.
**Outcome:** Dans l'image au prochain `make push`.

---

## TASK-017 — 2026-12-21
**What:** Raccourcis « Vulkan Cube » (vkcube, vkcubepp) masqués du menu par NoDisplay=true.
**Decisions:** Ajoutés par vulkan-tools 1.4.370 ; commandes gardées pour le diagnostic Vulkan.
**Outcome:** Appliqué aussi dans le conteneur en cours.

---

## TASK-016 — 2026-12-20
**What:** Thèmes d'EmulationStation (7,6 Go) déplacés de l'appdata vers `/userdata/themes`, comme Batocera.
**Decisions:** `emulationstation.ini` (`themes=`, `root=`) écrit au démarrage plutôt que des liens ou une recompilation ; `rgs-update` et `es-systems-gen` suivent `THEMES_DIR`.
**Outcome:** ES vérifié hors écran avec ckau-book-PixN, `rgs-update theme` lancé pour de vrai. Image à reconstruire.

---

## TASK-014 — 2026-12-20
**What:** Start + Select quitte le jeu partout (RetroArch, émulateurs, arcade, jeux Windows), à la place de PS + Start.
**Decisions:** Jeux Windows fermés par wsquashfs-launcher lui-même (SIGUSR1), plus par le chemin du prefix, qui avait changé le 06/12.
**Outcome:** Validé en vrai par Moonlight.

---

## TASK-013 — 2026-12-20
**What:** Jeux du Windows arcade loader, son des vidéos et PS + Start dans EmulationStation lancée par Moonshine.
**Decisions:** `unshare` imbriqué pour le montage FUSE en bac à sable ; surveillance de la manette dans la session d'ES ; disposition borne de RGS gardée.
**Outcome:** Validé par Moonlight. Le son dépend du correctif moonshine-ds TASK-015 : publier sa release avant le prochain make push.

---

## TASK-012 — 2026-12-13
**What:** caches NVIDIA/DXVK de l image exposés dans le bac à sable pressure-vessel (PRESSURE_VESSEL_FILESYSTEMS_RW), cache NVIDIA 1 → 10 Go.
**Decisions:** garder /var/cache/steambox (choix de l audit) plutôt que /config ; wsquashfs-launcher non concerné.
**Outcome:** effectif au prochain build ; avant, tout jeu umu/Steam recompilait ses pipelines à chaque lancement.

---

## TASK-011 — 2026-12-13
**What:** install-nvidia-userspace.sh copie aussi nvngx_update.exe du .run pour Proton.
**Decisions:** retéléchargement unique pour les conteneurs existants ; repère .sans-nvngx_update si un .run ne le fournit pas.
**Outcome:** appliqué dans le conteneur, l'erreur « NGX Updater not available » de Streamline doit disparaître (vu avec VODKA).

---

## TASK-005 — 2026-12-11
**What:** Propriétés des jeux Steam inaccessibles à la manette : Steam ouvrait la DualSense deux fois, chaque appui comptait double.
**Decisions:** Le lanceur steam attend la manette (3 s au plus) ; launch_timeout_secs = 0 dans Moonshine pour ramener l'attente à 1,4 s.
**Outcome:** 3 démarrages sur 3 avec une seule manette. Decky, CSS Loader et Ferriscope hors de cause ; Mako conservé (pas en double).

---

## TASK-010 — 2026-12-10
**What:** Ludothèque sur /userdata et Steam sur /Steam ; /config/games supprimé, lien Games gardé (cause des échecs FitGirl).
**Decisions:** raccourcis Steam convertis sur place, identifiants inchangés ; Heroic non converti (plus utilisé).
**Outcome:** Razor réussit par Games. Reste : ouvrir Steam et RetroArch pour confirmer, migrer les sauvegardes Heroic.

---

## TASK-002 — 2026-12-07
**What:** Validations d'après make push terminées : nom affiché de Plasma gardé à la recréation du conteneur (TASK-006).

---

## TASK-001 — 2026-12-07
**What:** Steam Big Picture et jeux Steam en Wayland natif sous Moonshine ; contournement X11 retiré avec Sunshine.
**Outcome:** Jeu Wine 11 sans Proton (tkg) non vérifié, jugé inutile.

---

## TASK-004 — 2026-12-07
**What:** 11 systèmes en double retirés de game-systems.sh ; `make lint` refuse désormais tout doublon.
**Decisions:** gardé la seconde définition (celle qui s'appliquait, commentée comme remplaçante) : table effective inchangée.

---

## TASK-009 — 2026-12-07
**What:** Sunshine retiré de l'image (services, scripts, paquets, variables, docs) ; Moonshine seul serveur, scripts restants relus.
**Decisions:** gardés pour Moonshine : init-vhci (USB/IP), règle WirePlumber DualSense, jaquettes (dossier moonshine/, chemins migrés), clavier dans [compositor.keyboard].
**Outcome:** make lint OK ; à valider après make push, LIBVIRTUALHID_* à ôter du template Unraid.

---

## TASK-008 — 2026-12-07
**What:** Applis de Moonshine lancées par moonshine-app.sh (bus de session privé dans le bac à sable) et journalisées dans ~/.cache/moonshine.
**Decisions:** bus-moonshine gardé pour Moonshine seul ; migration des seules commandes d'origine.
**Outcome:** Validé en direct ; son intermittent de Big Picture sans lien, suivi dans moonshine-ds.

---

## TASK-007 — 2026-12-07
**What:** Écran noir du Bureau Plasma de Moonshine réglé : bus de session privé (dbus-run-session) dans le bac à sable, verrous X sans fuite.
**Decisions:** kactivitymanagerd activé par bus-moonshine démarrait hors du bac à sable, sans affichage (SIGABRT) → plasmashell n'affichait rien.
**Outcome:** Validé en direct ; reste le cas des services activés sur bus-moonshine par les autres applis.

---

## TASK-006 — 2026-12-07
**What:** Nom affiché de Plasma sauvegardé dès le début de l'arrêt (oneshot `save-accountsservice`), au lieu de `cont-finish.d`.
**Decisions:** `cont-finish.d` passait après l'arrêt de tous les services, donc après le SIGKILL de Docker (10 s).
**Outcome:** À valider après make push (TASK-002).

---
