extends SceneTree

class RejectFirstActivationDirector extends EncounterDirector:
	var rejected := false

	func start_encounter(encounter: Resource, anchors: Array[Node3D], run_seed: int, difficulty: Dictionary, new_interval_ticks: int, new_active_cap: int) -> bool:
		if not rejected:
			rejected = true
			return false
		return super.start_encounter(encounter, anchors, run_seed, difficulty, new_interval_ticks, new_active_cap)

var failures: int = 0
var fixture: String
var catalog: ProgressionCatalog
var profiles := ProfileStore.new()
var checkpoints := RunCheckpointStore.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	fixture = OS.get_environment("TEMP").path_join("eol-first-encounter-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(fixture) != OK:
		quit(1)
		return
	profiles.path = fixture.path_join("profile.cfg")
	checkpoints.path = fixture.path_join("checkpoint.cfg")
	catalog = IntegrationContent.make_catalog()
	var legacy := RunProgressionState.begin_run(&"Normal", 41, catalog)
	var restored := RunProgressionState.from_checkpoint(legacy.to_checkpoint(), catalog)
	check(restored != null and restored.get("phase") == 0, "legacy run restores into arcade")
	check(profiles.load_profile(catalog).get("tutorial_completed") == false, "legacy profile defaults to ineligible")
	_check_legacy_checkpoint(legacy)
	for starter: StringName in [&"saber", &"mantis_blades"]:
		var method := Callable(RunProgressionState, "begin_run")
		if method.get_argument_count() < 5:
			check(false, "run factory accepts the starter and skip choice")
			break
		var run: RunProgressionState = method.call(&"Normal", 41, catalog, starter, false)
		check(run != null and run.acquired_melee_weapon_ids == [starter], "chosen starter owns one melee slot")
		if run == null:
			continue
		var stage := run.make_next_stage_context(catalog)
		check(stage.ascent_depth == 0 and stage.get("phase") == 1, "tutorial stage leaves arcade depth at zero")
		check(checkpoints.save_next_level(run, stage, PersistentProfile.new()) == OK, "tutorial checkpoint saves")
		var loaded := checkpoints.load_checkpoint(catalog)
		check(not loaded.is_empty() and loaded.run.get("starter_id") == starter, "tutorial checkpoint restores the starter")
		_check_second_weapon(starter)
	_check_completion_proof()
	_check_reset()
	await _check_bridge_flow()
	_cleanup()
	quit(failures)

func _check_legacy_checkpoint(run: RunProgressionState) -> void:
	run.ascent_depth = 4
	var context := run.make_next_stage_context(catalog)
	var expected := catalog.get_encounter(run.run_difficulty, context.band, context.ascent_depth, run.run_seed) as EncounterDefinition
	check(checkpoints.save_next_level(run, context, PersistentProfile.new()) == OK, "seeded a schema two checkpoint")
	var config := ConfigFile.new()
	config.load(checkpoints.path)
	config.erase_section_key("checkpoint", "target_manifest")
	var old_data: Dictionary = run.to_checkpoint()
	for key: String in ["phase", "starter_id", "tutorial_objectives"]:
		old_data.erase(key)
	config.set_value("checkpoint", "run", old_data)
	config.save(checkpoints.path)
	var loaded := checkpoints.load_checkpoint(catalog)
	check(not loaded.is_empty() and loaded.target_depth == 5 and loaded.run.phase == RunProgressionState.Phase.ARCADE, "Continue restores a checkpoint written before tutorial fields")
	if not loaded.is_empty():
		context.encounter = expected
		check(loaded.run.make_next_stage_context(catalog).manifest_rows() == context.manifest_rows(), "old checkpoint reconstructs the original roster")

func _check_completion_proof() -> void:
	var run := RunProgressionState.begin_run(&"Normal", 43, catalog, &"saber", false)
	run.phase = RunProgressionState.Phase.SECOND_WEAPON
	run.tutorial_objectives = RunProgressionState.TUTORIAL_MASK
	var profile := PersistentProfile.new()
	check(profiles.save_profile(profile) == OK and checkpoints.save_pending_second_weapon(run, profile) == OK, "T2 proof saves before the profile becomes eligible")
	var sidecar := profiles.path + ".tmp"
	DirAccess.make_dir_absolute(sidecar)
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store = profiles
	bridge.checkpoint_store = checkpoints
	check(not bridge.start_new_run(&"Normal", &"mantis_blades") and checkpoints.load_checkpoint(catalog).run.has_tutorial_proof(), "failed profile repair cannot overwrite the T2 proof")
	DirAccess.remove_absolute(sidecar)
	check(bridge.can_skip_tutorial(), "reconciliation repairs skip eligibility from saved T2 proof")
	bridge.free()

func _check_second_weapon(starter: StringName) -> void:
	var run := RunProgressionState.begin_run(&"Normal", 42, catalog, starter, true)
	var profile := PersistentProfile.new()
	profile.tutorial_completed = true
	var controller := RunController.new()
	controller.catalog = catalog
	controller.profile_store = profiles
	controller.checkpoint_store = checkpoints
	controller.service.configure(profile, run, catalog, profiles)
	controller.service.checkpoint_store = checkpoints
	if not controller.service.has_method("build_second_weapon_offer"):
		check(false, "pending second weapon can build a regular offer")
		controller.free()
		return
	var offer: Dictionary = controller.service.call("build_second_weapon_offer")
	var other: StringName = &"saber" if starter == &"mantis_blades" else &"mantis_blades"
	check(offer.get("required_count") == 1 and other in offer.get("weapons", []) and starter not in offer.get("weapons", []), "offer includes the unchosen starter")
	check(checkpoints.save_pending_second_weapon(run, profile) == OK, "pending offer is durable")
	var reopened := checkpoints.load_checkpoint(catalog)
	check(not reopened.is_empty() and reopened.run.phase == RunProgressionState.Phase.SECOND_WEAPON, "Continue reloads pending offer")
	var original_path := checkpoints.path
	checkpoints.path = fixture.path_join("missing").path_join("unwritable.cfg")
	check(not controller.service.select_reward_ids([other], offer) and run.acquired_melee_weapon_ids == [starter], "failed grant save keeps the offer and loadout")
	checkpoints.path = original_path
	check(controller.service.select_reward_ids([other], offer) and not controller.service.select_reward_ids([other], offer), "successful grant accepts exactly one selection")
	var committed := checkpoints.load_checkpoint(catalog)
	check(not committed.is_empty() and committed.run.acquired_melee_weapon_ids == [starter, other] and committed.target_depth == 1 and committed.run.restored_encounter != null, "committed arcade checkpoint restores both weapons and manifest")
	if not committed.is_empty():
		committed.run.ascent_depth = 2
		check(committed.run.get_weapon_draft_band(catalog) == &"", "depth two is an ordinary upgrade after the tutorial grant")
	controller.free()

func _check_reset() -> void:
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store = profiles
	bridge.checkpoint_store = checkpoints
	bridge.set_crowd_testing_enabled(true)
	if not bridge.has_method("give_up"):
		check(false, "crowd Give up has a reset entry")
		bridge.free()
		return
	var profile := PersistentProfile.new()
	profile.tutorial_completed = true
	check(profiles.save_profile(profile) == OK, "seeded isolated profile for crowd reset")
	var marker := checkpoints.path + ".reset_pending"
	check(DirAccess.make_dir_absolute(marker + ".tmp") == OK, "simulated a blocked reset marker")
	check(bridge.give_up() != OK and FileAccess.file_exists(profiles.path) and FileAccess.file_exists(checkpoints.path), "marker creation failure leaves both saves intact")
	DirAccess.remove_absolute(marker + ".tmp")
	var blocked_sidecar := profiles.path + ".tmp"
	check(DirAccess.make_dir_absolute(blocked_sidecar) == OK, "simulated a blocked profile sidecar")
	check(bridge.call("give_up") != OK and not bridge.continue_available(), "failed crowd cleanup keeps handoff blocked")
	bridge.free()
	DirAccess.remove_absolute(blocked_sidecar)
	bridge = RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store = profiles
	bridge.checkpoint_store = checkpoints
	check(bridge.prepare_menu() == OK and not bridge.continue_available() and not FileAccess.file_exists(profiles.path), "startup retries persisted reset with crowd mode off")
	bridge.free()

func _check_bridge_flow() -> void:
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store = profiles
	bridge.checkpoint_store = checkpoints
	root.add_child(bridge)
	bridge._seed = 41
	var expected_activation_failures: Array[String] = []
	bridge.transition_failed.connect(func(message: String) -> void:
		if message.begins_with("Unexpected encounter rejection after activation commit"):
			expected_activation_failures.append(message)
		else:
			check(false, message))
	if not bridge.start_new_run(&"Normal", &"saber"):
		check(false, "normal New Game bootstraps an isolated lesson: " + bridge.last_flow_error)
		bridge.queue_free()
		return
	check(not bridge.start_new_run(&"Normal", &"mantis_blades"), "double New Game preserves the first bootstrap")
	if not await _wait_for_level(bridge, RunProgressionState.Phase.TUTORIAL_1):
		bridge.queue_free()
		return
	var run := bridge.controller
	check(not bridge.can_skip_active_tutorial() and bridge.skip_tutorial() == ERR_UNAVAILABLE, "fresh tutorial rejects Skip")
	check(not run.player.combat_controller.tuning.battery_drain_enabled, "tutorial turns off passive drain in the active build")
	check(run.credit_tutorial_objective(-1, RunProgressionState.Objective.LIGHT) != OK, "stale attempt cannot persist credit")
	check(run.credit_tutorial_objective(run._tutorial_attempt_id, RunProgressionState.LESSON_1_MASK) != OK, "combined objective credit is refused")
	for objective: int in [RunProgressionState.Objective.LIGHT, RunProgressionState.Objective.HEAVY, RunProgressionState.Objective.DODGE]:
		check(run.credit_tutorial_objective(run._tutorial_attempt_id, objective) == OK, "lesson one credits a distinct objective")
	check(bridge.give_up() == OK and bridge.continue_available(), "ordinary Give up preserves the completed lesson checkpoint")
	await process_frame
	if not bridge.continue_run() or not await _wait_for_level(bridge, RunProgressionState.Phase.TUTORIAL_2):
		check(false, "Continue advances the complete lesson one mask")
		bridge.queue_free()
		return
	run = bridge.controller
	for objective: int in [RunProgressionState.Objective.EXECUTION, RunProgressionState.Objective.REVOLVER]:
		check(run.credit_tutorial_objective(run._tutorial_attempt_id, objective) == OK, "lesson two credits a distinct objective")
	if not await _wait_until(func() -> bool: return not bridge.controller.coordinator.current_offer.is_empty()):
		check(false, "completed lesson two reaches the second-weapon offer")
		bridge.queue_free()
		return
	check(profiles.load_profile(catalog).tutorial_completed, "lesson two writes skip eligibility")
	check(bridge.give_up() == OK and bridge.continue_available(), "ordinary Give up preserves the pending offer")
	await process_frame
	if not bridge.continue_run() or not await _wait_until(func() -> bool: return not bridge.controller.coordinator.current_offer.is_empty()):
		check(false, "Continue opens a pending second-weapon offer without a lesson")
		bridge.queue_free()
		return
	check(bridge.controller.select_reward([&"mantis_blades"]), "completion route accepts the unchosen starter")
	if not await _wait_for_level(bridge, RunProgressionState.Phase.ARCADE):
		bridge.queue_free()
		return
	check(bridge.controller.context.ascent_depth == 1 and bridge.controller.player.combat_controller.tuning.battery_drain_enabled, "arcade starts at depth one with passive drain restored")
	bridge.controller.player.combat_controller.battery.take_damage(10000.0)
	check(bridge.controller == null and not bridge.continue_available() and bridge.can_skip_tutorial(), "ordinary death invalidates Continue and preserves profile eligibility")
	await process_frame
	if not bridge.start_new_run(&"Normal", &"mantis_blades") or not await _wait_for_level(bridge, RunProgressionState.Phase.TUTORIAL_1):
		check(false, "eligible New Game starts lesson one")
		bridge.queue_free()
		return
	run = bridge.controller
	var lesson := run.arena
	check(run.credit_tutorial_objective(run._tutorial_attempt_id, RunProgressionState.Objective.LIGHT) == OK, "partial lesson credit saved")
	var blocked := checkpoints.path + ".tmp"
	check(DirAccess.make_dir_absolute(blocked) == OK and bridge.can_skip_active_tutorial(), "returning player can skip this lesson")
	check(bridge.skip_tutorial() != OK and run.arena == lesson and run.get_tutorial_objectives() == RunProgressionState.Objective.LIGHT and run.coordinator.current_offer.is_empty(), "failed Skip preserves the live lesson")
	DirAccess.remove_absolute(blocked)
	check(bridge.skip_tutorial() == OK and run.arena == null and bridge.skip_tutorial() == ERR_UNAVAILABLE, "Skip retires the lesson exactly once")
	var pending := checkpoints.load_checkpoint(catalog)
	check(pending.reward_pending and pending.run.tutorial_objectives == 0 and pending.run.phase == RunProgressionState.Phase.SECOND_WEAPON, "Skip saves a pending second weapon with a zero mask")
	check(bridge.controller.select_reward([&"saber"]), "skip route accepts the unchosen starter")
	run = bridge.controller
	var rejector := RejectFirstActivationDirector.new()
	rejector.catalog = run.director.catalog
	rejector.player_node = run.player
	run.director.queue_free()
	run.director = rejector
	run.add_child(rejector)
	rejector.stage_cleared.connect(run._on_stage_cleared)
	if not await _wait_until(func() -> bool: return not expected_activation_failures.is_empty()):
		check(false, "injected activation fails after saving arcade one")
		bridge.queue_free()
		return
	var saved := checkpoints.load_checkpoint(catalog)
	check(expected_activation_failures.size() == 1 and saved.target_depth == 1 and run.service.run.ascent_depth == 1, "injected failure leaves the committed arcade one checkpoint")
	var expected_rows: Array = saved.run.make_next_stage_context(catalog).manifest_rows()
	var previous_offer: Dictionary = run.coordinator.current_offer.duplicate(true)
	run.retry_stage_clear()
	if run.service.run.ascent_depth != 0:
		check(false, "retry reloads the committed arcade one pre-stage run")
		bridge.queue_free()
		return
	if not await _wait_for_level(bridge, RunProgressionState.Phase.ARCADE):
		bridge.queue_free()
		return
	check(run.context.ascent_depth == 1 and run.context.manifest_rows() == expected_rows, "retry activates arcade one with the exact saved manifest")
	check(run.service.run.acquired_melee_weapon_ids == [&"mantis_blades", &"saber"] and not run.service.select_reward_ids([&"saber"], previous_offer), "retry preserves both weapons and refuses a repeat grant")
	check(run.service.run.make_next_stage_context(catalog).ascent_depth == 2, "ordinary next-stage context still targets arcade two")
	check(rejector.force_clear(), "ordinary stage clear works after recovery")
	if not await _wait_until(func() -> bool: return not run.coordinator.current_offer.is_empty()):
		check(false, "ordinary stage clear presents its reward after recovery")
		bridge.queue_free()
		return
	var ordinary: Dictionary = run.coordinator.current_offer
	check(ordinary.get("depth") == 1 and not ordinary.get("milestone", true), "ordinary arcade one clear still offers an upgrade")
	var upgrade_ids: Array[StringName] = []
	for index in range(ordinary.required_count):
		upgrade_ids.append(ordinary.upgrades[index].upgrade_id)
	check(run.select_reward(upgrade_ids), "ordinary reward can be confirmed after recovery")
	check(await _wait_until(func() -> bool: return run.context != null and run.context.ascent_depth == 2), "ordinary upgrade advances to arcade two")
	bridge.set_crowd_testing_enabled(true)
	bridge.controller.player.combat_controller.battery.take_damage(10000.0)
	check(bridge.controller == null and not bridge.continue_available() and not FileAccess.file_exists(profiles.path), "crowd death clears progression and detaches gameplay")
	bridge.queue_free()
	await process_frame

func _wait_for_level(bridge: RunUiBridge, phase: RunProgressionState.Phase) -> bool:
	var reached := await _wait_until(func() -> bool: return bridge.controller != null and bridge.controller.context != null and bridge.controller.context.phase == phase)
	check(reached, "bridge starts phase %s" % RunProgressionState.Phase.keys()[phase])
	return reached

func _wait_until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			return false
		await process_frame
	return true

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
	else:
		print("PASS: ", description)

func _cleanup() -> void:
	var directory := DirAccess.open(fixture)
	if directory == null:
		return
	for file_name in directory.get_files():
		directory.remove(file_name)
	DirAccess.remove_absolute(fixture)
