# Silent Weapon Impact Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans. Execute in the current checkout as requested.

**Goal:** Make confirmed melee hits readable without audio, with move-specific visual feedback for all four weapons.

**Architecture:** Keep resolved hits as the single entry point. Use captured contact geometry and attack identity to configure bounded PresentationEffect bursts through the existing VFX budget. A target handler adds a short overlay flash and additive positional recoil to RoleVisual, leaving collision and the animation bridge's tilt alone.

**Tech Stack:** Godot 4.7, GDScript, spatial shader.

**Spec:** The approved conversation: Mantis short cuts and upward launcher; Saber slicing/rising/Storm accents; Lance thrust/sweep/Fire/Stoke motifs; Greatsword broad slam/circle/launcher motifs. No audio work. No combo, damage, or gameplay reaction changes. Only Slam Ground receives a 35 ms dip to 85% speed, deduped per swing. Existing executions stay separate.

## Global Constraints
- Work here, no worktree. Edit scenes only through Godot APIs.
- Preserve accessibility, armor resistance, VFX budgets and cleanup on level replacement.

## Review Focus
- Repeated loops and crowd contacts must not stack slowdown or recoil.
- Missing contact geometry must fall back safely to the target center.
- Freed targets and existing material overlays must be restored safely.
- Reduced motion disables recoil; zero flash strength disables flash.
- Collision transforms, damage, hit windows and animation tilt must remain unchanged.

### Task 1: Confirmed impact routing and soft time behavior
- [x] Write/run a failing real-director regression for repeatable attacks, Slam Ground crowd dedupe, captured contact position and resisted armor.
- [x] Add move tuning, route supported melee hits through a dedicated impact cue; remove heavy/finisher near-freezes.
- [x] Generate the impact PackedScene with Godot and run the regression green.

### Task 2: Bounded visual response
- [x] Add burst geometry and target flash/recoil; cover restoration, repeated hits, accessibility and level clear in the regression.
- [x] Run the complete existing regression suite and inspect the effects in a running Godot scene.
- [x] Review the final diff and report validation. Leave changes reviewable; no further commit requested.

## Decisions
- Recoil is a small additive RoleVisual position offset for accepted flinch/pushback, never an extra gameplay impulse. Existing launch/knockdown/slam animations remain authoritative.
- New hit effects use the existing VFX handler and priority budget. Target flashes are limited to the struck model and restore any prior overlay.
- Captured `attack_id` was a correlation key, so added separate immutable `move_id` through CombatHitAdapter, HitboxProxy and HitManagerNode snapshots. A regression covers retired proxies retaining their original move.
- Accent dedupe lasts for the swing, beyond the time handler's short overlap window; late contacts cannot restart a dip.

## Added scope: standalone combat sandbox
- User requested a scene for the next combo walkthrough. Generated `Scenes/CombatTesting.tscn` through Godot PackedScene/ResourceSaver, based on the existing reaction arena.
- All four real weapons, editable starting weapon/health/camera, 5000 HP passive targets, single/crowd/elite layouts, R reset and live move/tick/branch readout. No run/profile persistence.
- Read-only review found two issues, corrected and checked: reset flushes old native hitboxes before respawning; hints use current production bindings rather than legacy input actions.
- Passive targets have no role pursuit target so they do not telegraph or chase; gameplay hit reactions stay active.
- Visual check: standalone scene at 1152x648, confirmed-hit overlay and upward burst, stderr clear. Full suite: 21 passed; post-review clean reset test also passed. Final suite rerun follows cleanup.
