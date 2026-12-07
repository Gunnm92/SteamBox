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
