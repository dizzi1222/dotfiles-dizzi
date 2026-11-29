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
