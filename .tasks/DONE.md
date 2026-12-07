# Done

## TASK-006: Nom affiché de Plasma perdu à la recréation du conteneur
**Priority:** P2 | **Tags:** plasma
**Updated:** 2026-12-07 00:04

Signalé le 07/12 (TASK-002) : l'avatar est gardé après la recréation, pas le nom affiché. Aucun fichier `realname` dans `~/.local/state/steambox/AccountsService`, alors que `cont-finish.d/accountsservice` fonctionne lancé à la main (PATH avec /command).

Cause probable : s6 ne lance `cont-finish.d` qu'après l'arrêt de tous les services (6 couches jusqu'à init-system, sans délai d'arrêt), et Docker envoie SIGKILL au bout de 10 s : la sauvegarde n'a jamais lieu.

### Plan

Fait le 07/12 : oneshot `save-accountsservice` (bundle user, dépend d'init-system), `up` = true, `down` = script `save` qui écrit `realname`. Il part dès le début de l'arrêt. `cont-finish.d/accountsservice` retiré, commentaire d'init-system et README mis à jour. Compilation s6-rc vérifiée dans le conteneur (seul legacy-services en dépend), make lint OK. Reste à valider après make push : régler le nom, recréer deux fois (TASK-002).

---
