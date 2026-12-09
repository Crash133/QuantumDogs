# Greatsword combo audit

Status: graph, hit profiles and mapped clip poses inspected. No Greatsword gameplay edits made; proposals await the weapon walkthrough.

## Existing graph and mechanics
- Light chain: Slam -> Earthquake -> Fissure.
- Heavy branches: Slam -> Slam Ground, Earthquake -> Circle. Both heavy branches terminate.
- Every move lasts 54 ticks, hits at 20–34 and accepts links at 24–46. Every move deals 25.2 base damage, 18 ticks of stun and 40 heat. Drift is 0.35 m per full attack; no weapon ability runtimes are authored.
- Slam, Earthquake and Slam Ground all use the same 2.5 x 1 x 2.5 m box and request the same knockdown reaction. They differ in animation, but have no authored expanding ground wave, separate ground-impact procedure, range progression or directional impulse.
- Fissure uses that same box and already launches through `effect = launch`.
- Circle uses an annulus: radius 3.5 m, thickness 0.6 m, height 1.2 m. Native inner/outer radii are 2.9/4.1 m before target capsule expansion. Its actor placement is offset 0.9 m forward like the other contacts. Close targets may be inside its empty center.
- No Greatsword HitSpec currently interrupts closed armor. Heat/stagger may still produce an opening through the existing enemy systems; do not treat this as proof that armor opening is broken.
- The completed silent feedback pass removed the common heavy-hit near-freeze. Only confirmed Slam Ground contacts request the soft 35 ms / 85% time dip, with one accent per swing, including lingering/crowd contacts. Execution remains separate.

## Animation evidence
- Inspected the production mounted rig and sampled hand trajectories throughout the selected spans.
- Slam: BigSwordLight1, 0–1.333 s; Earthquake: BigSwordLight2, 0–1.417 s; Fissure: BigSwordLight3, 0–1.167 s; Slam Ground: BigSwordHeavy1, 0.183–1.983 s; Circle: BigSwordHeavy2, 0–1.417 s.
- Slam Ground's active-window samples descend: rig-space hand y approximately 1.175 at tick 20, 0.889 at 27, and 0.595 at 34. This supports checking a distinct downward ground-contact release rather than inferring impact from the move name alone.
- Viewed the mounted Circle pose. Blade-tip trajectory and actual ground contact should determine final specialized impact timing; hand position alone does not prove tip/floor contact.
- Runtime stderr clear; stopped the game and restored temporary MCP project settings.

## Candidates for discussion
1. Slam Ground: a distinct, timed ground-impact procedure, with one shared damage application per target and a bounded ground shock area. Preserve damage and soft/sparse time feedback.
2. Earthquake: decide whether its role should be forward ground pressure/range control, since it currently duplicates Slam's contact and reaction.
3. Circle: decide whether the hollow outer ring is intentional or whether close-range spinning blade coverage should be filled/swept and actor-centered.
4. Keep Slam as the basic heavy strike and Fissure as the launcher unless the user requests changes.

No implementation design has been approved for these candidates. Avoid adding damage waves or armor breaks merely because the names suggest them.
