# Saber Storm spatial cuts - approved design, revised during implementation

## User decisions
- Replace both Storm variants' physical blade-sweep identity with a Judgement Cut inspired storm of spatial slashes.
- Storm@Pass creates a spherical AOE with the player at its center at activation. The combo triggers it, with no extra command.
- Storm@L-Sweep creates a spherical AOE ahead of the player, with its nearest outer rim just in front of the player.
- Both spheres remain fixed at the cast position. They do not follow subsequent player movement.
- The player can move after activation and does not need to remain standing in the zone.
- Several real hits share the current total 14 damage per enemy. Real hits also generate multiple damage numbers and style events; the user explicitly selected this tradeoff.
- Enemies may escape between cuts and avoid subsequent damage. Early cuts must not pull, trap, or air-hold enemies.
- Both variants slam airborne enemies down on the finishing cut.
- Grounded finishing responses stay distinct: Pass pushes enemies away; L-Sweep knocks them down.
- The slash storm is a quick burst lasting about 0.6 seconds.
- Visual: dense crossing spatial cuts with thin white cores, violet edges, varied angles/depth, and a closing burst. No audio dependency or routine hit-stop.

## Implementation choices proposed for approval
- Use an editable radius of 3.2 m (doubled at the user's request), four real damage pulses of 3.5 each, and a 0.6 s field lifetime. Pulse times start at release and repeat about every 0.15 s; the closing cut is the fourth pulse. Tune in CombatTesting.
- Capture position/facing at activation. Use separate, independently expiring sphere ownership so a cast survives walking or chaining to the next attack.
- Release player movement at the existing first active tick (12 for Pass, 14 for L-Sweep, 10 for Overhead Storm). Preserve the combo graph and plasma signature; avoid a simultaneous old melee hit or duplicate damage budget.
- The L-Sweep sphere's forward offset should equal its radius plus a small body clearance; expose both for tuning.
- Explicit cancellation before release produces no field; once released, ordinary movement/dodge/weapon changes do not drag the field.
- Only the AOE applies Storm melee damage; remove the old blade contact so it cannot double-hit on top of the field.
- Early pulses deal damage without flinch, pull, knockback or air hold, allowing escape. Ground/air finishing reactions apply only to enemies still inside on the final pulse.
- Pass's finishing push is outward from its captured sphere center. L-Sweep retains its finishing knockdown. Elite immunity to the separate Mantis overhead throw remains unchanged.
- The existing charged-plasma signature remains separate: one original forward flight per charged Storm cast, not a new projectile per damage pulse.
- The VFX uses our Saber palette: many intersecting white/violet cuts across a spherical volume, a faint readable extent, and a closing flash. It introduces no sound dependency or hit-stop.

## Approaches
- Keep blade contact and add only spatial VFX: would not implement the user's spherical, independently persisting attack.
- Move the current actor hitbox with the player: would contradict the fixed cast-position decision and prevent clean independent lifetime.
- Selected proposal: a separately owned stationary spherical field, with timed real hit pulses and self-expiring VFX. The existing Storm animation provides its cast timing; field ownership releases player movement and survives subsequent movement/combos.

## Completion checks
- Pass sphere captures the player's release center; L-Sweep's near rim begins just ahead of the player's body. Both remain fixed after walking, dashing, or switching.
- The four pulses total 14 base damage per enemy if all connect. Leaving between pulses avoids remaining damage. New entrants receive only pulses they overlap.
- No old blade hit, repeated per-frame damage, or extra charged plasma flights.
- Player movement is restored after activation while combo transitions remain available.
- Early cuts do not immobilize enemies; final cut slams airborne targets and applies the selected grounded response.
- Fields/VFX stop on expiry, arena reset and run/scene teardown. Existing no-audio and soft/sparse hit-stop constraints remain.
- Regression and in-game checks cover damage, placement, movement release, persistence, reactions and visuals.

## Other authorized work still in progress
- Rocket Lance's three approved changes are implemented and its targeted regression passes; full verification is pending.
- User requested confirmed-hit damage numbers and enemy health depletion feedback: white lost-health segment holds briefly, then drains. This remains authorized work, independent of the Storm targeting discussion.
- Greatsword is audited but no new Greatsword specialization has been agreed yet.

## User revisions during implementation
- Double the shared sphere radius to 3.2 m. Forward centers are radius + 0.35 m ahead (3.55 m with defaults).
- Convert Overhead Cut (stable Up Slash node) into an additional forward Storm. Retain its original 14 total damage, heat, and finishing guard-break response; release movement at its original tick 10.
- Plasma charge now requires five confirmed positive-damage Saber hits. Whiffs and zero damage do not count. Once charged, attacks still emit one original forward flight each; switching away resets charge.
