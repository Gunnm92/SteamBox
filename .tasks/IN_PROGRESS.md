# In Progress

## TASK-020: Moonshine 0.24 : image à jour, DualSense USB par défaut
**Priority:** P2
**Updated:** 2026-12-29 10:15

La DualSense USB est dans Moonshine depuis hgaiser/moonshine#347, active par défaut. L'ancienne valeur `dualsense = "usbip"` écrite par `init_moonshine.sh` n'existe plus : une installation neuve ne lirait pas sa configuration. L'image prend la dernière release `v*-ds*` de Gunnm92/moonshine-ds : la release issue du `main` de hgaiser (5683393) doit être publiée avant `make push`.

### Plan

- Release `v0.24.0-ds6` de Gunnm92/moonshine-ds, issue du `main` de hgaiser (5683393) sans modification.
- `init_moonshine.sh` : retrait de `[stream.control.gamepad] dualsense = "usbip"` ; commentaires de `svc-moonshine`, `init-vhci` et doc de déploiement.
- `make push` : image `steambox:latest`, avec tous les composants non figés à leur dernière version.
- Risque : le conteneur en place a un binaire 0.24 posé à la main, il ne change qu'à la recréation dans Unraid.

---
