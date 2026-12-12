# Agent rules for this repo

> Applies to any AI agent (Claude Code, opencode, Codex, Cursor, …). Overrides default behavior.

## No iatrogenic / destructive fixes — diagnose before you break

A fix must never cause new damage through its own remedy (an *iatrogenic* fix).

**Incident that created this rule (2026-11-28):** while troubleshooting the MuMuPlayer
emulator, the agent ran `wsl --shutdown` to test a theory and silently **unmounted the
user's btrfs disk** (collateral damage); an abrupt forced VM `shutdown` also likely helped
corrupt an emulator instance. The user does not accept this.

Every agent must:

1. **Diagnose before acting.** Find the cause before changing anything. No shotgun
   debugging (many blind changes hoping one works).
2. **Reversible and isolated first.** One change at a time; prefer what you can undo.
   Exhaust cheap reversible steps before anything drastic.
3. **Announce the side effect BEFORE running** any command that stops, kills, restarts,
   deletes, uninstalls, wipes, or reinstalls something stateful or shared — e.g.
   `wsl --shutdown`, killing services/VMs, forced shutdowns, `powercfg /h off`, deleting
   files / emulator instances / games. Say what it affects and get explicit confirmation.
4. **Respect the blast radius.** A fix for X must not take down Y (another VM, a mounted
   disk, a service, user data) — not even temporarily — without warning first.
5. **No "nuke and pave" by default.** Don't wipe / reinstall / delete / recreate to avoid
   diagnosing. Last resort, explicit consent only.
6. **No false promises.** Report what actually happened, including what broke and what was
   not verified.

**Short version:** if the fix can break something else, say so and ask first. Reversible
beats drastic. Diagnose, don't nuke.

## Vocabulario: Milestone (Hito)

- **Milestone:** Unidad de entrega verificable, acotada en tiempo y alcance, con criterio de aceptación claro (ej. primer entregable pagable, PoC funcional o fase de un proyecto/bounty). Sirve para validar progreso real, destrabar pagos parciales o avanzar sin esperar al producto final completo.

## Entregables: revisiones por carpeta y por semana

Los documentos de decisión viven en `~/mi_gdmusica/HERMES AI Workspace/` y se archivan
por categoría y por semana. La raíz solo conserva la última revisión vigente.

| Pieza | Patrón | Ejemplo |
| --- | --- | --- |
| Categoría | `revNN.Tema` | `rev00.Evaluacion Ofertas Semanal` |
| Semana | `AAAA-MM-DD_semana-NN` (lunes de esa semana) | `2026-12-07_semana-50` |
| Archivo | `Tema_AAAAMMDD_revNN.ext` (fecha de emisión) | `Evaluacion_Ofertas_Ingreso_Rapido_20261211_rev03.pdf` |

- Al emitir una revisión nueva, la anterior se mueve a su carpeta de semana. **Nunca conviven dos revisiones distintas en la raíz.**
- `revNN` sube dentro de la misma semana sin reiniciar; la fecha del nombre es la del día de emisión, no la de la semana.
- La revisión nueva hereda la anterior y solo reajusta datos, veredicto y láminas afectadas; el sistema visual se conserva salvo petición explícita.
- **Cuándo se emite:** cuando el usuario dice "rev", "actualiza el powerpoint" o pide "el ranking de la semana" sobre un tema de ranking semanal. Eso ya identifica el documento.

