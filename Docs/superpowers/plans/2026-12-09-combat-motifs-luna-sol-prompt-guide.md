# Combat motifs: Luna implementation and Sol audit prompt guide

This is a handoff guide only. Creating it does not start implementation or delegate work. Use these prompts in the main session, with Luna implementing bounded tasks and Sol reviewing and revising the results.

## Source plans

- [Lance attraction black hole](2026-12-09-lance-attraction-black-hole-vfx.md)
- [Mantis weakening and faulty circuit](2026-12-09-mantis-weakening-faulty-circuit.md)
- [Greatsword dispersal and high heat](2026-12-09-greatsword-dispersal-high-heat.md)
- [Step 0 integration map and A1 starting handoff](2026-12-09-combat-motifs-integration-map.md)

The source plans contain the detailed requirements and proposed interfaces. Read the relevant source plan before each feature. This guide groups its checkbox steps into bounded prompts; every task follows the test, implementation and verification cycle below. Source filenames and interfaces describe the inspected code at planning time: confirm their current equivalents rather than creating duplicate systems.

## How to use this guide

1. Give Sol the initial review prompt.
2. Apply the shared instructions below to every implementation/review session.
3. Run the Lance prompts in order, then its Sol gate.
4. Run the Mantis prompts in order, then its Sol gate.
5. Run the Greatsword design gate, implementation prompts and Sol gate.
6. Finish with Sol's cross-feature audit.

Execute sequentially in the existing checkout. Do not let multiple implementers edit shared files concurrently. Pass the preceding handoff to the next worker. If a task fails its checks, repair it before continuing. The user or main session selects the model; the prompts do not change models automatically.

## Shared instructions — include with every prompt

```text
Work in C:/Dev/QuantumDogs in the existing checkout, without a worktree.
Read AGENTS.md and preserve unrelated and pre-existing uncommitted work.
Do not stage, commit, reset, stash or discard work unless the user asks.
Do only the task below; do not begin the next task automatically.

This is Godot 4.7. Follow local Godot instructions: start engine work with
godot_status, then godot_project_info; use Godot 4/GDScript 2 APIs. Verify
unfamiliar APIs using available current documentation tools. Change scenes
through Godot scene/node tools and save with godot_scene_save; do not
hand-edit .tscn text. Do not modify .godot or lose resource UID/import files.
If a required tool or engine check is unavailable, report the specific
limitation and leave the corresponding verification explicitly incomplete.
Missing godot_status alone does not block implementation: discover available
Godot tools and continue with godot_project_info when available. If MCP is
unavailable, use the installed Godot executable for script checks and targeted
tests where possible. Do not claim these replace missing MCP or visual checks.
Do not hand-edit scenes as a fallback; leave tool-dependent scene work blocked
and report it. Continue independent script/test work that can be verified.

Read the relevant source plan and preceding handoff. Inspect current code;
reuse authoritative damage, presentation, lifecycle and reaction hooks.
Preserve ongoing Storm/Judgement Cut, damage-number, health-depletion,
combo, Ram/Throw, elite-immunity and other main-session changes.
No audio dependency. Keep hit-stop sparse and soft. Do not rebalance damage,
heat, input windows, geometry or combo edges outside the explicit task.

For new behavior: write a meaningful failing regression, run it to confirm
the expected failure, implement the smallest coherent change, then run it
green. Do not add tests that merely repeat implementation constants.
Run checks appropriate to this task; reserve the complete suite and full
CombatTesting walkthrough for feature gates unless failures require more.
Do not claim visual validation from a headless test alone.

Finish with a concise handoff: task ID, files changed by this task, public
interfaces, tests/commands and actual results, remaining limitations, and
integration notes. Distinguish authored values from measured behavior.
Do not attribute pre-existing changes to yourself or overwrite them.
```

## Step 0 — Sol: review the plans and current integration points

```text
Review all three source plans named in this guide against the current
checkout. This step is read-only. Do not implement features yet.

Confirm authoritative hooks for accepted player damage, resolved weapon
identity, enemy-local time, health/status presentation, gathering phases,
reaction movement and launch follow behavior. Identify overlapping existing
work so Luna can extend it rather than create a parallel system.

Confirm the task boundaries and acceptance checks below. Separate agreed
requirements from proposed defaults. In particular, Greatsword move roles,
12 m/s horizontal impulse, 6 m/s Fissure lift and 4–7 m travel are proposals
requiring review against current animations and mechanics, not pre-approved
damage or geometry changes.

Return a concrete integration map, necessary corrections to the handoff,
and any unresolved design decisions. Resolve routine implementation choices
from existing patterns. Escalate only a real gameplay choice that cannot be
inferred from the user's requirements. No delegation or implementation in
this review step.
```

## Plan A — Lance attraction black hole

**Latest gameplay clarification:** All Lance combo attacks can enroll only
enemies they actually strike into the existing pull. No proximity aura.
Keep those targets gathering through the full chain, then release using the
existing procedure. Only Stoke performs expansion/constriction; other moves
keep the effect steady. The closing explosion stays visual-only. Read the
source plan's "Latest gameplay clarification: landed Lance attacks pull"
before any older prompt. It overrides Stoke-only gather lifetime and immediate
Circle@Stoke release checks. Extend authoritative gathering, not VFX forces;
include real movement/elite/contact parity tests in implementation and audit.

**Revision notice (2026-12-09):** Read the source plan's opening section,
"Current revision: all Lance combos and a closing explosion", before executing
any A task. It supersedes the older prompts below wherever they require
Stoke-only visibility, cleanup at Circle@Stoke, or no closing explosion.
Extend the current implementation: one visual throughout each full Lance chain,
one visual-only explosion at natural chain completion, Stoke-only stroke pulses,
and interruption/reset cleanup. The source revision contains replacement A1-A3
acceptance checks. Do not change gathering mechanics to widen visual lifetime.
Existing A4 audits must include the revised lifetime, anchor and explosion checks.
User clarification: only Stoke performs attack-driven expansion/constriction;
all other Lance attacks keep the black hole steady. The combo-ending explosion
is separate from these Stoke pulses. Test non-Stoke phases produce no pulses.

### A1 — Luna: provider lifecycle and one pulse per stroke

```text
Implement Task 1 of the Lance source plan: provider-driven presentation
lifecycle. Read Docs/superpowers/plans/2026-12-09-combat-motifs-integration-map.md
first. That file is the preceding Step 0 handoff for A1; there is no earlier
implementation handoff required for this first task.

Write and run failing tests for: no effect at idle; exactly one continuous
effect during five Stoke loops and beyond existing VFX lifetime caps;
following the provider's real gather_position through movement/turning;
and cleanup on Circle@Stoke, cancellation, switching, death, provider/world
deletion, rebinding and reset.

Test three distinct attack keys yield three pulses in the same effect;
duplicate phase delivery and multiple victims produce no extra pulses.
Ignore Circle@Stoke's shared presentation variant when gathering has ended.

Implement a minimal presenter lifecycle with at most one effect per provider.
Use authoritative is_gathering/gather_position equivalents. Keep optional
visual height offset separate from gameplay distance. Consume one owning
Stoke first-active/trail phase per owner/attack serial; do not trigger per
hit or hard-code frame 9. Handle activation and phase callbacks in the same
frame without spawning twice. Use the source plan's bind, accessibility,
clear and pulse contracts, adapting only to established current interfaces.

Provide the smallest effect contract needed to exercise lifecycle now;
the complete appearance belongs to A2. Run targeted tests green and hand off.
No gathering forces, hit events, damage, Style or audio changes.
```

### A2 — Luna: continuous vortex and expansion/constriction

```text
Implement Task 2 of the Lance plan using A1's single persistent effect.

Create the tunable local dark core, cyan ring and inward spiral streaks.
Use lightweight unlit geometry/materials, bounded reusable streak geometry,
no new lights, physics nodes or screen-wide distortion. Starting proposals:
core radius .18 m, ring outer radius .55 m, streak radius .75 m, eight streaks,
ring rotation 60 degrees/s, optional visual Y offset .6 m, exit fade .12 s.
Expose the useful visual parameters for Inspector tuning.

Each Stoke stroke swells violently and constricts in the same effect:
baseline scale 1 -> 1.8 over .04 s -> 1 over .14 s. These are tunable starting
values. Use bounded seeded variation around +/-8 degrees and +/-5% strength,
hard maximum scale 2. Targets are baseline-relative; never accumulate scale
or drift the center. Keep inward flow throughout. This is not an explosion:
no outward debris, damage, force or final blast.

Test overlapping/rapid pulses remain bounded and return to baseline. Align
timing with actor-local simulation/pause behavior. On normal exit cancel
the pulse and collapse from the current appearance; teardown clears at once.
Reduced motion removes violent scaling/orbiting and keeps a restrained
steady readable effect; honor current flash-strength policy.

Run focused envelope/accessibility/lifecycle regressions. Save authored
scenes through Godot tools. Hand off for A3; do not claim visual approval yet.
```

### A3 — Luna: gameplay parity and CombatTesting evidence

```text
Complete Task 3 of the Lance plan. Verify VFX enabled versus disabled has
identical gather/release, damage, hit_landed, Style and force behavior.

Use CombatTesting to inspect zero targets, one target, a crowd and a resistant
elite; early and late Stoke loops; movement/camera changes; Stoke -> Circle;
switching, death and reset. Each stroke must give one pulse regardless of
victim count, retain a continuous center, and settle back without growth.
Do not imply that a resistant elite was captured.

Check combat readability beside damage numbers, health depletion and attack
warnings; verify reduced motion and Inspector tuning. Run targeted tests and
the complete discovered regression suite using isolated test user data.
Run godot_run_start in process mode and inspect godot_run_output at error
level. Record actual results and visual observations, plus unavailable checks.
Prepare the feature handoff for Sol. Do not begin Mantis.
```

### A4 — Sol: audit, revise and verify Lance

```text
Independently audit the current Lance feature against the source plan and
A1–A3 handoffs. Inspect actual code and scenes rather than trusting summaries.
Keep the review scoped to this feature and its integration changes.

Focus on one-effect ownership, lifetime caps, callback ordering, strike
deduplication, Circle@Stoke filtering, moving anchors, bounded pulse overlap,
actor-local timing, accessibility and all teardown paths. Verify the feature
adds no combat mechanics, damage, forces, hits or Style events. Inspect the
effect in CombatTesting for pulse shape and visual obstruction.

Revise defects directly with regression coverage, preserving unrelated work.
Rerun affected checks after fixes and inspect runtime errors. Report findings
by severity, fixes, measured verification and remaining limitations. Mark
this gate passed only with evidence; otherwise identify the exact blocker.
Do not start the next feature in this audit task.
```

## Plan B — Mantis weakening and faulty-circuit indicator

### B1 — Luna: tunable per-enemy weakening state

```text
Implement Task 1 of the Mantis plan after the Lance gate passes.

Create the Inspector-editable tuning and lightweight per-enemy state using
the planned API or the reviewed existing equivalent. Defaults: .05 damage
bonus per Mantis hit, .25 maximum bonus, 2 s expiry without another landed
Mantis hit. Never store per-enemy stacks/time in a shared Resource.

Run failing tests first: initial multiplier 1; one hit 1.05; two hits 1.10;
five or more 1.25. Non-default .075 step/.25 cap gives .075, .15, .225, .25
bonuses; derive stack cap with float tolerance instead of hard-coding five.
Test independent enemies, expiry, refresh even at cap, clear/death/reset,
and zero/negative/nonfinite tuning failing safely.

Implement state, enemy ownership and advancement on enemy-local simulation
time so pause/execution reservations do not accidentally consume duration.
Signal actual state changes/clear rather than every frame. Run tests green.
Damage-path integration belongs to B2, visuals to B3. Hand off interfaces.
```

### B2 — Luna: accepted-hit damage and Mantis buildup

```text
Implement Task 2 of the Mantis plan using the authoritative current damage
path and B1 state. First write real resolver/enemy integration regressions.

At 100 HP, a 10-base-damage Mantis hit leaves 90 HP and one stack; the second
leaves 79.5 and two stacks; another weapon's 20-base-damage hit leaves 57.5
without adding stacks or refreshing the Mantis timer. All player weapons,
including projectiles, benefit. The current hit uses pre-existing stacks.

Test misses, parries, blocked/zero-damage hits, dead targets and incoming
enemy damage add nothing. Reaction resistance is distinct from blocked
damage: a damaging elite hit may weaken without opening armor or changing
throw immunity, heat, stun or knockback. Preserve closed/open elite behavior.

Capture the Mantis tuning on eligible HitSpecs without replacing effect
fields used by launch/gather. Use resolved hit identity: a lingering Mantis
hit after switching still builds; another weapon's hit while Mantis is
equipped does not. Do not rely solely on the host's equipped-weapon filter.

Apply the validated incoming damage multiplier exactly once after source,
weapon and parry validation, before health application. Apply/refresh stacks
only after a positive accepted Mantis hit on a surviving target, using the
prior bonus for that hit. Keep final damage reporting consistent with health
loss and damage numbers; never emit synthetic hits or extra Style awards.
Targets without the optional multiplier hook retain neutral behavior.

Run tests green, verify existing Mantis effects and combat values are intact,
and hand off. Do not implement the indicator in this task.
```

### B3 — Luna: faulty-circuit billboard and stack count

```text
Implement Task 3 of the Mantis plan. Use a broken circuit trace with a small
spark and readable ×N counter, not a shield or tiny stack pips.

Test hidden at zero, visible at ×1, updated to ×3, hidden on expiry/clear,
and safe disconnection on rebind/free. Create a small native SVG icon and
reusable camera-facing indicator using Godot scene tools. Start around
24 px apparent icon size and 18 px count; expose size, offset, glow and
flicker for tuning using verified Godot 4.7 billboard/fixed-size support.

Anchor above each enemy's health display, respecting elite height and world
occlusion. Preserve current bar fill/depletion material and damage-number
space. State drives presentation only; presentation must not affect damage.

Use steady active glow plus a restrained stack-gain flicker, proposed at
most 80 ms. Reduced motion or zero flash strength removes flicker but keeps
icon/count. A capped timer refresh must not falsely announce a new stack.
Test accessibility/lifecycle, then inspect ordinary/elite targets at near/far
distances and in a crowd. Hand off actual visual findings for B4.
```

### B4 — Luna: Mantis integration and feature verification

```text
Complete Task 4 of the Mantis plan. Reconcile with current damage-number,
health-depletion and status hooks: one authoritative multiplier and one
indicator per enemy, no duplicated pipeline.

Run new regressions and the complete discovered suite in isolated test user
data. In CombatTesting demonstrate Mantis buildup, switch to other weapons,
boosted displayed damage, Mantis-only refresh, expiry, cap, separate enemies,
death/reset and unchanged elite armor/throw rules. Confirm Inspector tuning
defaults 5%/25%/2 s and that saved Resources contain no target state.

Launch in process mode through Godot MCP and inspect error output. Record
results and outstanding limitations. Prepare the handoff for Sol and stop;
do not begin Greatsword.
```

### B5 — Sol: audit, revise and verify Mantis

```text
Independently audit the Mantis feature against its source plan and B1–B4.
Inspect authoritative damage and acceptance ordering, not only state tests.

Try first-hit self-amplification, duplicate multiplication, overkill/death,
blocked versus reaction-resisted hits, weapon switching, lingering contacts,
projectiles, another weapon refreshing the timer, independent enemies,
pause/execution time, invalid tuning and non-divisible caps. Confirm all
weapons benefit while Mantis alone builds and refreshes. Confirm damage
numbers match the resolved result and Style/hit counts are unchanged.

Inspect the faulty-circuit count in CombatTesting alongside depletion and
damage numbers. Check occlusion, accessibility, expiry and teardown. Audit
that no shared Resource holds instance state and existing Mantis procedures,
elite armor and throw immunity remain intact.

Fix defects directly with regressions, rerun affected checks and inspect
runtime errors. Return severity-ranked findings, fixes, actual verification
and a pass or specific remaining blocker. Do not start Greatsword here.
```

## Plan C — Greatsword dispersal and high heat

### C0 — Sol: settle move allocation before implementation

```text
Review the Greatsword proposal against current animations, combo graph and
reaction mechanics. This step is read-only. High knockback/far launch of
non-elites, complementing Lance pull, is the agreed motif; per-move allocation
and starting velocities are proposals.

Review: Slam forward push plus knockdown; Earthquake broad forward push;
Slam Ground outward impact displacement; Fissure strongest up-and-out launch;
Circle radial push. Do not silently change Circle's hollow coverage. Review
12 m/s horizontal, 6 m/s Fissure lift and 4–7 m open-floor travel as starting
targets, considering current drag, collision and movement caps.

Return a concrete move-to-policy/tuning table and acceptance criteria using
the current checkout. Preserve base damage/heat (plan baseline 25.2/40),
timings and geometry; flag any divergence already present rather than
overwriting current authorized work. Determine whether these launches need
a scoped automatic-follow policy to preserve distance without disabling
deliberate chase or other weapons' launches. Resolve a genuine unapproved
gameplay choice with the main session before Luna authors those moves.
```

### C1 — Luna: bounded per-hit dispersal policy

```text
Implement Task 1 of the Greatsword plan using Sol's C0 reviewed table.
Do not invent a new move allocation or globally raise movement caps.

Write and run failing tests: opposite-side radial targets receive opposite
outward impulses; Fissure gains lift; current agreed base damage/heat remain
unchanged. Measure actual non-elite open-floor displacement, not merely an
authored velocity. Test other weapons retain their ordinary movement caps.

Create parameterized impact tuning and the minimum captured per-hit policy
needed to permit the reviewed dispersal beyond the ordinary horizontal
clamp. Keep the allowance bounded and scoped to these Greatsword hits.
Reuse the existing reaction controller as sole movement owner; no direct
transform teleport or synthetic second hit. Run policy tests green and hand
off before authoring all five moves in C2.
```

### C2 — Luna: five moves and elite fallback

```text
Implement Task 2 of the Greatsword plan with C0's exact reviewed allocation
and C1's policy. First test real accepted resolver hits on closed and open
elites: normal damage/heat remain, but the new far launch/large displacement
never applies. Scope this exclusion to this motif; preserve other weapons.

Resolve frontal impulses in the committed attack frame. Resolve radial
impulses per victim from the real impact center with a deterministic fallback
for exact-center overlap. Apply through accepted reaction resolution before
knockdown can discard the impulse; keep one health-damage application.

Author the five reviewed moves without changing damage, heat, hit windows,
combo links, geometry or coverage. No bonus landing/wall damage or Style.
Exercise airborne and already-reacting victims, as well as ordinary grounded
targets. Run targeted tests green and hand off for collision integration.
```

### C3 — Luna: collision, spacing and integration

```text
Complete Task 3 of the Greatsword plan. Test walls stop movement, landing
clears residual travel, and death/reset leave neither enemy nor player stuck.
Measure actual open-floor travel against C0's reviewed target.

Check automatic aerial chase does not undo intended dispersal. If needed,
implement only the reviewed per-hit follow policy; preserve deliberate
follow input and other weapons' launch behavior. Verify normal/high-heat
targets still use existing heat-driven stagger with no new armor opening.

In CombatTesting compare Lance gather followed by Greatsword dispersal on
one target, a crowd and elites. Check each of the five moves, walls, airborne
targets and repeated hits. Preserve sparse/soft hit-stop. Run the complete
discovered regression suite in isolated test user data, launch via Godot MCP
in process mode, inspect errors, and prepare Sol's measured handoff.
```

### C4 — Sol: audit, revise and verify Greatsword

```text
Independently audit Greatsword against the source plan, C0 decision table and
C1–C3 results. Check real movement, not only Resource values or mocked tests.

Prioritize reaction-controller ownership, bounded per-hit cap bypass, radial
versus committed-frame direction, exact-center fallback, already-airborne/
knocked-down victims, open and closed elites, walls, landing/reset and scoped
automatic-follow behavior. Verify other weapons keep their original caps
and launch behavior. Confirm damage, heat, combo edges, hit windows, Circle
coverage and hit/Style counts did not change unintentionally.

Inspect all five moves in CombatTesting and the pull/push contrast with
Lance. Fix defects directly with regression coverage, rerun affected checks
and inspect runtime errors. Return severity-ranked findings, fixes, measured
travel, actual validation and a pass or exact unresolved blocker.
```

## Final step — Sol: cross-feature audit and release handoff

```text
Review all three integrated features and their feature-gate reports. Inspect
shared files changed across the tasks and ensure later work did not regress
earlier work. Preserve unrelated main-session changes.

Run the complete discovered regression suite with isolated test user data.
Use CombatTesting to exercise this sequence: Mantis weakens an enemy; another
weapon benefits without refreshing; Lance gathers with one pulse per Stoke;
Greatsword disperses non-elites; elites retain their movement protections;
weakening expires; death/switch/reset cleans everything. Verify damage
numbers and health depletion coexist with status/vortex presentation.

Also check crowd behavior, paused/local-time behavior, reduced motion/flash
settings, walls, repeated loops and arena resets. Confirm no extra hit/Style
events, audio dependencies, added routine hit-stop, duplicated presenters,
shared per-enemy state, leaked VFX or global movement-cap changes.

Launch with godot_run_start mode process and inspect godot_run_output level
error. Fix integration defects with focused regressions and rerun affected
checks. Review only task-attributable changes without discarding unrelated
work. Do not stage or commit unless the user requests it.

Return a concise final handoff: implemented behavior; editable parameters
and their locations; tests and runtime/visual evidence; severity-ranked
remaining findings or explicit none found; and any checks that could not be
completed. Do not call the work complete while a required gate is failing
or unverified. Identify optional aesthetic tuning separately from defects.
```

## Tracking

- [ ] Step 0: Sol integration review
- [ ] A1: Lance lifecycle and strike pulses
- [ ] A2: Lance vortex appearance and envelope
- [ ] A3: Lance integration verification
- [ ] A4: Sol Lance gate
- [ ] B1: Weakening tuning/state
- [ ] B2: Damage integration and Mantis buildup
- [ ] B3: Faulty-circuit indicator
- [ ] B4: Mantis integration verification
- [ ] B5: Sol Mantis gate
- [ ] C0: Sol Greatsword design gate
- [ ] C1: Bounded dispersal policy
- [ ] C2: Five moves and elite fallback
- [ ] C3: Collision/spacing integration
- [ ] C4: Sol Greatsword gate
- [ ] Final: Sol cross-feature audit

All boxes are intentionally unchecked. This document records prompts, not
implementation progress or verification results.
