# Lance Attraction-Point Mini Black Hole VFX Implementation Plan

## Current revision: all Lance combos and a closing explosion

### Latest gameplay clarification: landed Lance attacks pull

The user clarified that non-Stoke attacks also create the black hole **and
actually pull enemies**, then selected **only enemies struck by Lance attacks**,
matching Stoke's contact-based enrollment. This supersedes this revision's
earlier presentation-only/no-new-pull restrictions and any instruction to keep
gathering active exclusively on Stoke. It does not authorize a proximity aura,
extra damage, altered attack geometry, or a damaging closing explosion.

- All Rocket Lance combo moves participate in the existing gather procedure.
  Only valid, accepted, positive-damage Lance contacts enroll living eligible
  enemies; use the existing gather acceptance/armor rules. Misses, parries,
  blocked/zero-damage contacts and unstruck nearby enemies do not enroll.
- Use the same authoritative attraction point, gather speed, target leases,
  reaction ownership and safe release mechanisms already used by Stoke. Expose
  existing tuning rather than inventing another force system or changing values.
- Keep enrolled targets pulling through linked Lance moves, including
  Circle@Stoke, until the full chain finishes or is interrupted. This deliberately
  replaces the old release-on-leaving-Stoke behavior. Normal completion releases
  through the existing gameplay release procedure and plays one visual explosion;
  interruption/switch/death/reset retain safe lifecycle cleanup. Do not add a new
  explosion impulse or change existing release speed as part of this revision.
- **Only Stoke** performs expansion/constriction pulses. Every other Lance move
  keeps the black hole steady while its landed contacts can enroll targets.
  Decouple pulse eligibility from is_gathering(): gathering alone no longer
  proves that the current move is Stoke. Use the actual authored move identity.
- Do not change damage, heat, hit windows, combo edges or contact geometry.
  Retain Fire's existing contact path and High Throw's authored launch request;
  test how gathering arbitrates these contacts through the current controller.
  If preserving a requested reaction conflicts with sustained pulling, report
  that concrete gameplay conflict rather than silently changing another move.

Implementation correction: the equipped GatherThrowAbility runtime should own
the broader Lance-chain lease lifetime and landed-contact admission. Extend its
data/policy minimally with defaults preserving other uses; do not merely make
the presenter apply forces or return true from a visual-only query. Preserve
captured weapon identity and leave expired/switched contacts unable to revive
a finished chain. Source weapon identity and chain liveness are separate checks.

Revised tests must demonstrate: positive landed contacts from each Lance move
enroll; unstruck nearby targets do not; non-Stoke moves never pulse; targets
stay gathered across Stoke-to-Circle and other links; exactly one release/end
explosion at natural completion; existing elite acceptance, collision and
teardown safety; unchanged contact/hit/Style/damage/heat counts. Test actual
gather movement, not only visual presence or authored flags. Old assertions
requiring Circle@Stoke to release immediately are now historical and should be
updated explicitly, with unrelated regression expectations preserved.

Any text below requiring Circle@Stoke gameplay release or gathering to remain
Stoke-only is superseded by this latest clarification. Plan A now includes
this bounded gameplay extension as well as presentation, so its revised
A1-A3 implementation and A4 audit must cover both.

User revision on 2026-12-09: keep the black hole present during **all Rocket
Lance combos**, and have it **explode when the combo ends**. This section
supersedes every Stoke-only visibility, Circle@Stoke cleanup, and no-explosion/
collapse-only requirement below. Older sections remain historical context.
Extend the existing LanceAttractionPresenter/LanceAttractionEffect work; do
not implement a second effect system or overwrite ongoing Plan A changes.

### Revised behavior and scope

- One continuous black hole starts when a Lance combo begins, including
  non-Stoke opening moves and attacks that miss. Keep the same effect through
  linked moves, normal recovery and Stoke loops. Do not restart or explode
  between attacks belonging to the same chain.
- Circle@Stoke releases gathered enemies through existing gameplay, but no
  longer ends the visual just because gathering stopped. Fire, Lunge, Behind
  Stab, High Throw and all Circle branches share the full-chain visual lifetime.
- Keep the existing Stoke expansion/constriction pulses, one per owning Stoke
  first-active phase. This revision does not add a pulse to every other move.
  User clarification: **only Stoke expands/constricts during attacks**. Every
  other Lance move keeps the continuous black hole at its steady baseline;
  its attack phases must not trigger a pulse. The single combo-ending
  explosion remains a separate closing effect.
- At natural completion of the full chain, capture the last world position,
  stop following the player and play one short outward energy explosion,
  then free the effect. No explosion at every link or every trail-end cue.
- The explosion is presentation-only under this plan's existing constraints:
  no added damage, collider, pushback, gathering, heat, Style, camera impulse,
  audio or hit-stop. Actual release/throw behavior remains owned by the
  existing GatherThrowAbility and reaction controller.
- Integration default: cancellation, weapon switch, death, provider/world
  deletion, rebinding and reset clean up without a closing explosion. Treat
  these separately from successful natural combo completion. This exit policy
  is an implementation default, not an additional user-selected mechanic.
- Retain dark core/cyan palette, readability and accessibility. Reduced motion
  uses a restrained closing fade instead of violent outward expansion; zero
  flash strength removes flashes. End size/duration are Inspector parameters;
  do not label old pulse scale or gameplay radius as approved explosion values.

### Integration corrections

- is_gathering() remains the authoritative gameplay query for Stoke gathering
  and pulse eligibility, **not** overall visual lifetime. Do not broaden it to
  return true for all Lance moves; that could retain target leases incorrectly.
- Observe the controller/combo lifecycle separately to distinguish chain links,
  natural completion and interruption. Inspect current signal/state ordering;
  do not infer chain completion from an individual attack's trail/end phase or
  a transient presentation callback gap during a link.
- WeaponAbilityHost.gather_position() currently returns Vector3.ZERO outside
  active gathering. Do not use that value as the non-Stoke visual anchor. Reuse
  the equipped GatherThrowAbility runtime's gather_position calculation or add
  a side-effect-free visual-anchor query using the same authored distance and
  captured attack facing. Do not duplicate the 2 m default in presentation or
  change the gameplay gather contract. Preserve optional visual height offset.
- Keep one active effect per owner/chain, including callback-order races. A
  detached closing explosion may finish while a new chain starts; bound the
  closing instance count and clean both active/closing effects on teardown.
- Keep transient VFX lifetime caps from expiring the active black hole during
  long chains. Use actor-local simulation/pause timing for pulses and closure.

### Revised A1-A3 acceptance and handoff

A1: first write failing regressions for all Lance opening moves, uninterrupted
multi-move chains, Circle@Stoke continuing the visual after gameplay release,
long Stoke loops, real anchor following outside gathering, and one effect
across serial changes. Test exactly one explosion on natural completion and
none on links/interruption/reset. Keep Stoke pulse deduplication and verify
gather leases still release at their original transition. Run red then green.
Explicitly test that non-Stoke first-active/trail phases leave the black hole
at baseline and do not increment its pulse count, including Circle@Stoke.

A2: extend the existing effect with a bounded closing explosion at the captured
end position. Expose tuning; test rapid completion/restart, accessibility,
pause/local time, bounded active/closing instances and cleanup. Preserve the
existing continuous look and Stoke pulse requirements. No gameplay changes.

A3: in CombatTesting inspect every Lance branch, misses, moving/turning,
Fire/High Throw, long Stoke loops, Circle@Stoke, natural ending and interrupted
chains. Compare damage/heat/reactions/gather release before and after. Run
targeted tests and the feature-gate suite, inspect runtime errors, and record
actual visuals separately from headless evidence. Any existing A1-A3 handoff
against Stoke-only/collapse-only behavior is historical, not a pass for this
revision. Save the revised handoff for A4 audit, then stop.

## Original plan (superseded where this revision differs)

> **For agentic workers:** Use superpowers:executing-plans after the main session reviews this handoff. This side conversation generated a plan only; no VFX or gameplay implementation was performed.

**Goal:** Visualize Rocket Lance's existing attraction point as a continuous mini black hole that violently expands and constricts once per Stoke strike.

**Architecture:** A presentation owner observes the real gather-provider contract and maintains one bounded effect at its reported position. The effect is purely visual: a dark core, cyan energy ring and inward-moving streaks. Existing weapon/target code remains responsible for gathering and release.

**Tech Stack:** Godot 4.7, GDScript, procedural mesh/shader presentation using the project's existing PresentationEffect patterns.

**Spec:** User requested a mini black hole at the attraction point, then specified that each Stoke stroke makes it expand violently and constrict to normal, with small angle/appearance differences between strokes. It must not literally explode. Proposed timing defaults and integration details follow for main-session review.

## Scope

- Mini black hole at the existing attraction point while the Lance gathering procedure is active.
- Each Stoke stroke produces one expansion/constriction pulse within that same persistent effect. The pulse is visual; it is not a blast attack.
- No new force, damage, hit, Style award, collider, audio requirement or hit-stop.
- Do not replace or rebalance Lance's gather/release, Fire cone, launcher or newly specialized contacts.
- Keep this separate from other weapon plans. It is an addition to Lance's visual identity.

## Visual proposal

- Small dark spherical core with no cast shadows or scene lighting effect.
- Thin cyan/blue energy ring, using Lance's existing palette rather than the Saber's purple cut motif.
- A few curved streaks spiral inward and vanish at the core, clearly communicating attraction.
- The ring rotates slowly; the core stays readable without rhythmic flashing.
- On each Stoke strike, the core/ring expand sharply, then snap/constrict back to their normal dimensions. Preserve inward flow during the expansion so the cue still communicates attraction. Do not emit explosive debris, fireballs, outward damage waves or repulsion.
- Starting pulse proposal: expand from baseline scale 1.0 to **1.8** in **0.04 s**, then return to 1.0 over **0.14 s** with a sharp initial contraction and smooth finish. Treat these as exposed tuning values, not user-selected constants.
- Each stroke varies the ring/streak orientation slightly (starting proposal: **±8 degrees**) and pulse strength subtly (**±5%**). Keep the center stable and the overall silhouette recognizable. Use bounded/seeded variation per strike for reproducible tuning; no accumulated random drift.
- Normal dimensions return between strokes. Scale targets are relative to the baseline, never multiplied onto the previous pulse. Starting hard maximum pulse scale: **2.0**.
- Brief collapse/shrink when gathering ends. The gameplay release happens through its existing owner, independent of this animation.
- Starting visual defaults, all tunable in the effect scene: core radius **0.18 m**, ring outer radius **0.55 m**, streak outer radius **0.75 m**, **8 streaks**, ring rotation **60 degrees/second**, release fade **0.12 s**.
- Follow the exact reported attraction point in XZ. Optional visual height offset starts at **0.6 m** so the core floats near enemy waist height; this never changes the gameplay point.
- Keep the dark area small enough to see enemy poses, attack warnings, health bars and damage numbers around it. No screen-wide distortion, camera pull or post-processing lens effect for the first pass.

## Current evidence and lifecycle traps

- `GatherThrowAbility.Runtime.is_gathering()` reports whether the current node is tagged for gathering and the source is live/enabled.
- `gather_position()` supplies the authoritative moving point. Current defaults place it 2 m ahead of the actor; do not duplicate that distance or reconstruct facing in VFX code.
- Gathering currently belongs to Stoke/ghost_drill. Leaving that tag releases gathered targets; Circle@Stoke is a release branch, not proof that gathering continues just because its name/visual variant contains “Stoke”.
- Stoke can loop. Do not spawn a new vortex per attack serial, hit, target or loop. One provider has one effect.
- **Pulse once per stroke, not once per enemy hit.** Prefer the existing attack-presentation `trail`/first-active-phase cue, deduped by owner + attack serial. Current Stoke starts its active window at tick 9, but derive timing from the authored active interval instead of hard-coding 9.
- AttackPresentationObserver already emits one phase cue per attack serial. The Stoke visual variant is also used by Circle@Stoke; require the actual gather state when accepting a pulse, so the release branch cannot produce a false attraction pulse.
- The present Stoke loop can link at tick 12 (about 0.2 s). The proposed 0.18 s pulse fits that earliest cadence. Future faster tuning must restart/reconcile the existing envelope within its cap rather than stack new effects or grow the hole indefinitely.
- The effect can appear while the gather attack is active even before a target is caught. It visualizes the active attraction point, not a false confirmed hit.
- Existing FeedbackVfxHandler has hard lifetime caps. A sustained effect can still expire there during a long loop. If reusing that handler, ensure owner-driven renewal; otherwise use the small dedicated presenter below with explicit lifecycle cleanup. Do not let a periodic hard cap cause flicker or duplicates.

## File responsibilities and interfaces

Create:

- `Scripts/Presentation/lance_attraction_presenter.gd`: observes the provider, owns at most one effect, updates its anchor and clears it on teardown.
- `Scripts/Presentation/lance_attraction_effect.gd`: procedural core/ring/streak appearance and bounded release animation; extend existing PresentationEffect where useful.
- `Scenes/Presentation/Variants/lance_attraction.tscn`: Inspector-tunable effect scene, created through Godot scene/node APIs or PackedScene/ResourceSaver.
- `Shaders/Presentation/lance_attraction.gdshader` only if existing ribbon/unlit materials cannot express the small local ring/core; keep it independent of screen textures.
- `tests/lance_attraction_vfx_test.gd`, with generated UID.

Modify minimally:

- `Scripts/GameFeel/feedback_director.gd`: bind/clear the presenter alongside the current player/world, and propagate accessibility settings.
- Route the owning Stoke attack's first-active/trail phase to the presenter's pulse method. Do not synthesize CombatEvents hits for visual timing.
- `Scenes/GameFeel/FeedbackDirector.tscn` only if the main session prefers an authored presenter child; use Godot APIs for the change.
- Existing presentation configuration only where needed to prevent overlapping duplicate gathering VFX.

Presenter API:

```gdscript
func bind(provider: WeaponAbilityHost, world: Node3D) -> void
func set_accessibility(reduced_motion: bool, flash_strength: float) -> void
func clear() -> void
func pulse(strike_key: StringName) -> void
```

Consume the provider's existing `is_gathering()` and `gather_position()`. If those methods evolve in the main session, adapt to their authoritative equivalents rather than adding a second gameplay query.

`pulse` accepts a unique owner/attack-serial key, only acts during active gathering, and ignores duplicate phase delivery. The presenter forwards a bounded visual pulse to its existing effect, creating the effect first if an activation/phase callback arrives in the same frame. It must not start a second vortex.

## Review focus

1. Long Stoke loops keep one continuous effect; hard lifetime caps must not flicker it off or accumulate instances.
2. Anchor motion exactly follows the reported attraction point through movement/turns without mutating the provider.
3. Entry into Circle@Stoke, cancellation, switching, death, despawn and arena reset end presentation cleanly.
4. Effect geometry must not obscure combat or suggest a larger gameplay radius than intended.
5. Reduced motion removes orbit/spiral movement and flashing; presentation settings must never affect gathering, damage or target release.
6. A crowd hit, duplicate cue or rapid loop cannot multiply pulses, grow the core beyond its limit, or introduce new damage/hit-stop.

## Task 1: Provider-driven presentation lifecycle

- [ ] Use a real CombatTesting/Lance fixture to write a failing test: no effect at idle; one effect on Stoke; five consecutive Stoke loops still leave exactly one effect.
- [ ] Move/turn the actor and verify the effect anchor follows `gather_position()` plus the configured visual Y offset. Do not assert against a duplicated hard-coded gameplay distance.
- [ ] Test leaving for Circle@Stoke, cancelling, switching weapons, player death, provider deletion, world clear and rebinding. Each must release/clear the owned effect without altering gameplay state.
- [ ] Test three distinct Stoke attack keys produce three pulses in the same effect; duplicate delivery for one key adds none. Several targets struck by one Stoke do not add pulses. A phase from Circle@Stoke is ignored once gathering has ended.
- [ ] Implement the presenter with an explicit one-effect-per-provider lifecycle. Use provider/world validity checks and an immediate clear path for teardown.
- [ ] Verify an indefinitely looped gather stays visible, including beyond any existing VFX profile lifetime cap.

## Task 2: Mini black hole look

- [ ] Build the tunable core, ring and inward streaks using lightweight procedural geometry/materials. Reuse shader conventions, no lights or physics nodes.
- [ ] Streak radius decreases over its lifetime while angle advances; streaks fade before restarting. Keep count bounded and reuse geometry instead of allocating it every frame.
- [ ] Add the exposed expansion/constriction envelope, slight per-strike orientation/strength variation, and a hard scale cap. Verify the effect returns to baseline rather than ratcheting larger across loops.
- [ ] On a new strike during an unfinished pulse, reconcile from the current appearance toward a bounded baseline-relative target. On gather exit, cancel the pulse and collapse from the current size; no delayed “final explosion” is allowed.
- [ ] Keep pulse timing aligned with the actor's attack/local simulation time where local time domains are active. Pausing must not leave the vortex stuck at an enlarged scale after resuming.
- [ ] Add the short visual collapse on normal gather exit. During scene teardown clear immediately; do not wait on an animation or timer attached to a freed provider.
- [ ] Apply accessibility: replace violent scaling/orbiting with a restrained steady core/ring or subtle non-flashing emphasis under reduced motion, and respect the main session's current flash-strength policy.
- [ ] Verify the visual radius/height offset can be fine-tuned in the scene Inspector without changing gameplay gather parameters.

## Task 3: Integration and verification

- [ ] Confirm no additional hit_landed, damage, healing, Style or force application comes from the effect. Existing target gather/release observations must match a run with VFX disabled.
- [ ] In CombatTesting, inspect Stoke with zero targets, one target, a crowd and a resistant elite. No extra target effects should imply a resisted enemy was captured.
- [ ] Inspect repeated Stoke -> Circle release, weapon switching, moving the player and changing camera angle. Keep the core/ring legible without covering the damage numbers, health depletion effect or attack warnings.
- [ ] Inspect early-input Stoke loops and late-input loops. Each stroke must read as a distinct violent swell and constriction with only small variations, while the attraction point stays continuous. Compare one-target and crowd cases to confirm identical pulse counts.
- [ ] Run the new regression and complete existing suite in isolated user data; launch through the available Godot MCP tools and inspect errors.
- [ ] Record validation and retain this as a visual-only Lance feature.

## Handoff status

Plan only. No gameplay code, VFX assets, scenes, tests or git state were changed by this side-conversation request.
