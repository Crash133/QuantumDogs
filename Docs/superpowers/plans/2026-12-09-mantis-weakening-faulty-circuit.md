# Mantis Weakening and Faulty-Circuit Indicator Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task by task after the main session reviews it. This side conversation produced a plan only; no gameplay or asset implementation was performed.

**Goal:** Consecutive landed Mantis hits weaken an individual enemy, increasing subsequent player weapon damage, with tunable strength and a readable faulty-circuit status indicator.

**Architecture:** Store temporary weakening state on each enemy. Apply its damage multiplier once in the authoritative damage path, then add/refresh a stack only after an eligible Mantis hit actually lands. Presentation observes the state and never changes damage or awards hits.

**Tech Stack:** Godot 4.7, GDScript, existing HitSpec/HitResolver pipeline, vector icon and camera-facing 3D presentation.

**Spec:** The approved design and defaults below are the complete handoff from this side conversation.

## Approved design and defaults

- Mantis builds the debuff; **all player weapons benefit**, including ranged/projectile weapon hits.
- Damage increase per landed Mantis hit: **5%**. Maximum damage increase: **25%**. Both must be editable parameters, not constants buried in code.
- Proposed/accepted starting expiry: **2 seconds without another landed Mantis hit**; expose this too.
- Each enemy owns its own stacks. Hitting another enemy does not transfer stacks or erase the first enemy's still-active debuff.
- The hit that adds a stack uses the previously existing bonus. Example with 10 base damage: first hit 10, second 10.5, third 11. A subsequent 20-base-damage weapon hit at two stacks deals 22.
- Other weapons benefit but do not add stacks or refresh the Mantis timer. Switching weapons does not immediately clear an enemy's debuff.
- This is damage vulnerability, described to the player as defense weakening. It does not open elite armor or alter stun, heat, knockback, throw immunity or execution rules.
- Visual: **faulty circuit**, not a shield. A broken circuit trace with a small spark at the break, paired with a readable **×3** stack count rather than tiny pips.
- The indicator floats above the enemy's health bar and faces the camera. Keep its apparent size readable near/far; leave damage-number space beside the enemy clear.
- Steady glow while active; a brief, restrained flicker only when a stack is added. Hide on expiry/death. Reduced-motion/flash settings disable the flicker while preserving the steady icon and count.
- No audio dependency. No extra damage pulses, Style events or hit-stop.

## Global constraints

- Main session owns execution; re-read current files because combat, damage-number and health-display work may advance after this plan was written.
- Work in `C:/Dev/QuantumDogs`, without a worktree, following the user's existing preference.
- Use Godot 4 APIs. Create/edit scenes through the Godot MCP scene/node APIs or Godot PackedScene/ResourceSaver; do not hand-edit `.tscn` text.
- Keep state per enemy instance; never write stack counts or expiry into a shared Resource.
- Preserve the existing Lunge, Ram, Throw and combo behavior. This is an additional Mantis motif.
- Do not include any other weapon's specialization work in this plan.

## Current evidence and integration traps

- `Scripts/Combat/hit_resolver.gd` currently computes outgoing damage and sends the same HitData through `take_hit()` and `hit_landed`. Enemy damage currently has no defense-reduction multiplier.
- `Scripts/enemy.gd` owns health application and advances reactions using enemy-local simulation time. Use that clock for weakening expiry; do not let pause/execution reservations consume the duration accidentally.
- `WeaponAbilityHost._on_hit_landed()` currently filters against the **currently equipped** weapon. Do not rely on that filter for this debuff: a lingering Mantis contact can land after a weapon switch and must retain its original identity.
- `HitSpec.effect` already carries launch/gather mechanics. Do not overwrite it with a weakening tag.
- Health-display and damage-number code may be changing in the main session. Use final resolved/applied damage as that session establishes it; visuals must display the boosted amount rather than recalculate it.

## File responsibilities and interfaces

Create:

- `Scripts/Combat/enemy_weakening_tuning.gd`: Resource with `damage_bonus_per_hit = 0.05`, `maximum_damage_bonus = 0.25`, `expiry_seconds = 2.0`; `validate() -> Array[String]`.
- `Resources/Combat/mantis_weakening.tres`: single Inspector-editable tuning instance referenced by the Mantis hit definitions.
- `Scripts/Combat/enemy_weakening_state.gd`: lightweight per-enemy RefCounted state; no ownership of Nodes or health.
- `Scripts/Presentation/enemy_weakening_indicator.gd`: billboard/count presenter, separate from health depletion animation.
- `Scenes/Presentation/EnemyWeakeningIndicator.tscn`: reusable presentation scene, created using Godot APIs.
- `Assets/UI/Status/faulty_circuit.svg`: simple repo-native vector circuit symbol, readable at small size.
- `tests/mantis_weakening_test.gd` and `tests/enemy_weakening_indicator_test.gd`, with generated UID files.

Modify minimally:

- `Scripts/Combat/hit_spec.gd`: optional `weakening_tuning: EnemyWeakeningTuning`, null by default. If the main session has introduced a generic on-hit status definition, reuse it instead of adding a competing pipeline.
- `Assets/Weapons/mantis_blades.tres`: reference the shared tuning on each eligible Mantis melee HitSpec; keep existing effects and all combat values.
- `Scripts/enemy.gd`: own/advance/clear weakening state and expose the two damage/status hooks below.
- `Scripts/Combat/hit_resolver.gd`: optional incoming-damage multiplier and post-acceptance weakening application.
- `Scripts/health_display.gd`: attach/bind the status presenter at the health-bar anchor. Preserve the main session's depletion work.

State API:

```gdscript
signal changed(stack_count: int, damage_bonus: float)
func apply_hit(tuning: EnemyWeakeningTuning) -> void
func advance(delta: float) -> void
func clear() -> void
func get_stack_count() -> int
func get_damage_multiplier() -> float
```

Enemy API:

```gdscript
func get_weakening_state() -> EnemyWeakeningState
func get_incoming_damage_multiplier(hit: HitData) -> float
func apply_weakening(tuning: EnemyWeakeningTuning) -> void
```

`get_incoming_damage_multiplier` returns the current multiplier for player-origin weapon damage, otherwise 1.0. Targets without this optional method preserve their existing behavior. Validate returned multipliers as finite/nonnegative with a neutral fallback.

Presenter API:

```gdscript
func bind(state: EnemyWeakeningState) -> void
func set_accessibility(reduced_motion: bool, flash_strength: float) -> void
func clear() -> void
```

## Review focus

1. First hit versus subsequent hits: no self-amplification, double application, extra hit or Style award.
2. All-weapon benefit versus Mantis-only buildup: switching, projectiles and lingering contacts must use resolved hit identity.
3. Expiry/cap/invalid tuning: refresh at cap, clean expiry, no divide-by-zero or stale icon.
4. Instance isolation and lifecycle: separate enemies, death, despawn, arena reset and scene teardown.
5. Visual integration: readable camera-facing count, no damage-number/depletion overlap, no flicker under accessibility restrictions.

## Task 1: Tunable per-enemy state

- [ ] Write a failing SceneTree regression for the state API. Defaults produce multipliers 1.0 initially, 1.05 after one hit, 1.10 after two, and 1.25 at/above five hits.
- [ ] Test non-default tuning: step 0.075/cap 0.25 produces bonuses 0.075, 0.15, 0.225, 0.25; do not hard-code five stacks. Derive the integer cap with tolerance for float rounding.
- [ ] Test independent instances; expiry at the configured duration; another Mantis hit refreshing the timer even at cap; and zero/negative/nonfinite tuning disabling/rejecting the effect safely.
- [ ] Run the new test and observe the expected failures before implementing the Resource/state.
- [ ] Implement the state. Bonus is `min(stack_count * damage_bonus_per_hit, maximum_damage_bonus)`; multiplier is `1 + bonus`. Signal on stack changes and clearing, not every frame.
- [ ] Advance using enemy-local elapsed seconds and clear on death/reset. Run the state tests green.

## Task 2: Authoritative damage and landed-hit application

- [ ] Add failing integration tests using real HitResolver/Enemy fixtures. A first 10-damage Mantis hit leaves a 100-HP target at 90 with one stack; a second leaves 79.5 with two. A subsequent 20-damage different weapon leaves 57.5 without adding or refreshing a stack.
- [ ] Test no application for misses, parries, blocked/zero-damage hits, incoming enemy hits or dead targets. A damaging hit that is only *reaction*-resisted by elite armor can still weaken; do not confuse resisted displacement with blocked damage.
- [ ] Test closed/open elite armor and throw immunity remain unchanged. Only weapon damage increases; heat/stun/knockback do not.
- [ ] Test a Mantis hit resolving after a weapon switch still adds a stack, and a non-Mantis hit while Mantis is equipped does not. Use `HitData.weapon_id` plus the captured HitSpec configuration.
- [ ] Run red, then add the optional incoming multiplier after HitData source/weapon fields and parry checks are valid, immediately before health application. Apply exactly once and keep HitData/final applied-damage reporting consistent with health loss.
- [ ] After acceptance, apply/refresh weakening only for a positive, confirmed player Mantis hit on a surviving enemy. This happens after the current hit's damage calculation and before downstream visual notification. Never emit an additional hit event.
- [ ] Wire all eligible Mantis HitSpecs to the shared Resource; leave `effect`, damage, heat, geometry and combo definitions intact. Run integration tests green.

## Task 3: Faulty-circuit status presentation

- [ ] Add a focused presenter test: hidden at zero stacks, visible with `×1`, updates to `×3`, hides at expiry/clear, and disconnects safely when rebound/freed.
- [ ] Create the SVG and billboard scene through the proper Godot workflow. Use a broken trace/spark silhouette plus text, so color is not the sole signal. Starting visual proposal: 24 px apparent icon, 18 px count; expose presentation sizing/offset/glow/flicker for fine tuning.
- [ ] Bind to each enemy's existing health-bar anchor, including the elite's adjusted height. Do not reuse or change the bar fill/depletion material.
- [ ] Keep the icon/count camera-facing and screen-readable using Godot 4.7 billboard/fixed-size support verified during implementation. Respect world occlusion; do not show status through walls.
- [ ] Add a brief stack-gain flicker (starting proposal: at most 80 ms). Reduced motion or zero flash strength keeps a steady icon/count. Reaching cap may refresh expiry without replaying a false “new stack” cue.
- [ ] Test accessibility, expiry and teardown. Verify 1/3/capped stacks at near/far distances, on ordinary enemies and elites, and in a crowd beside damage numbers and the health depletion effect.

## Task 4: Main-session integration and verification

- [ ] Reconcile with any damage-number, health-bar or status hooks added after this plan; retain a single authoritative multiplier and one status presenter per target.
- [ ] Run the new tests with Godot, then discover/run the complete existing regression suite in isolated user data. Do not assume an old test count.
- [ ] Run CombatTesting in process mode through the available Godot MCP tools. Demonstrate Mantis buildup, switch to another weapon, boosted damage numbers, expiry, reset and elite armor independence; inspect error output.
- [ ] Confirm Resource parameters are editable in the Inspector and defaults are 5%/25%/2 s. Keep the target's state out of saved/shared Resources.
- [ ] Record validation and leave unrelated main-session work intact. Do not commit/stage unrelated changes as part of this handoff.

## Handoff status

Plan only. No gameplay files, icon assets, scenes, tests, git state or configuration were changed by this planning request. Main session should review the design/defaults and current integration state before execution.
