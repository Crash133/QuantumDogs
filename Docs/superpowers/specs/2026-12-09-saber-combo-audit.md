# Saber combo audit

Status: user approved the Saber proposal (“sound good”, scoped “saber wise”); overhead guard-break and blade-following Storm implemented. See `Docs/superpowers/plans/2026-12-09-saber-specializations.md` for verification.

## Evidence
- `Assets/Weapons/saber.tres`: nine nodes. Light chain Swipe 1 -> Swipe 2 -> Pass -> L-Sweep <-> R-Sweep. Heavy branches: Swipe 1 -> Up Slash, Swipe 2 -> Swipe Rise, Pass -> Storm@Pass (can return to L-Sweep), L-Sweep -> Storm@L-Sweep (terminal).
- Base damage is 14 throughout. Light moves apply 24 authored ticks of flinch and a 1.5 m/s forward impulse. Swipe Rise already launches at 6 m/s. Storm@Pass pushes at 6 m/s; Storm@L-Sweep slams with 4 m/s horizontal impulse. Both Storm branches interrupt closed armor.
- All nine use the same actor-centered capsule, radius 0.6 and length 1.8. Existing per-node drift ranges from 0.18 to 0.58 m.
- `ChargedProjectileAbility`: five *started attacks* fill the charge (including misses). Charged state persists until switching away; every subsequent attack launches a piercing plasma flight at its first active tick. Flight copies the move's HitSpec, including its reaction, and has its own hit set. No changes proposed to this signature without user agreement.
- Engine inspection confirmed the mapped heavy clips exist. The selected Up Slash span is SaberHeavy1, 0.583–0.958 s: the sampled hand descends from rig-space y=1.807 through 1.551 to 1.035. It is an overhead cutting segment despite the move name. Swipe Rise uses SaberHeavy2; both Storm branches use SaberHeavy3, 0.608–1.608 s.
- Viewed Up Slash and Storm poses in CombatTesting using the production mounted rig. Runtime stderr clear. Stopped game and restored the temporary MCP project settings.

## Proposed direction
- Keep the light chain, Swipe Rise launcher, plasma signature and the two existing Storm outcomes.
- Candidate: make Up Slash a focused overhead guard-breaking cut. It currently has ordinary flinch despite its heavier animation/cue. A narrow contact profile and armor-opening response would provide an early precise heavy option without additional damage or hit-stop. Rename display to Overhead Cut if the user agrees; retain stable internal node identity.
- Candidate: specialize Storm contact geometry to match the shared sweeping animation, retaining the pushback versus slam distinction. Validate the sweep extent in motion before selecting an arc/cone or circular profile; do not assume 360 degrees from its name.
- User selected both candidates. Implemented using narrow actor contact for Overhead Cut and the existing blade marker for Storm; existing timings, damage, plasma signature and branch outcomes retained.

## Current implemented revision
The user replaced the blade-following Storm proposal with fixed spatial-cut fields and later converted Overhead Cut too. All three variants now use 3.2m spheres, four real cuts sharing14damage, and release player movement at cast. Pass is centered; L-Sweep and Overhead are forward with0.35m near-rim clearance. Original finishing grounded responses remain, and airborne targets are slammed. Plasma charge now counts five positive landed Saber hits instead of started attacks. See the Storm implementation ledger for current evidence.
