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

## TASK-006 — 2026-12-07
**What:** Nom affiché de Plasma sauvegardé dès le début de l'arrêt (oneshot `save-accountsservice`), au lieu de `cont-finish.d`.
**Decisions:** `cont-finish.d` passait après l'arrêt de tous les services, donc après le SIGKILL de Docker (10 s).
**Outcome:** À valider après make push (TASK-002).

---
