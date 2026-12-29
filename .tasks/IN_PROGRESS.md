# In Progress

## TASK-023: Priorités de Selkies et WirePlumber refusées, message /proc/0 au démarrage
**Priority:** P3
**Updated:** 2026-12-29 12:21

- `[pixelflux] Thread priority -15 refused` : `runuser` passe par PAM (`pam_limits`), qui remet à 0 les limites `nice` et `rtprio` du conteneur. Même cause pour WirePlumber, sans temps réel.
- `./run: ligne 40: /proc/0/cmdline: Aucun fichier ou dossier` : `svc-moonshine` lit le PID 0 quand il n'y a pas d'ancien bus.

### Plan

- `svc-selkies` et `svc-wireplumber` : `s6-setuidgid` au lieu de `runuser` (mêmes groupes, `LOGNAME` ajouté ; seule `MAIL`, inutile, disparaît).
- `svc-moonshine/run` : `2>/dev/null` placé avant la lecture de `/proc/<pid>/cmdline`.
- Essai avant/après en conteneur jetable : limites nice/rtprio 0/0 → 40/95, `data-loop.0` de WirePlumber en `FF 83`, plus de refus `pixelflux`, port 6080 ouvert, message `/proc/0` disparu, ancien bus toujours arrêté. `make lint` passe.
- `ERROR: driverInitFileInfo` vient du runtime nvidia : présent aussi dans un conteneur jetable, avant tout service. Laissé tel quel.
- Reste : commit et push, `make push`, recréer le conteneur, vérifier le bureau et le journal.

---
## TASK-021: Priorité temps réel refusée à PipeWire (noyau Unraid)
**Priority:** P2
**Updated:** 2026-12-29 12:21

PipeWire (bureau et sessions Moonshine) tourne sans priorité temps réel, seulement en nice -11. Piste pour les petits ratés de son en jeu (moonshine-ds, TASK-023), lien non prouvé.

Cause (29/12) : noyau Unraid 6.18.64 compilé avec `CONFIG_RT_GROUP_SCHED=y`, sans `CONFIG_RT_GROUP_SCHED_DEFAULT_DISABLED`. Un processus hors du cgroup racine n'a aucun budget temps réel : `sched_setscheduler` renvoie EPERM, même en root avec `SYS_NICE` et `rtprio=95`. RTKit, absent du conteneur, n'y changerait rien.

### Plan

- Hôte et template réglés par l'utilisateur le 29/12 : `rt_group_sched=0` au démarrage d'Unraid, `--ulimit rtprio=95` sur SteamBox.
- Vérifié dans SteamBox après redémarrage : `chrt -f 20` accepté en arcade, `data-loop.0` en `FF 88` (pipewire) et `FF 83` (pipewire-pulse), Moonshine avec rtprio 95. Avant : nice -11 seulement.
- Dépôt (1ca6aec) : `ulimits.rtprio: 95` dans `docker-compose.yml`, `docs/deploiement-unraid.md`, commentaire du Dockerfile. WirePlumber du bureau : TASK-023.
- Reste : `data-loop.0` en `FF` pendant une session Moonshine, puis mesurer les ratés en jeu (avant : ~0,2 % des cycles sous GE-Proton, moonshine-ds TASK-023). Le lien n'est pas prouvé.

---
