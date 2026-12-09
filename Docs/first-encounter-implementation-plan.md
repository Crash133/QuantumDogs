# End Of Life — first encounter and crowd-test implementation plan

Baseline: dev merge 6f9d7f9. Deliver one task at a time in the order below. Give the executor one task, its prerequisites and its acceptance cases. Capture the failing case before editing. Report changed files, checks run, and observed results before handing off. Visual checks require gameplay. A successful headless launch alone cannot verify them.

## 1. Establish the run and loadout contracts

- Trace New Game from Scripts/UI/front_end_controller.gd through Scripts/Integration/run_controller.gd (start_new_run, _start_first_level, select_reward). Trace the weapon draft from Scripts/Progression/stage_reward_coordinator.gd into progression_service.gd and run_progression_state.gd. Record the actual catalog IDs for Saber and Mantis Blades before wiring any buttons.
- Add a starter choice after difficulty selection. Carry that ID into run construction and equip it before control is enabled. Reuse the loading screen already on dev. Test both choices and rapid double confirmation.
- Track tutorial phase separately from arcade depth. Fresh players follow starter → tutorial 1 → tutorial 2 → second weapon → arcade 1. Returning players who previously completed tutorial 2 can choose Skip after choosing a starter. Skip routes to the same second-weapon choice. Preserve ordinary arcade Continue for pre-tutorial checkpoints.
- Save phase, starter and completed objectives with the checkpoint. On resume, recreate outstanding opportunities. Persist skip eligibility on tutorial completion. Keep that flag when saving ordinary profile updates. Use missing-field defaults for existing saves.
- Verify after restart at each boundary, including immediately before and after accepting the second weapon. Repeated transition callbacks must grant each reward and start each level once.

## 2. Teach light, heavy and dodge

- Implement a tutorial-only objective tracker owned by the active run. Use three independent completion flags so either melee action can happen first. Listen to confirmed gameplay outcomes in Scripts/Combat/combat_events.gd. Inspect hit_data.gd and the hit producer to classify actual player light/heavy hits. A button press, companion hit, or whiff cannot satisfy either objective.
- For dodge, count dash_used only during the designated enemy attack's telegraph window. Open and close that window from the attack lifecycle in Scripts/Enemies/enemy_role_controller.gd. Close on cancellation, death and despawn. Show the dodge prompt before the window opens and repeat the attack until credited.
- Use Scripts/UI/combat_hud_presenter.gd and the existing prompt glyph pipeline to show the remaining action and correct device binding. Keep one repeatable target opportunity while any flag is pending. Suppress ordinary stage-clear rewards and exits during the lessons. A defeated target must be replaceable even when the encounter director has already reported zero alive.
- Verify independently with both starters: whiffs, repeated light hits, dodge outside the window, early target death, switching input devices, and all three successes. Only the complete set unlocks tutorial 2. Disconnect listeners on disposal.

## 3. Teach revolver and execution

- Require one confirmed revolver hit and one successful execution, in either order. Inspect the revolver_fired emitter for miss semantics. Credit a verified target hit and use executed for the finisher. Filter both to the current tutorial encounter. Display Q and E through the existing binding system.
- Provide a ranged target, renewable ammunition after misses, and a reachable execution-eligible target. Use the normal execution_driver.gd eligibility and interaction path. Recreate an opportunity if eligibility expires or the target dies early. Bound replacement spawning to one pending replacement per missing opportunity. Keep recovery independent of player damage and combo sequence.
- Verify misses until ammunition runs out, premature kills, execution before shooting, double event delivery and death during replacement. The player must be able to complete every surviving attempt. On death use the normal main-menu route.

## 4. Grant the second weapon and enter arcade

- Reuse the regular weapon offer UI, eligibility filters and equip path. Require exactly one selection from eligible remaining weapons. Exclude only owned or otherwise ineligible weapons under the normal rules. Confirm that the unchosen starter is eligible and that the revolver lesson does not consume a melee slot.
- Route Skip and tutorial completion through the same grant. Update regular draft scheduling to recognize the two weapons already owned. Preserve later non-weapon upgrades. Read tests/reward_selection_test.gd before changing draft behavior.
- Verify both starters via both routes. Try a duplicate selection, reopen a saved pending offer, and confirm twice. Check both weapons can be equipped in arcade level 1 and the next regular reward follows the intended progression.

## 5. Introduce elites in arcade

- Locate where the encounter manifest chooses enemy IDs upstream of encounter_director.gd:start_encounter. Apply the chance once per eligible ordinary spawn at manifest construction using the seeded run RNG. Respect encounter caps and existing special encounters. Exclude tutorial targets and their replacements.
- Proposed tuning: 3% at arcade depth 1, plus one percentage point per cleared arcade level, capped at 20% from depth 18. Keep the curve configurable. A zero-elite first room is valid.
- Verify tutorial chance zero, depths 1/2/17/18/50 at 3/4/19/20/20%, same seed yields same manifest, and resumed encounters retain their manifest. Verify an eligible elite can actually spawn using a known seed.

## 6. Isolate crowd testers and implement Give up

- Add Crowd testing to Scripts/UI/options_controller.gd and options_store.gd. Enable it for the event setup and verify the setting in the actual event build, including on a machine with existing settings.
- Add Give up to the pause menu alongside existing actions. Both death and Give up return to the main menu. Crowd testing off: keep existing death behavior and preserve the checkpoint on Give up. Crowd testing on: clear the run checkpoint, profile progress including tutorial eligibility, pending rewards, in-memory player state and any recoverable temporary/backup player saves. Inspect run_checkpoint_store.gd and profile_store.gd for exact owned paths. Preserve options and input settings.
- Stop gameplay, cancel pending generation/reward callbacks and suppress late saves before clearing. Make the reset safe if death and Give up arrive together. If a deletion fails, show a retry and withhold Continue or a fresh-tester handoff until cleanup succeeds.
- In an isolated test profile, exercise death and Give up with the toggle both on and off. Restart the process after each. In crowd mode verify no Continue, starter choice available, tutorial required, original settings retained. Repeat during an active encounter and with a previously completed tutorial profile.

## Release check for tomorrow

Use Godot 4.7.2 at C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe. Use the repository's Godot scene tools for scene edits. Follow the standalone SceneTree test convention under tests/. Run the relevant regression scripts with the executable followed by --headless --path . --script res://tests/<script>.gd and inspect errors as well as exit codes.

On the event build, have a fresh tester choose a starter, finish both lessons, choose a second weapon and reach arcade level 1 without facilitator input. Watch for misunderstood prompts and lost targets. Test death with one starter and Give up with the other, then hand the same machine to a new tester. Verify loading renders on the actual machine and prompts remain readable during enemy wind-ups. Record the last objective and available targets on any stall.
