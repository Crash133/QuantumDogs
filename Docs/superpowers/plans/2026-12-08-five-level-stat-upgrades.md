# Five-level stat upgrades

User requested five levels for every purchasable stat, zero levels after data-reset runs (including crowd testing), and prices scaled to actual currency earnings. Continue in the existing checkout, as requested earlier.

## Design decisions
- All five stats have levels 0–5; purchases cost 50, 100, 175, 275, then 400 Style Points (1,000 total per stat).
- Preserve existing maximum effects and spread them across five steps: damage +10% per level (50% maximum), heat damage +20% per level (100% maximum), battery drain -8% per level (40% maximum), dash cooldown -15% per level (75% maximum), heat capacity +8 per level (+40 maximum).
- Current early-level rosters contain 50–80 enemies, commons have 80 HP and drones 56 HP. At current ordinary damage values, approximately 190–608 landed hits clear those rosters before executions and other damage. One base Style Point per landed hit, rank multipliers, and player choices make this a starting balance rather than a guaranteed payout.
- Full profile resets already remove stored stat levels. Preserve ordinary profile persistence and Continue/retry behavior; add regression checks for crowd Give up, death, and interrupted-reset recovery.
- Keep all cost and effect values resource-authored. The reward UI already derives its pips and level cap from catalog data.

## Implementation
- [x] Add failing regression for five levels, purchase cap/charges, all effect levels compiling, save/reload, and stat levels returning to zero on crowd reset.
- [x] Extend temporary_catalog.tres caps/cost arrays and placeholder_build_policy.tres level tables. Preserve existing maximum effects.
- [x] Verify crowd Give up, death and interrupted-reset recovery with maxed stats; existing reset behavior passes. Ordinary persistence is preserved.
- [x] Run all 18 regression scripts with isolated user data: zero failures. Inspect the reward UI showing five pips, 0/5, 2/5 and 5/5, correct prices and MAX. No runtime errors captured.

Independent read-only review found no important defects or remaining hard-coded two-level caps. Prices remain starting playtest balance, with existing maximum bonuses unchanged.
