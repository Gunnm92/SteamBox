# Next

## TASK-002: À valider après le prochain make push
**Priority:** P1
**Tags:** validation
**Updated:** 2026-12-06 04:36

Points à vérifier une fois l'image reconstruite par `make push` (notés le 04/12) :

- [ ] Avatar et nom affiché de Plasma gardés après la recréation du conteneur
  (AccountsService dans `~/.local/state/steambox`, nom remis par init-system ;
  à refaire une fois, l'ancienne image n'avait pas la sauvegarde).
- [ ] moonshine-ds : validation de la v0.21.0-ds5.4 — suivie dans son propre
  dépôt (`/config/workspace/moonshine-ds/TODO.md` : monitoring DualSense,
  micro, tests en jeu).

Déjà fait : miniatures des `.wsquashfs` dans Dolphin validées le 05/12 (ligne
`Exec` corrigée dans wsquashfs-launcher 48b20ce, binaire publié avec son
sha256 ; arrive par la mise à jour du lanceur, pas par l'image).

---
