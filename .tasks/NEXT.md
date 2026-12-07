# Next

## TASK-002: À valider après le prochain make push
**Priority:** P1 | **Tags:** validation
**Updated:** 2026-12-07 00:04

Points à vérifier une fois l'image reconstruite par `make push` (notés le 04/12) :

- [ ] Nom affiché de Plasma gardé après la recréation du conteneur. L'avatar est bien gardé (validé le 07/12), mais pas le nom : la sauvegarde de `cont-finish.d` passait après le SIGKILL de Docker. Corrigé par TASK-006 (oneshot `save-accountsservice`). Pour valider : régler le nom, recréer le conteneur, vérifier `~/.local/state/steambox/AccountsService/realname`, puis recréer une seconde fois et vérifier le nom dans Paramètres → Utilisateurs.

Déjà fait :
- miniatures des `.wsquashfs` dans Dolphin validées le 05/12 (ligne `Exec` corrigée dans wsquashfs-launcher 48b20ce, binaire publié avec son sha256 ; arrive par la mise à jour du lanceur, pas par l'image) ;
- moonshine-ds v0.21.0-ds5.4 validée en jeu le 07/12, sans souci particulier.

---
