# Mantis Ram and Throw Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans in the current checkout.

**Goal:** Give Ram and Overhead Throw distinct attack procedures while preserving every other Mantis move.

**Architecture:** Use the existing per-weapon ability runtime for bounded Ram movement and the existing resolved-hit reaction system for target impulses. Capture move identity on hit proxies. Avoid a second damage application, new global hit-stop, or collision-body teleports.

**Spec:** User approved Ram as a short committed forward strike with controlled pushback. User chose Throw to toss the target over the player and land behind, and explicitly prohibited throwing elites even with armor open.

**Tech Stack:** Godot 4.7, GDScript, authored weapon resources.

## Constraints
- Keep the other Mantis nodes, damage, heat, hit windows, and combo edges unchanged.
- Movement must stop on hit, wall, cancellation, death, switch and natural completion.
- Respect closed elite armor and existing reaction ownership.
- Test in the standalone CombatTesting scene; no profile writes or worktrees.

## Tasks
- [x] Red regression: actual Mantis branch into Ram owns a short bounded movement window and resolves pushback without changing damage; cancellation and completion release movement.
- [x] Add a dedicated Ram ability/config and author only Ram's pushback/ability data. Run regression green.
- [x] Resolve Throw's requested trajectory, implement using current reaction ownership, test resistance, airborne follow-up, wall collision, drone and landing behavior.
- [x] Run the full suite, inspect both moves in the test scene, review final changes.

## Implementation and verification
- Ram: a maximum 0.8 m committed burst at ticks 2–8, stops on its own accepted contact and suppresses generic drift during recovery. Serial matching excludes lingering contacts from an older swing. Uses normal body collision; no teleport or invulnerability. Base damage 10, heat and hit windows unchanged. Pushback 4 m/s, normal reaction deceleration.
- Throw: at confirmed contact, snapshot an endpoint 1.8 m behind the attacker in the attack frame. Ballistic rise 2.1 m, nominal flight 0.8 s, collision-resolved by the existing Enemy body. Landing enters the existing knockdown state and deals no additional damage. No player aerial-follow, no new hit-stop. Tune on the Throw HitSpec.
- `can_be_thrown` is false on the elite reaction profile, independent of armor openings. Drones retain an accepted throw rather than overriding it with their normal drop.
- EnemyReactionController remains the only reaction owner. Throw suppresses routine air holds and apex pauses; explicit slam/knockdown can supersede it. Source references are not retained by the arc.
- Read-only review found a launcher follow-up could break the arc: reproduced red, corrected to retain throw ownership, regression green. No remaining important findings.
- In-game checks: Throw reached y=1.913 m above/in front of the player, then landed at z=1.8 m behind with knockdown. Actual Ram branch moved the player about 0.8 m, pushed the enemy back, and released movement on completion. Runtime stderr clear.
- Tests cover actual combo transitions, own/stale Ram hit distinction, completion/cancel, throw landing, follow-up Uppercut, no landing damage, initial airborne impulse replacement, permanent elite immunity, flying targets, and walls. Final full suite: 23 passed, zero failures or script errors.

## Ongoing goal
User requested an active goal covering every Mantis, Saber, Rocket Lance and Greatsword combo. Finish this verified Mantis pair first; the remaining Mantis moves stay as authored. Continue with Saber, then Lance and Greatsword, defining further specializations with the user before implementing them.
