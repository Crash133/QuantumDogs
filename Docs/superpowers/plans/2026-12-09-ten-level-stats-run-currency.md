# Levels 1–10 and run-scoped Style Points

Supersedes the five-level stat plan. User requested level 1 as the baseline, then changed the cap to 10 without making stats too strong. Unspent currency must not carry between runs.

## Implementation
- Display level 1 for zero purchased ranks, up to level 10 for nine purchased ranks. Existing saves retain the purchased-rank representation.
- Nine incremental prices: 50, 75, 100, 125, 150, 200, 250, 325, 400 (1,675 total per stat).
- Spread the existing maximum bonuses across nine steps: +50% damage, +100% heat damage, -40% battery drain, -75% dash cooldown, +40 heat capacity. Level 1 is identity; level 10 never exceeds the previous maximum.
- Data-reset runs still clear purchased ranks, which now displays level 1. Ordinary runs retain purchased permanent upgrades.
- New Game, final death, and Give up forfeit the wallet. Menu/Continue and stage retry preserve the current run's checkpoint currency. Give up retains the existing tutorial/Continue behavior but zeros checkpoint currency so reconciliation cannot resurrect forfeited funds.
- New Game saves its wallet before replacing its checkpoint and rolls back the wallet if checkpoint commit fails. Give up keeps gameplay available until its saves succeed.

## Verification
- [x] Observe updated stat test fail for baseline/cap, purchases and effect tables; implement and pass all levels 1–10.
- [x] Observe currency test fail for New Game, final death and Give up; implement and pass, including revives and ordinary permanent stats.
- [x] Observe save-failure regressions fail; fix old Continue checkpoint preservation and gameplay availability on refused Give up.
- [x] Run all 19 regression scripts with isolated saves: zero failures. Inspect reward rows at Lv1/10, Lv5/10, and Lv10/10 with ten pips and correct prices/MAX. No runtime errors captured.

Independent read-only review verified the New Game and Give up failure-path corrections and found no remaining important defects.
