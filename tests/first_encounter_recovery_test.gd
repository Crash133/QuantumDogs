extends SceneTree

class FailLessonTwoCheckpoint extends RunCheckpointStore:
	var failed := false

	func save_next_level(run: RunProgressionState, next: StageContext, profile: PersistentProfile) -> Error:
		if run.phase == RunProgressionState.Phase.TUTORIAL_2 and not failed:
			failed = true
			return ERR_CANT_CREATE
		return super.save_next_level(run, next, profile)

class FailFirstGeneration extends SlicedArenaGeneration:
	var submitted_at: int = -1

	func submit(payload: Dictionary, request_id: int, on_done: Callable) -> void:
		if submitted_at >= 0:
			super.submit(payload, request_id, on_done)
			return
		submitted_at = Engine.get_process_frames()
		await get_tree().process_frame
		var result := ArenaGenerationResult.new()
		result.error = "Injected lesson two generation failure"
		on_done.call(request_id, result)

var front: FrontEndController
var bridge: RunUiBridge
var failures := 0
var loading_at := -1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolated := OS.get_environment("EOL_TEST_ROOT").replace("\\", "/").simplify_path().to_lower()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path().to_lower()
	if not check(not isolated.is_empty() and actual.begins_with(isolated + "/"), "Godot user data is isolated for the two-tester run"):
		quit(1)
		return
	var settings := ConfigFile.new()
	settings.set_value("settings", "reduce_motion", true)
	settings.set_value("settings", "crowd_testing", true)
	check(settings.save("user://ui_settings.cfg") == OK, "crowd settings seeded in isolated user data")
	front = load("res://Scenes/UI/FrontEndRoot.tscn").instantiate() as FrontEndController
	bridge = front.get_node("RunUiBridge") as RunUiBridge
	var profile := PersistentProfile.new()
	profile.tutorial_completed = true
	check(bridge.profile_store.save_profile(profile) == OK, "isolated returning tester is eligible for Skip")
	root.add_child(front)
	bridge.tutorial_generation_started.connect(_on_lesson_generation_started)
	await _exercise_flow()
	front.queue_free()
	await process_frame
	quit(failures)

func _exercise_flow() -> void:
	_open_starter()
	front._on_starter_chosen(&"saber")
	if not check(front.current_screen == &"skip", "eligible tester reaches the Skip screen"):
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	front._input(escape)
	check(_starter_visible(), "Escape restores the starter cards after Skip")
	front._on_starter_chosen(&"saber")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	front._input(back)
	check(_starter_visible(), "controller Back restores the starter cards after Skip")
	front._on_starter_chosen(&"saber")
	front._on_choice_back()
	check(_starter_visible(), "onscreen Back restores the starter cards after Skip")
	front._on_starter_chosen(&"saber")
	front._on_skip_choice(false)
	if not check(await _wait_until(_combat_is_ready), "first tester starts the Saber tutorial"):
		return
	var run := bridge.controller
	var generation := FailFirstGeneration.new()
	generation.max_concurrent = run.generation.max_concurrent
	run.generation.queue_free()
	run.generation = generation
	run.add_child(generation)
	for objective: int in [RunProgressionState.Objective.LIGHT, RunProgressionState.Objective.HEAVY, RunProgressionState.Objective.DODGE]:
		check(run.credit_tutorial_objective(run._tutorial_attempt_id, objective) == OK, "lesson one credit saved before transition")
	if not check(await _wait_until(func() -> bool: return front.current_screen == &"pause"), "failed lesson two generation opens the retry panel"):
		return
	check(loading_at >= 0 and generation.submitted_at > loading_at, "loading overlay was shown before generation submitted on a later frame")
	check(run.arena == null and front._pause_retry.is_visible_in_tree(), "Retry stays visible without a playable arena")
	front.close_pause()
	check(front.current_screen == &"pause" and paused, "Resume cannot expose an absent lesson arena")
	front._pause_retry.pressed.emit()
	if not check(await _wait_until(_combat_is_ready), "Retry reaches lesson two"):
		return
	check(run.context.phase == RunProgressionState.Phase.TUTORIAL_2 and run.get_tutorial_objectives() == RunProgressionState.LESSON_1_MASK, "Retry preserves all lesson one objectives")
	await _check_fallen_replacement(run)
	front.open_pause()
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_K
	InputMap.action_erase_events(&"shoot")
	InputMap.action_add_event(&"shoot", rebound)
	front.close_pause()
	var presenter := front._combat_hud_presenter as CombatHudPresenter
	check(presenter._tutorial_label.text.contains("K  SHOOT REVOLVER"), "resuming with the same device refreshes the revolver binding to K")
	front.open_pause()
	front._give_up()
	await process_frame
	await process_frame
	check(not is_instance_valid(run) and presenter.run_controller == null, "Give up clears the HUD binding before the first controller is freed")
	check(front.current_screen == &"menu" and not bridge.continue_available() and not bridge.can_skip_tutorial(), "first crowd tester leaves no Continue or skip eligibility")
	_open_starter()
	front._on_starter_chosen(&"mantis_blades")
	if not check(await _wait_until(_combat_is_ready), "second tester starts the Mantis Blades tutorial on the same frontend"):
		return
	check(presenter.run_controller == bridge.controller and bridge.controller.service.run.starter_id == &"mantis_blades", "existing HUD binds to the second tester's live controller")
	check(bridge.controller.context.phase == RunProgressionState.Phase.TUTORIAL_1, "second tester starts at lesson one")
	await _check_checkpoint_retry(bridge.controller)
	front.open_pause()
	front._give_up()
	check(front.current_screen == &"menu" and front._options_controller.is_crowd_testing_enabled(), "second Give up returns to menu and retains crowd settings")

func _check_checkpoint_retry(run: RunController) -> void:
	var checkpoint := FailLessonTwoCheckpoint.new()
	checkpoint.path = run.checkpoint_store.path
	run.checkpoint_store = checkpoint
	for objective: int in [RunProgressionState.Objective.LIGHT, RunProgressionState.Objective.HEAVY, RunProgressionState.Objective.DODGE]:
		check(run.credit_tutorial_objective(run._tutorial_attempt_id, objective) == OK, "lesson one credit saved before checkpoint failure")
	if not check(await _wait_until(func() -> bool: return front.current_screen == &"pause"), "failed lesson two checkpoint opens Pause"):
		return
	var saved := checkpoint.load_checkpoint(run.catalog).get("run") as RunProgressionState
	check(checkpoint.failed and saved != null and saved.phase == RunProgressionState.Phase.TUTORIAL_1 and saved.tutorial_objectives == 7, "checkpoint failure retains all three saved lesson one credits")
	var resume := front._pause.find_child("ResumeButton", true, false) as Button
	check(resume != null and resume.disabled, "checkpoint failure disables Resume")
	front.close_pause()
	check(front.current_screen == &"pause" and paused, "checkpoint failure blocks closing Pause through Resume")
	if not check(front._pause_retry.is_visible_in_tree(), "checkpoint failure shows Retry"):
		return
	front._pause_retry.pressed.emit()
	if not check(await _wait_until(_combat_is_ready), "checkpoint Retry reaches combat"):
		return
	check(run.context.phase == RunProgressionState.Phase.TUTORIAL_2 and run.get_tutorial_objectives() == 7, "checkpoint Retry reaches lesson two with all three credits")

func _check_fallen_replacement(run: RunController) -> void:
	var attempt := run._tutorial_attempt as FirstEncounterAttempt
	if not check(await _wait_until(func() -> bool: return not attempt.active_targets().is_empty()), "lesson two spawns a tutorial target"):
		return
	var target := attempt.active_targets()[0]
	var target_role := target.definition.role
	var first_id := target.get_instance_id()
	var health := target.get_node("HealthComponent")
	health.reduce_health(health.get_health())
	if not check(await _wait_until(func() -> bool:
		var candidate := _replacement_for_role(attempt, target_role, first_id)
		return candidate != null and not run.director.active_enemies().has(candidate)
	), "premature defeat produces a replacement outside the director roster"):
		return
	var replacement := _replacement_for_role(attempt, target_role, first_id)
	var replacement_id := replacement.get_instance_id()
	replacement.global_position.y = run.arena.global_position.y - run.fall_depth - 1.0
	run._kill_fallen()
	check(not replacement.is_alive(), "fall sweep defeats the off-roster replacement")
	check(await _wait_until(func() -> bool:
		return _replacement_for_role(attempt, target_role, replacement_id) != null
	), "fallen replacement is renewed")

func _replacement_for_role(attempt: FirstEncounterAttempt, role: StringName, previous_id: int) -> Enemy:
	for enemy in attempt.active_targets():
		if enemy.definition.role == role and enemy.get_instance_id() != previous_id:
			return enemy
	return null

func _open_starter() -> void:
	front.show_screen(&"menu")
	front.show_screen(&"difficulty")
	front._choose_mode(&"Normal")

func _starter_visible() -> bool:
	return front.current_screen == &"starter" and front._choice_view._starter_panel.is_visible_in_tree()

func _combat_is_ready() -> bool:
	return front.current_screen == &"combat_hud" and is_instance_valid(bridge.controller) and is_instance_valid(bridge.controller.arena)

func _on_lesson_generation_started() -> void:
	if loading_at < 0 and front.current_screen == &"loading":
		loading_at = Engine.get_process_frames()

func _wait_until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 45000
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			return false
		await process_frame
	return true

func check(condition: bool, description: String) -> bool:
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		push_error(description)
	return condition
