# Storm Spatial Cuts Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans in the current checkout. User approved the written design.

**Goal:** Replace both Storm blade contacts with independently persisting, escapable spherical slash storms.

**Spec:** `Docs/superpowers/specs/2026-12-09-storm-spatial-cuts-design.md`.

**Architecture:** A Storm ability spawns an actor-independent native sphere field at release. Four timed pulses share 14 damage; early pulses request an explicit no-reaction kind and no heat, final pulse applies the existing grounded response or an airborne slam. The field reports start/end through CombatEvents for central VFX admission/accessibility. Movement is released via an optional ability contract. Original melee contact is disabled, but its emission spec still drives the unchanged single charged-plasma flight.

**Tech Stack:** Godot 4.7, GDScript, native hit manager, procedural PresentationEffect mesh/shaders.

## Constraints and chosen values
- Radius 3.2 m; lifetime 36 authored ticks; four pulses at 0/9/18/27 ticks, each 3.5 base damage.
- Pass center = player's release center. L-Sweep center = release center + facing * (radius + 0.35 m clearance).
- Fixed transforms after release, survives walking, dodge, normal combo cancellation and weapon switch. Reset/level/actor teardown clears fields synchronously.
- No old blade damage. Charged plasma remains one original 14-damage flight per charged cast, with no per-pulse re-firing.
- Early cuts cause no flinch, hold, pull or forced drone drop. Final hit applies all original 20 heat. Source battery recovery/heat relief is quartered per pulse so four hits do not quadruple those benefits. Style keeps four genuine landed-hit events as explicitly chosen.
- Pass final push is radial from the cast center; L-Sweep final knocks down; both slam airborne targets. No new hit-stop/audio.
- Phase casting motion may continue, but horizontal movement and jump cancellation are released after field activation. Set Storm's ordinary drift to zero.

## Tasks
- [ ] Watch real-scene tests fail for fields, pulse budget/escape, fixed placement, movement release, final reactions and cleanup.
- [ ] Add field lifecycle, optional movement contract and disabled-contact emission spec; author Storm ability and profiles.
- [ ] Add cut-volume VFX through the existing feedback handler, with central reduced-motion/flash support.
- [ ] Update obsolete physical Storm assertions, retain overhead/plasma checks, and run the full suite.
- [ ] Inspect both placements, slash visuals, merged damage numbers and white depletion bars in CombatTesting. Request review and record evidence.

## Review Focus
- Multiple targets and per-pulse hit sets; no per-frame duplicate or old blade damage.
- Leaving/re-entering fields receives only overlapping pulses.
- Fields never follow the player or share source movement ownership after release.
- New no-reaction kind must preserve enemy movement, including airborne drones.
- Reset, switching, damage recovery budgets, and charged plasma remain correct.

## User revisions during implementation
- Double the shared sphere radius to 3.2 m. Forward centers are radius + 0.35 m ahead (3.55 m with defaults).
- Convert Overhead Cut (stable Up Slash node) into an additional forward Storm. Retain its original 14 total damage, heat, and finishing guard-break response; release movement at its original tick 10.
- Plasma charge now requires five confirmed positive-damage Saber hits. Whiffs and zero damage do not count. Once charged, attacks still emit one original forward flight each; switching away resets charge.

## Implementation ledger
- RED: old implementation failed independent sphere, movement release, pulse damage, escape and final-reaction checks.
- Implemented stationary native fields, one contact batch per cut, per-pulse hit-set refresh, no early reaction/drone drop, radial Pass finish, airborne finish slams, reset/expiry teardown.
- Source battery/heat recovery is divided across cuts, preserving the old total per fully caught target. Target heat is applied on the final cut.
- Generated StormSlashEffect.tscn through Godot MCP PackedScene/ResourceSaver. Fifty staggered white/violet cuts include crossing chords, curved cuts and a closing burst; reduced motion uses a steady sparse volume. Central VFX owns accessibility/admission and field-end cleanup.
- Landed-hit plasma regression: observed whiff-charge failure, switched accumulation from attack_started to positive hit_landed; focused test passes. Existing single-flight/plasma reset regression retained.
- User revision: added forward Overhead Storm and doubled all radii. Updated real-scene regression observed missing Overhead/radius behavior, then passed after implementation. Elite guard-break runtime observed 4986 health and 0.4s armor opening; the airborne fixture received the requested finishing slam.
- Visual evidence: Docs/combat-overhead-storm-preview.png (3.2m forward field at z=-3.55), Docs/combat-health-depletion-preview.png (cyan fill/white depletion), Docs/combat-damage-feedback-preview.png (40, orange fill alpha0.7, outline alpha1).
- Read-only reviewer found no important issues in the field or Overhead/radius delta. Full 30-script integrated regression is currently running.

## Damage-number visual revision
User clarified the requested transparency means clear glass, with an opaque outline. Replaced flat translucent white with a separate glyph-masked glass surface: mostly clear body, restrained diagonal highlights capped at0.3 alpha, original white-to-orange tint/growth. Label3D retains only its fully opaque contour. Each live number caches a small2D glyph mask and refreshes it only when its total changes. Rendered comparison over checkerboard: Docs/damage-glass-render-comparison.png. New glass regression and existing overlap/lifetime regression pass; renderer stderr clear.

## Integrated verification follow-up
First30-script suite:29passed; Mantis Throw process exited with native access violation and no script error. Standalone escalated rerun passed. Final31-script suite (including new glass test), preceded by two additional Throw repetitions, is running in isolated user data with no live visual game. The unresolved first crash is being checked rather than reported as a clean pass.

## Accepted checkpoint
- Final user-tested damage-number look: uniform unlit white-to-orange tint at 80% fill opacity, fully opaque outline, no highlights or glow. The user accepted this version and requested a commit. Multiplicative tint and decorative glass highlights were superseded.
- Screen-overlap merging includes different enemies and keeps the youngest remaining lifetime. Merged totals retain bounded size/color scaling.
- The complete 31-script suite passed before the final tint/opacity revision. One additional Throw repetition crashed natively after its assertions passed; subsequent diagnostic runs also reproduced intermittent shutdown crashes with presentation disabled and with a physics-flush teardown. Root cause remains unresolved; do not describe the branch as free of native shutdown issues.
- Focused number regressions passed at the preceding 30% setting. At the user's request, no further automated tests were run for the final 80% revision; acceptance is the user's playtest.
- Local preview screenshots are evidence from intermediate looks and are not part of this source checkpoint.
- Remaining Mantis weakening, Lance attraction VFX and Greatsword dispersal plans are unimplemented. The weapon goal is paused at the user's requested VFX stopping point.
