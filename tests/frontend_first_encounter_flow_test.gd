extends SceneTree

class StubBridge:
	extends Node
	signal level_started(depth: int, context: StageContext)
	signal reward_offered(offer: Dictionary)
	signal transition_failed(error: String)
	signal run_ended(summary: Dictionary)
	signal level_transition_committed(result: Resource, context: StageContext)
	var skip_eligible := false
	var checkpoint_available := false
	var start_calls: Array[Dictionary] = []
	var give_up_result: Error = OK
	var leave_result: Error = OK
	var last_flow_error := "stub failure"
	var give_up_calls := 0
	var crowd_values: Array[bool] = []
	func continue_available() -> bool: return checkpoint_available
	func can_skip_tutorial() -> bool: return skip_eligible
	func prepare_run_resources() -> bool: return true
	func start_new_run(mode: StringName, starter_id: StringName = &"", skip_tutorial: bool = false) -> bool:
		start_calls.append({"mode": mode, "starter_id": starter_id, "skip_tutorial": skip_tutorial})
		level_started.emit(1, null)
		return true
	func continue_run() -> bool: return true
	func give_up() -> Error:
		give_up_calls += 1
		return give_up_result
	func leave_run() -> Error: return leave_result
	func set_crowd_testing_enabled(value: bool) -> void: crowd_values.append(value)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://Scenes/UI/FrontEndRoot.tscn") as PackedScene
	assert(packed != null)
	var app := packed.instantiate()
	var live_bridge := app.get_node("RunUiBridge")
	var temp_root := OS.get_environment("TEMP").path_join("eol_frontend_%s" % Time.get_ticks_usec())
	live_bridge.profile_store.path = temp_root + "_profile.cfg"
	live_bridge.checkpoint_store.path = temp_root + "_checkpoint.cfg"
	var options := app.get_node("OptionsController") as OptionsController
	options.store.path = temp_root + "_options.cfg"
	options.bindings_path = temp_root + "_bindings.cfg"
	root.add_child(app)
	await process_frame
	var controller := app as FrontEndController
	var bridge := StubBridge.new()
	controller.set_run_bridge(bridge)
	assert(bridge.crowd_values == [options.is_crowd_testing_enabled()])
	controller._on_options_changed(options.settings)
	assert(bridge.crowd_values.size() == 2 and bridge.crowd_values.back() == options.is_crowd_testing_enabled())
	bridge.checkpoint_available = true
	controller.current_screen = &"difficulty"
	controller._choose_mode(&"Normal")
	assert(controller.current_screen == &"overwrite")
	controller._confirm_new_game()
	assert(controller.current_screen == &"starter")
	controller._confirm_new_game()
	assert(controller.current_screen == &"starter")
	controller._on_choice_back()
	assert(controller.current_screen == &"overwrite")
	controller.go_back()
	assert(controller.current_screen == &"difficulty")
	controller._choose_mode(&"Normal")
	controller._confirm_new_game()
	bridge.skip_eligible = false
	controller._on_starter_chosen(&"saber")
	controller._on_starter_chosen(&"mantis_blades")
	await process_frame
	await process_frame
	assert(bridge.start_calls.size() == 1)
	assert(bridge.start_calls[0] == {"mode": &"Normal", "starter_id": &"saber", "skip_tutorial": false})

	bridge.checkpoint_available = false
	bridge.skip_eligible = true
	controller._return_to_menu()
	controller._new_game_button.pressed.emit()
	controller._choose_mode(&"Challenger")
	controller._on_starter_chosen(&"mantis_blades")
	assert(controller.current_screen == &"skip")
	controller._on_skip_choice(true)
	controller._on_skip_choice(false)
	await process_frame
	await process_frame
	assert(bridge.start_calls.size() == 2)
	assert(bridge.start_calls[1] == {"mode": &"Challenger", "starter_id": &"mantis_blades", "skip_tutorial": true})

	controller.current_screen = &"pause"
	paused = true
	bridge.give_up_result = ERR_BUSY
	controller._give_up()
	assert(controller._pause_status.visible)
	assert(controller._pause_retry.visible)
	bridge.give_up_result = OK
	controller._retry_pause_action()
	assert(bridge.give_up_calls == 2)
	assert(controller.current_screen == &"menu")

	controller._on_bridge_run_ended({"depth": 3, "style_points_earned": 0.0})
	assert(controller.current_screen == &"menu")
	assert(controller.current_screen != &"defeat")
	var give_up_button := app.find_child("GiveUpButton", true, false) as Button
	assert(give_up_button != null and give_up_button.text == "Give up")
	root.remove_child(app)
	app.free()
	app = null
	packed = null
	bridge = null
	controller = null
	live_bridge = null
	options = null
	await process_frame
	print("frontend_first_encounter_flow_test: PASS")
	quit(0)
