---
name: combat-feel-polish
description: Use when attacks, hits or damage in a game feel flat, weak, floaty, unresponsive or "not juicy", or when adding or tuning hit feedback such as hit-stop, hit flash, knockback, screen shake, hit sounds, impact VFX, health bars, damage numbers, crits, combos or finishers, in any engine (Godot, Unity, Unreal, web, custom).
---

# Combat Feel Polish

## Core principle

The damage value never changes. The *feel* comes from feedback layered around the hit. A hit where "the health just drops" reads as dead. Every hit should answer three questions for the player: **Did I hit? How hard? What did it cost them?**

Feedback lives on six channels: **time, target, sound, VFX, health bar, damage number.** Polish means covering all six, scaled by hit weight.

## Workflow

1. **Audit.** Find the code path that runs when a hit lands (the damage function, `on_hit`, the hurtbox callback). List which of the six channels it already drives. Do not rewrite combat logic: feedback hangs off this one event.
2. **Add one hit-feedback entry point** called from that path with `(target, damage, hit_type, direction, combo_count)`. Every channel reads from these values.
3. **Add the missing layers in the order of the table below.** Earlier rows give the most feel per line of code.
4. **Scale everything by hit weight.** Derive one `weight` (0..1) from damage, crit and finisher status, and drive durations and magnitudes from it.
5. **Tune.** Toggle each layer on and off on the same attack. Keep a layer only if the hit feels worse without it. Values below are starting points, not rules.

## Quick reference

| # | Channel | What to do | Starting values |
|---|---|---|---|
| 1 | Time | **Hit-stop**: freeze the attacker and target (or the whole game) on impact | 40–100 ms; longest on finishers |
| 2 | Target | **Flash pure white** on impact | 1–3 frames (~50 ms) |
| 3 | Target | **Squash** on impact, spring back | scale (1.2, 0.8) → (1, 1) over ~100 ms, ease-out/spring |
| 4 | Target | **Knockback** along the attack direction on every swing | short impulse, fast decay |
| 5 | Sound | **Layer** the base hit with a **heavy crunch** | two samples played together |
| 6 | Sound | **Raise the pitch with each consecutive hit**; reset when the combo ends | ×1.06 per hit (≈ +1 semitone), capped; ±3% random |
| 7 | VFX | **Bright slash arc** following the swing | lasts as long as the swing |
| 8 | VFX | **Spark burst** at the contact point | 6–15 particles, short lifetime |
| 9 | Health bar | **Never jump**: drain the fill smoothly | lerp over ~150 ms |
| 10 | Health bar | **Damage chunk**: leave the lost segment visible in **white** (red and orange blend in), **hold a beat, then drain** | hold 0.3–0.5 s, drain ~0.3 s; a new hit restarts the hold |
| 11 | Health bar | **Shake + flash + scale punch** the bar on every hit | punch ~1.1×, shake 2–4 px, ~150 ms |
| 12 | Health bar | **Color by state**: green → yellow → red | >50% / 25–50% / <25% |
| 13 | Damage number | **Pop**: scale up fast, overshoot, settle | 0.5 → 1.3 in ~80 ms → 1.0 by ~200 ms (ease-out-back) |
| 14 | Damage number | **Arc**: throw upward, let gravity pull it down to the side; **alternate sides** so stacked numbers don't overlap | lifetime 0.7–1.0 s |
| 15 | Damage number | **Size by damage**: small hit small, big hit big | `lerp(0.8, 1.6, clamp(dmg / big_hit, 0, 1))` |
| 16 | Damage number | **Color by type** | white = normal, orange/red = crit, green = heal |
| 17 | Damage number | **Crits**: hot color + **bold** + **shake** | shake ±2–3 px for the first ~200 ms |
| 18 | Damage number | **Shrink-fade out**; never just vanish | scale → 0 and alpha → 0 over the last ~150 ms |
| 19 | Combo | **Chain fast hits into a crit multiplier** | combo window ~0.5–1 s between hits |
| 20 | Finisher | **Shatter** the enemy on the killing blow (break it into pieces) | plus max hit-stop and the biggest shake |
| 21 | Heal | **Fill the bar smoothly** with **sparkles at its leading edge** | same lerp as the drain |

## Example: the hit-feedback entry point (engine-agnostic pseudocode)

```text
on_hit(target, damage, hit_type, dir, combo):
    weight = clamp(damage / BIG_HIT, 0, 1)
    if hit_type == CRIT:     weight = max(weight, 0.7)
    if target.hp - damage <= 0: hit_type = FINISHER; weight = 1

    hitstop(lerp(0.04, 0.10, weight))              # time: freeze first, sells impact
    target.flash_white(0.05)
    target.squash(lerp(1.1, 1.3, weight), 0.1)
    target.knockback(dir * lerp(KB_MIN, KB_MAX, weight))

    play(HIT_SFX,    pitch = min(1.06 ** combo, MAX_PITCH) * rand(0.97, 1.03))
    play(CRUNCH_SFX, volume = weight)              # heavy layer scales with weight

    spawn_slash_arc(attacker.swing_path)
    spawn_sparks(contact_point, count = lerp(6, 15, weight))

    health_bar.apply(damage)    # fill lerps; white chunk holds, then drains; shake/flash/punch
    spawn_damage_number(damage, hit_type, side = (combo % 2 == 0) ? LEFT : RIGHT)

    if hit_type == FINISHER: target.shatter()
```

## Common mistakes

- **Snapping the health bar** to its new value. The player never sees what they lost. Drain it, and leave the white chunk.
- **A red or orange damage chunk** on a red bar: it blends in. Use white.
- **Draining the chunk immediately.** The "wait a beat" is what makes the loss readable.
- **All damage numbers the same size, color and path.** Size, color and direction are free information.
- **Numbers that pop out of existence.** Shrink-fade them.
- **The same pitch on every hit.** Repetition sounds mechanical; pitch up with the combo.
- **Hit-stop on everything at max length.** It makes combat sluggish. Scale it by weight and save the longest for finishers.
- **Freezing only the visuals while input keeps running.** Hit-stop should pause the attacker and target together, or the swing desyncs.
- **Feedback spread across many call sites.** Keep it behind one `on_hit` so tuning happens in one place.

## Done when

- [ ] Every hit drives all six channels (time, target, sound, VFX, bar, number).
- [ ] Heavy, crit and finisher hits are clearly distinguishable without reading the numbers.
- [ ] The health bar shows the lost segment in white before draining.
- [ ] Fast combos produce readable, non-overlapping numbers and rising pitch.
- [ ] Every value is a named constant, so it can be tuned in one place.
