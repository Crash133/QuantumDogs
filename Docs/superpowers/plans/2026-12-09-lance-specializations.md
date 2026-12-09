# Rocket Lance Specializations Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans in the current checkout.

**Goal:** Implement the user's selection “Implement all three changes”: committed Lunge, rear butt-strike, and actor-centered Circle coverage including nearby enemies.

**Architecture:** Reuse the proven bounded movement procedure behind Mantis Ram through a generic configurable committed-movement ability, keeping Ram defaults/behavior intact. Author rear contact and filled, centered Circle profiles using existing native shapes. No new audio, time effects, damage applications or native geometry APIs.

**Spec:** `Docs/superpowers/specs/2026-12-09-rocket-lance-combo-audit.md`, plus explicit approval of all three changes. Preserve Fire, High Throw, Stoke gather/release, 10 damage, heat, reaction kinds, combo edges and timing.

**Tech Stack:** Godot 4.7, GDScript, existing native hit manager.

## Details
- Lunge commits along its captured attack direction: maximum 2 m at ticks 4–12. Stop on its own accepted hit; suppress ordinary drift through recovery; cancel/release on switch/dash/end. It does not home to a target. Movement remains collision-resolved.
- Extract the current Mantis Ram movement implementation into `CommittedAttackMovement` / `CommittedAttackMovementRuntime`. Preserve Mantis wrappers and 0.8 m / ticks 2–8 defaults. All prior Mantis regressions remain required.
- Behind Stab: rear capsule centered 0.55 m behind the actor, length 0.6 m and radius 0.3 m. Its actor-local +Z offset is 1.45 m to cancel the ordinary 0.9 m forward anchor. Ordinary flinch/10 damage retained. Use display name Rear Butt-Strike, stable node ID Behind Stab.
- Circle: retain 2.9 m outer radius and 1 m height, remove the inner hole. Existing native ring supports inner zero with radius=thickness=1.45. Offset +0.9 local Z centers it on the actor. Both branches keep one hit per target per swing and their original graph/loop behavior.

## Tasks
- [ ] Red native/scene tests for Lunge window/stop/release, rear-only strike, close centered Circle and outer/vertical bounds, per-swing hit-once, preserved Fire and Stoke gather/release.
- [ ] Implement shared movement with unchanged Mantis behavior; add Lance config and author the three contacts.
- [ ] Run targeted regressions and full suite, inspect in CombatTesting, and request read-only review.

## Review Focus
- Mantis Ram behavior must be unchanged by extraction.
- Old/other hit bursts cannot stop a current thrust.
- Rear contact must not silently face the original forward target.
- Circle must remain a shallow grounded volume and retain its outer radius.
- Stoke releases its gather on entry to Circle@Stoke exactly as before.
