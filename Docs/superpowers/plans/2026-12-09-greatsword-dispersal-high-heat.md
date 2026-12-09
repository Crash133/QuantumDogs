# Greatsword Dispersal and High-Heat Motif Implementation Plan

## C0 decision superseding the original proposal

The user approved the reviewed move roles on 2026-12-09. Read
[the C0 handoff](2026-12-09-greatsword-c0-handoff.md) before C1-C3.
Slam/Earthquake use small forward pushes (4 m/s starting proposal); Slam Ground
and Circle use strong radial dispersal; Fissure launches forward/upward
(finishers start at 12 m/s horizontal, Fissure 6 m/s upward, subject to measured
tuning). Finishers can disperse already-down non-elites, and Fissure can launch
them. Preserve the existing deliberate aerial-follow opportunity. Keep all
base damage/heat, geometry, timing and elite restrictions intact. This replaces
the original all-moves-strong impulse proposal below; numeric tuning remains
unmeasured. C0 is complete; implementation has not been started by this review.

> **For agentic workers:** Use superpowers:executing-plans after the main session reviews this separate weapon proposal. This side conversation produced a plan only.

**Goal:** Make Greatsword the crowd-dispersal counterpart to Rocket Lance's pull: strong knockback and far launches against non-elite enemies, alongside its high heat damage.

**Architecture:** Author outward impulses per Greatsword attack and resolve them through the existing enemy reaction owner. Use a bounded per-hit displacement allowance when necessary rather than raising every weapon's knockback cap. Preserve damage/heat resolution, native collision and existing armor arbitration.

**Tech Stack:** Godot 4.7, GDScript, current HitSpec/HitData and EnemyReactionController.

**Spec:** User direction: “for the heavy sword we can have the motif of high knockback, launches non elite enemies far, so we can have it be a yin of the spear pull yang, alongside it's high heat damage.” The user explicitly requested that this remain separate from the other weapon's plan.

## User-directed intent

- Rocket Lance brings enemies together; Greatsword sends them apart.
- Non-elites receive the far-displacement/launch fantasy.
- Preserve Greatsword's high heat damage as a major part of its identity.
- Do not automatically extend the far-launch behavior to elites. Keep their armor/heat interaction meaningful.

## Proposed move allocation for main-session review

This mapping and the numeric starting values are implementation proposals, not values the user selected:

| Move | Proposed role |
|---|---|
| Slam | Strong committed forward knockback, retaining its knockdown character. |
| Earthquake | Broad forward crowd displacement, retaining its existing knockdown. |
| Slam Ground | Outward displacement from the impact area, retaining knockdown. |
| Fissure | The strongest upward-and-outward launch, landing non-elites well away. |
| Circle | Radial outward displacement around the actor, retaining knockdown. |

Suggested first-pass impulse: **12 m/s horizontal**, with **6 m/s upward for Fissure**, both parameterized. Target a visibly far, collision-limited displacement of roughly **4–7 m** in open space; measure the actual trajectory before accepting tuning. Let ordinary knockdown moves remain grounded instead of making every move the same aerial launcher.

Keep current baseline **25.2 damage** and **40 heat per hit**, existing timing/edges, and the existing soft/sparse Slam Ground time accent unless separately changed in the main weapon walkthrough. No added landing/wall damage, Style events or routine hit-stop.

## Current evidence and traps

- `Assets/Weapons/greatsword.tres`: five 54-tick moves, hit windows 20–34. Slam, Earthquake, Slam Ground and Circle request knockdown; Fissure uses the launch alias. Knockback vectors are currently zero.
- `EnemyReactionController._push()` clamps horizontal velocity to `EnemyReactionProfile.max_horizontal_speed`, currently commonly 8 m/s. Increasing only authored vectors above 8 will not achieve the proposed stronger impulse.
- Grounded velocity decays using the target profile. Actual travel depends on speed, deceleration, collision, airtime and holds; verify distance rather than assuming it from one number.
- `HitResolver` notifies `source.on_enemy_launched(target)` on accepted ordinary launches. Automatic player chase can undermine crowd dispersal. Review the current aerial-follow behavior and suppress **automatic forced chase for these dispersal launches** if needed, while retaining any deliberate follow-up input the design supports. Do not globally disable aerial follow.
- Circle currently has a hollow annular contact shape. Its geometry is a separate pending Greatsword specialization choice; this plan does not silently expand the footprint or add a damaging shockwave.
- A thrown/gathered/knocked-down enemy already has reaction ownership and priority rules. Do not implement a second movement writer in a VFX handler or weapon callback.

## Global constraints

- Keep this document and implementation independent of the other weapon's status/debuff work.
- Work in the existing checkout and preserve unrelated main-session changes.
- No teleports, direct transform animation of enemy bodies, or damage from presentation.
- Elites must not receive the new far-launch treatment, even during an armor opening; preserve their normal damage/heat response. Apply this restriction to Greatsword's new motif, not to every other weapon's launcher.
- Leave Rocket Lance's gather/pull mechanics intact.
- Use Godot APIs for scene changes and preserve native move-and-slide collision resolution.

## Proposed file responsibilities

- `Resources/Combat/greatsword_impact_tuning.tres` and `Scripts/Combat/greatsword_impact_tuning.gd`: tunable forward/radial speeds, Fissure upward speed, and a bounded displacement cap. Keep defaults independent of baseline health damage/heat.
- `Assets/Weapons/greatsword.tres`: per-move forward/radial impulse policy; preserve existing damage, heat, windows and graph.
- `Scripts/Combat/hit_spec.gd` / `hit_data.gd`: optional captured per-hit displacement settings if existing fields cannot express the policy. Neutral defaults preserve all other attacks.
- `Scripts/Combat/hit_resolver.gd`: resolve the authored direction once into world space; carry enough identity/policy to preserve the intended launch/follow behavior.
- `Scripts/Combat/enemy_reaction_controller.gd`: enforce non-elite-only stronger displacement, cap/deceleration and reaction takeover through the existing owner.
- `Scripts/Combat/combar_controller.gd` or its aerial-follow helper only if needed to distinguish dispersal launches from normal followable launches.
- `tests/greatsword_dispersal_test.gd`: native/body-level direction, distance, immunity and lifecycle regressions.

The main session should choose the smallest compatible data extension after inspecting its current code. Do not raise shared non-elite speed caps indiscriminately or create a parallel damage/reaction pipeline.

## Review focus

1. A large authored impulse must survive speed limiting only for the intended Greatsword hit.
2. Elites must stay out of the far-launch path regardless of armor opening/heat state.
3. Radial crowd hits must move each target away from the impact/actor, not send every target along one shared direction.
4. Walls, ledges, pause, death and reaction handoffs must release movement safely.
5. The player must retain the spacing benefit; an automatic aerial chase must not silently undo the dispersal.

## Task 1: Confirm the move allocation and create the bounded policy

- [ ] Main session reviews the proposed allocation above against its current Greatsword walkthrough; settle any deliberate move-role changes before code.
- [ ] Add failing tests proving that two targets on opposite sides receive opposite outward impulses, Fissure gets upward velocity, and ordinary damage/heat remain exactly 25.2/40 before existing build multipliers.
- [ ] Add a non-elite open-floor fixture that measures actual displacement. Test the chosen cap instead of checking only an authored velocity constant.
- [ ] Implement parameterized impact tuning and the minimum captured per-hit policy needed to bypass the ordinary 8 m/s clamp safely for these hits.
- [ ] Test that ordinary attacks from other weapons still use their original caps and reaction behavior.

## Task 2: Author the five moves and elite fallback

- [ ] Add failing real resolver tests for closed and opened elites: health/heat still apply, but no far launch or large dispersal impulse occurs.
- [ ] Resolve frontal hits along the committed attack frame. Resolve radial hits independently from impact center to each target, with a deterministic fallback for a target exactly at center.
- [ ] Preserve the existing reaction controller as sole movement owner. Apply the new impulse as part of accepted hit resolution, not a second synthetic hit after knockdown has already rejected it.
- [ ] Author the reviewed move mapping. Keep one health-damage application per accepted contact and no landing/wall bonus damage.
- [ ] Run targeted tests green, including airborne and already-reacting victims.

## Task 3: Collision, spacing and integration

- [ ] Test walls stop the impulse, landing clears residual travel, and death/reset cannot leave a body or player stuck.
- [ ] Verify that the far-launch spacing is retained instead of triggering an unintended automatic player chase. Scope any follow-policy adjustment to these hits only.
- [ ] In CombatTesting, compare a Lance gather followed by a Greatsword dispersal. Inspect single target, crowd and elite scenarios and measure the actual open-floor distance.
- [ ] Check normal/high-heat target responses and preserve heat-driven stagger. Do not introduce new armor-opening behavior without an explicit design choice.
- [ ] Run all existing regression scripts in isolated user data; inspect Godot runtime errors and review the diff. Keep existing soft/sparse hit-stop limits.

## Handoff status

This is a separate Greatsword proposal for the main session to analyze. No Greatsword code, resources or scenes were modified by this side conversation.
