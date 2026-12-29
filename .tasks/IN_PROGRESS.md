# In Progress

## TASK-022: Son du bureau : pipewire-pulse et WirePlumber démarrés avant PipeWire
**Priority:** P3
**Updated:** 2026-12-29 12:09

Aux démarrages de 12 h 53 et 13 h 06 le 29/12, `pipewire-pulse` s'est lancé avant que `pipewire` accepte des connexions : le puits « selkies » n'était pas créé (`can't run command load-module`), et WirePlumber s'arrêtait une première fois. Sans gravité : Selkies recrée le puits à l'ouverture du bureau, le son marchait.

### Plan

- `wait_socket` ajouté à `steambox-env.sh` (attend 15 s au plus, puis s6 relance), sur le modèle de l'attente de `svc-plasma`.
- `svc-pipewire` attend le bus de session ; `svc-pipewire-pulse` et `svc-wireplumber` attendent `pipewire-0`.
- Essai dans un conteneur jetable, ordre de démarrage inversé exprès : avant, pas de puits et WirePlumber arrêté ; après, puits « selkies » créé et WirePlumber vivant. `make lint` passe.
- Reste : commit et push, `make push`, recréer le conteneur, puis vérifier le journal au démarrage.

---
## TASK-021: Priorité temps réel refusée à PipeWire (noyau Unraid)
**Priority:** P2
**Updated:** 2026-12-29 12:09

PipeWire (bureau et sessions Moonshine) tourne sans priorité temps réel, seulement en nice -11. Piste pour les petits ratés de son en jeu (moonshine-ds, TASK-023), lien non prouvé.

Cause (29/12) : noyau Unraid 6.18.64 compilé avec `CONFIG_RT_GROUP_SCHED=y`, sans `CONFIG_RT_GROUP_SCHED_DEFAULT_DISABLED`. Un processus hors du cgroup racine n'a aucun budget temps réel : `sched_setscheduler` renvoie EPERM, même en root avec `SYS_NICE` et `rtprio=95`. RTKit, absent du conteneur, n'y changerait rien.

### Plan

- Hôte et template réglés par l'utilisateur le 29/12 : `rt_group_sched=0` au démarrage d'Unraid, `--ulimit rtprio=95` sur SteamBox.
- Vérifié dans SteamBox après redémarrage : `chrt -f 20` accepté en arcade, `data-loop.0` en `FF 88` (pipewire) et `FF 83` (pipewire-pulse), Moonshine avec rtprio 95. Avant : nice -11 seulement.
- Dépôt (non commité) : `ulimits.rtprio: 95` dans `docker-compose.yml`, `docs/deploiement-unraid.md`, commentaire du Dockerfile.
- Limite : WirePlumber du bureau, lancé par `runuser` (PAM remet rtprio à 0), reste en priorité ordinaire.
- Reste : `data-loop.0` en `FF` pendant une session Moonshine, puis mesurer les ratés en jeu (avant : ~0,2 % des cycles sous GE-Proton, moonshine-ds TASK-023). Le lien n'est pas prouvé.

---
