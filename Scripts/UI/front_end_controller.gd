class_name FrontEndController
extends Node

signal request_new_game(mode: StringName)
signal request_continue
signal resume_requested
signal quit_to_menu_requested
signal quit_game_requested

var current_screen: StringName = &""
var _screen_nodes: Dictionary = {}
var _history: Array[Dictionary] = []
var _ui_root: Control
var _animation_player: AnimationPlayer
var _prompt: Control
var _menu: Control
var _pause: Control
var _combat_hud: Control
var _continue_button: Button
var _new_game_button: Button
var _continue_reason: Label
var _retry_button: Button
var _pause_status: Label
var _pause_retry: Button
var _pause_skip: Button
var _pause_retry_action: Callable = Callable()
var _last_requested_action: StringName = &""
var _run_bridge: Node
var _options_controller: Node
var _device_tracker: DeviceTracker
var _combat_hud_presenter: Node
var _selected_mode: StringName = &"Normal"
var quit_application: Callable = Callable()
var _pause_opening := false
var _reduce_motion := false
var _loading_from_reward := false
var _tutorial_loading := false
var _choice_view: FirstEncounterChoiceView
var _selected_starter_id: StringName = &""
var _submission_locked := false
var _submission_token := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_root = get_node_or_null("TitleGarage/UIMain/UI") as Control
	if _ui_root == null:
		push_error("FrontEndRoot is missing TitleGarage/UIMain/UI")
		return
	_animation_player = _ui_root.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_prompt = _ui_root.get_node_or_null("PressAnyButton") as Control
	_menu = _ui_root.get_node_or_null("Menu") as Control
	_pause = _ui_root.get_node_or_null("PauseMenu") as Control
	_combat_hud = _ui_root.get_node_or_null("CombatUI") as Control
	if _prompt == null or _menu == null:
		push_error("Title prototype must contain PressAnyButton and Menu screens")
		return
	_screen_nodes = {
		&"prompt": _prompt,
		&"menu": _menu,
		&"pause": _pause,
		&"combat_hud": _combat_hud,
	}
	_screen_nodes[&"options"] = _ui_root.get_node("OptionsPanel") as Control
	_screen_nodes[&"reward"] = _ui_root.get_node("RewardScreen") as Control
	_screen_nodes[&"difficulty"] = _ui_root.get_node("NewGamePanel") as Control
	_screen_nodes[&"overwrite"] = _ui_root.get_node("ConfirmPanel") as Control
	_screen_nodes[&"defeat"] = _ui_root.get_node("DefeatSummary") as Control
	_choice_view = FirstEncounterChoiceView.new()
	_choice_view.name = "FirstEncounterChoiceView"
	_ui_root.add_child(_choice_view)
	_screen_nodes[&"starter"] = _choice_view
	_choice_view.starter_chosen.connect(_on_starter_chosen)
	_choice_view.back_requested.connect(_on_choice_back)
	var loading_layer := CanvasLayer.new()
	loading_layer.layer = 100
	add_child(loading_layer)
	var loading := preload("res://Scripts/UI/arena_loading_screen.gd").new()
	loading.hide()
	loading_layer.add_child(loading)
	_screen_nodes[&"loading"] = loading
	(_screen_nodes[&"reward"] as RewardScreen).waiting_for_arena.connect(_on_reward_waiting)
	_build_main_menu_actions()
	_wire_flow_screens()
	_wire_pause_actions()
	_set_default_quit()
	_device_tracker = $DeviceTracker
	_device_tracker.gamepad_disconnected.connect(_on_gamepad_disconnected)
	_options_controller = $OptionsController
	_options_controller.attach_panel(_screen_nodes[&"options"], _device_tracker)
	_reduce_motion = bool(_options_controller.settings.get("reduce_motion", false))
	_options_controller.settings_changed.connect(_on_options_changed)
	_combat_hud_presenter = $CombatHudPresenter
	_combat_hud_presenter.reduce_motion = _reduce_motion
	if _combat_hud != null:
		_combat_hud_presenter.attach_hud(_combat_hud)
	set_run_bridge($RunUiBridge)
	_set_screen(&"prompt")
	if not _reduce_motion and _animation_player != null and _animation_player.has_animation(&"PressIntro"):
		_animation_player.play(&"PressIntro")

func show_screen(screen: StringName, return_focus: Control = null) -> void:
	if not _screen_nodes.has(screen): return
	if current_screen != &"":
		var focus := return_focus
		if focus == null:
			focus = get_viewport().gui_get_focus_owner()
		_history.append({"screen": current_screen, "focus": focus})
	_set_screen(screen, return_focus)

func go_back() -> void:
	if _history.is_empty(): return
	var previous: Dictionary = _history.pop_back()
	var focus := previous.get("focus") as Control
	_set_screen(StringName(previous.get("screen", &"menu")), focus)

func open_pause() -> void:
	if _pause_opening or _pause == null: return
	_pause_opening = true
	get_tree().paused = true
	if _pause != null: _pause.process_mode = Node.PROCESS_MODE_ALWAYS
	show_screen(&"pause")
	_pause_opening = false

func close_pause() -> void:
	if current_screen != &"pause" or _tutorial_loading or _has_no_active_run(): return
	if _pause_retry_action == _skip_active_tutorial:
		_clear_pause_error()
	get_tree().paused = false
	resume_requested.emit()
	go_back()

func _input(event: InputEvent) -> void:
	if current_screen == &"loading":
		get_viewport().set_input_as_handled()
		return
	if current_screen == &"prompt" and _is_entry_press(event):
		get_viewport().set_input_as_handled()
		_open_menu_from_prompt()
		return
	if _is_echo(event): return
	var pause_pressed := InputMap.has_action(&"pause") and event.is_action_pressed(&"pause")
	var cancel_pressed := _is_cancel_press(event)
	if pause_pressed:
		get_viewport().set_input_as_handled()
		if current_screen == &"combat_hud":
			open_pause()
		elif current_screen == &"pause":
			close_pause()
		elif current_screen == &"reward":
			open_pause()
		elif current_screen == &"options" and _options_controller != null and _options_controller.handle_cancel_input():
			pass
		elif current_screen == &"defeat":
			_return_to_menu()
		elif current_screen in [&"difficulty", &"overwrite", &"starter", &"options"]:
			go_back()
		return
	if not cancel_pressed: return
	get_viewport().set_input_as_handled()
	if current_screen == &"combat_hud":
		open_pause()
	elif current_screen == &"pause":
		close_pause()
	elif current_screen == &"reward":
		open_pause()
	elif current_screen == &"options" and _options_controller != null and _options_controller.handle_cancel_input():
		return
	elif current_screen == &"defeat":
		_return_to_menu()
	else:
		go_back()
		return
	if current_screen in [&"menu", &"difficulty", &"overwrite", &"starter", &"options", &"pause", &"reward", &"defeat"] and event.is_action_pressed(&"ui_cancel") and not _is_echo(event):
		get_viewport().set_input_as_handled()
		if current_screen == &"pause":
			close_pause()
		elif current_screen == &"reward":
			open_pause()
		else:
			go_back()

func _is_entry_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventMouseButton:
		return event.pressed
	if event is InputEventJoypadButton:
		return event.pressed
	return false

func _is_cancel_press(event: InputEvent) -> bool:
	if InputMap.has_action(&"ui_cancel") and event.is_action_pressed(&"ui_cancel"): return true
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE: return true
	return event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B

func _is_echo(event: InputEvent) -> bool:
	return event is InputEventKey and event.echo

func _open_menu_from_prompt() -> void:
	current_screen = &"menu"
	_history.clear()
	if not _reduce_motion and _animation_player != null and _animation_player.has_animation(&"PressOut"):
		_animation_player.play(&"PressOut")
		await _animation_player.animation_finished
	_set_screen(&"menu")
	if not _reduce_motion and _animation_player != null and _animation_player.has_animation(&"MenuIntro"):
		_animation_player.play(&"MenuIntro")
	_set_default_focus(_menu)

func _set_screen(screen: StringName, focus: Control = null) -> void:
	if current_screen == &"loading" and screen != &"loading":
		if screen != &"combat_hud" and _submission_locked:
			_submission_token += 1
			_submission_locked = false
		(_screen_nodes[&"loading"] as ColorRect).dismiss(_reduce_motion)
	for node in _screen_nodes.values():
		if node == _screen_nodes.get(&"loading"): continue # dismiss() hides it after the fade.
		if node is CanvasItem and is_instance_valid(node): node.hide()
	var target: Control = _screen_nodes.get(screen) as Control
	if target == null:
		current_screen = screen
		return
	if screen == &"starter":
		_choice_view.show_starter()
	elif screen == &"pause":
		_update_pause_resume()
		if _pause_skip != null:
			_pause_skip.visible = not _tutorial_loading and _run_bridge != null and _run_bridge.has_method("can_skip_active_tutorial") and _run_bridge.can_skip_active_tutorial()
	target.show()
	current_screen = screen
	if screen == &"combat_hud" and is_instance_valid(_combat_hud_presenter):
		_combat_hud_presenter.refresh_binding_prompts()
	# In combat the mouse is captured so moving it orbits the camera; every menu frees it.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if screen == &"combat_hud" else Input.MOUSE_MODE_VISIBLE
	_configure_focus_order(target)
	if focus != null and is_instance_valid(focus) and focus.is_visible_in_tree() and (not focus is BaseButton or not (focus as BaseButton).disabled):
		focus.grab_focus()
	else:
		_set_default_focus(target)

func _set_default_focus(screen: Control) -> void:
	if screen == null: return
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control != null and control.focus_mode != Control.FOCUS_NONE and control.is_visible_in_tree() and (not control is BaseButton or not (control as BaseButton).disabled):
			control.grab_focus()
			return

func _configure_focus_order(screen: Control) -> void:
	if screen == null: return
	var focusable: Array[Control] = []
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree(): continue
		if control is BaseButton and (control as BaseButton).disabled: continue
		focusable.append(control)
	for index in range(focusable.size()):
		var control := focusable[index]
		var previous := focusable[(index - 1 + focusable.size()) % focusable.size()]
		var next := focusable[(index + 1) % focusable.size()]
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)

func set_run_bridge(bridge: Node) -> void:
	if is_instance_valid(_run_bridge):
		for signal_name in [&"level_started", &"reward_offered", &"transition_failed", &"run_ended", &"level_transition_committed", &"tutorial_generation_started"]:
			var callback := Callable(self, "_on_bridge_" + String(signal_name))
			if _run_bridge.has_signal(signal_name) and _run_bridge.is_connected(signal_name, callback):
				_run_bridge.disconnect(signal_name, callback)
			if _run_bridge.get_parent() == self: _run_bridge.queue_free()
	_run_bridge = bridge
	if _run_bridge == null: return
	if _run_bridge.get_parent() == null: add_child(_run_bridge)
	for signal_name in [&"level_started", &"reward_offered", &"transition_failed", &"run_ended", &"level_transition_committed", &"tutorial_generation_started"]:
		var callback := Callable(self, "_on_bridge_" + String(signal_name))
		if _run_bridge.has_signal(signal_name) and not _run_bridge.is_connected(signal_name, callback):
			_run_bridge.connect(signal_name, callback)
	_sync_crowd_testing_option()
	_refresh_continue()

func _sync_crowd_testing_option() -> void:
	if _run_bridge == null or _options_controller == null: return
	if _run_bridge.has_method("set_crowd_testing_enabled"):
		_run_bridge.call("set_crowd_testing_enabled", _options_controller.is_crowd_testing_enabled())

func _set_default_quit() -> void:
	quit_application = func() -> void: get_tree().quit()

func _wire_flow_screens() -> void:
	var normal := find_child("NormalButton", true, false) as Button
	var challenger := find_child("ChallengerButton", true, false) as Button
	var chaos := find_child("ChaosButton", true, false) as Button
	var back := find_child("BackButton", true, false) as Button
	var confirm := find_child("ConfirmButton", true, false) as Button
	var cancel := find_child("CancelButton", true, false) as Button
	var return_menu := find_child("ReturnToMenuButton", true, false) as Button
	if normal != null: normal.pressed.connect(func(): _choose_mode(&"Normal"))
	if challenger != null: challenger.pressed.connect(func(): _choose_mode(&"Challenger"))
	if chaos != null: chaos.pressed.connect(func(): _choose_mode(&"Chaos"))
	if back != null: back.pressed.connect(go_back)
	if confirm != null: confirm.pressed.connect(_confirm_new_game)
	if cancel != null: cancel.pressed.connect(go_back)
	if return_menu != null: return_menu.pressed.connect(_return_to_menu)

func _choose_mode(mode: StringName) -> void:
	if current_screen != &"difficulty" or _submission_locked: return
	_selected_mode = mode
	if _run_bridge != null and _run_bridge.has_method("continue_available") and _run_bridge.continue_available():
		show_screen(&"overwrite")
	else:
		_show_starter_choice()

func _confirm_new_game() -> void:
	if current_screen != &"overwrite" or _submission_locked: return
	_show_starter_choice()

func _show_starter_choice() -> void:
	_selected_starter_id = &""
	show_screen(&"starter")

func _on_starter_chosen(starter_id: StringName) -> void:
	if current_screen != &"starter" or _submission_locked: return
	if starter_id not in [&"saber", &"mantis_blades"]: return
	_selected_starter_id = starter_id
	_begin_run(&"new_game")

func _on_choice_back() -> void:
	if _submission_locked or current_screen != &"starter": return
	go_back()

func _start_selected_run() -> void:
	_begin_run(&"new_game")

func _request_continue() -> void:
	_selected_starter_id = &""
	_begin_run(&"continue")

func _show_loading(from_reward: bool) -> void:
	_loading_from_reward = from_reward
	(_screen_nodes[&"loading"] as ColorRect).reveal(_reduce_motion)
	_set_screen(&"loading")

func _on_reward_waiting() -> void:
	if current_screen == &"reward":
		_show_loading(true)

func _begin_run(action: StringName) -> void:
	if _submission_locked or current_screen == &"loading": return
	_submission_locked = true
	_submission_token += 1
	var token := _submission_token
	_last_requested_action = action
	if _run_bridge == null:
		_submission_locked = false
		_set_status("Run services are unavailable.")
		return
	_history.clear()
	_show_loading(false)
	# Let the viewport present the overlay before synchronous bootstrap work.
	await get_tree().process_frame
	if token != _submission_token or current_screen != &"loading": return
	await get_tree().process_frame
	if token != _submission_token or current_screen != &"loading": return
	if _run_bridge.has_method("prepare_run_resources"):
		if not await _run_bridge.prepare_run_resources():
			if token != _submission_token or current_screen != &"loading": return
			_submission_locked = false
			_on_bridge_transition_failed(_bridge_error("Could not load the arena."))
			return
	if token != _submission_token or current_screen != &"loading": return
	var started: bool
	if action == &"new_game":
		started = bool(_run_bridge.call("start_new_run", _selected_mode, _selected_starter_id))
	else:
		started = _run_bridge.continue_run()
	if token != _submission_token: return
	if not started and current_screen == &"loading":
		_submission_locked = false
		_on_bridge_transition_failed(_bridge_error("Could not load the arena."))

func handle_run_ended(summary: Dictionary) -> void:
	_unbind_run_hud()
	_set_tutorial_loading(false)
	var depth := find_child("DepthLabel", true, false) as Label
	var points := find_child("StylePointsLabel", true, false) as Label
	if depth != null: depth.text = "DEPTH REACHED: %s" % str(summary.get("depth", 0))
	if points != null: points.text = "STYLE POINTS EARNED: %s" % str(summary.get("style_points_earned", 0.0))
	_clear_pause_error()
	get_tree().paused = false
	_set_title_visible(true)
	_history.clear()
	_last_requested_action = &""
	_refresh_continue()
	show_screen(&"menu")
	var reset_error := String(summary.get("checkpoint_error", ""))
	_set_status(reset_error if not reset_error.is_empty() else "RUN ENDED · DEPTH %s" % str(summary.get("depth", 0)))

func _return_to_menu() -> void:
	if _run_bridge != null and _run_bridge.has_method("leave_run"):
		var error: Error = _run_bridge.leave_run()
		if error != OK:
			_unbind_discarded_run_hud()
			_set_pause_error(_bridge_error("Could not leave the run."), _return_to_menu)
			return
	_unbind_run_hud()
	_clear_pause_error()
	_set_tutorial_loading(false)
	_submission_token += 1
	_submission_locked = false
	get_tree().paused = false
	_set_title_visible(true)
	_history.clear()
	_refresh_continue()
	show_screen(&"menu")

func _quit_game() -> void:
	if _run_bridge != null and _run_bridge.has_method("leave_run"):
		var error: Error = _run_bridge.leave_run()
		if error != OK:
			_unbind_discarded_run_hud()
			if current_screen == &"pause": _set_pause_error(_bridge_error("Could not save the current run state."), _quit_game)
			else: _set_status(_bridge_error("Could not save the current run state."))
			return
	_unbind_run_hud()
	_clear_pause_error()
	get_tree().paused = false
	quit_game_requested.emit()
	if quit_application.is_valid(): quit_application.call()

func _bridge_error(fallback: String) -> String:
	if _run_bridge != null and "last_flow_error" in _run_bridge and not String(_run_bridge.last_flow_error).is_empty():
		return String(_run_bridge.last_flow_error)
	return fallback

func _set_status(message: String) -> void:
	if _continue_reason != null:
		_continue_reason.text = message
		_continue_reason.visible = not message.is_empty()
	if _retry_button != null: _retry_button.visible = not message.is_empty()

func _retry_menu_action() -> void:
	if _run_bridge == null: return
	if _run_bridge.has_method("prepare_menu") and _run_bridge.prepare_menu() != OK:
		_set_status(_bridge_error("Could not reconcile the active run."))
		return
	_set_status("")
	_refresh_continue()
	if _last_requested_action == &"continue": _request_continue()
	elif _last_requested_action == &"new_game": _start_selected_run()

func _refresh_continue() -> void:
	if _continue_button == null: return
	var available: bool = _run_bridge != null and _run_bridge.has_method("continue_available") and bool(_run_bridge.continue_available())
	_continue_button.visible = available
	_continue_button.disabled = false

func _set_title_visible(is_visible: bool) -> void:
	var garage := get_node_or_null("TitleGarage") as Node3D
	if garage != null: garage.visible = is_visible

func _on_bridge_level_started(_depth: int, _context: StageContext) -> void:
	_set_tutorial_loading(false)
	_submission_token += 1
	_submission_locked = false
	_set_title_visible(false)
	if _combat_hud_presenter != null and _run_bridge != null:
		for property in _run_bridge.get_property_list():
			if property.name == "controller":
				var run: RunController = _run_bridge.get("controller")
				if run != null: _combat_hud_presenter.bind(run.player, run.style_system, run, _device_tracker)
				break
	if current_screen in [&"menu", &"difficulty", &"overwrite", &"loading"]: _set_screen(&"combat_hud")

func _on_bridge_reward_offered(_offer: Dictionary) -> void:
	if _run_bridge != null:
		var run: RunController
		for property in _run_bridge.get_property_list():
			if property.name == "controller":
				run = _run_bridge.get("controller")
				break
		if run != null:
			var reward_screen: Control = _screen_nodes[&"reward"] as Control
			reward_screen.call("bind", run.service, run.coordinator, run)
			reward_screen.call("present", _offer, run.service.profile_snapshot())
			if not reward_screen.is_connected("pause_requested", open_pause): reward_screen.connect("pause_requested", open_pause)
			if not reward_screen.is_connected("closed", _on_reward_closed): reward_screen.connect("closed", _on_reward_closed)
	show_screen(&"reward")
	if _offer.get("selection_complete", false): _on_reward_waiting()

func _on_bridge_transition_failed(error: String) -> void:
	if _tutorial_loading:
		get_tree().paused = true
		_set_pause_error(error, _retry_tutorial_generation)
		if is_instance_valid(_pause_retry):
			_pause_retry.grab_focus()
		return
	if current_screen == &"loading":
		if _loading_from_reward:
			_set_screen(&"reward")
		else:
			_set_title_visible(true)
			_set_screen(&"menu")
			_refresh_continue()
	_set_status(error)
	if current_screen == &"reward":
		var reward_screen: Control = _screen_nodes[&"reward"] as Control
		reward_screen.call("set_transition_error", error)
	if current_screen == &"combat_hud": open_pause()

func _on_bridge_tutorial_generation_started() -> void:
	_set_tutorial_loading(true)
	if current_screen != &"loading":
		_show_loading(false)

func _set_tutorial_loading(active: bool) -> void:
	_tutorial_loading = active
	_update_pause_resume()

func _update_pause_resume() -> void:
	if is_instance_valid(_pause):
		var resume := _pause.find_child("ResumeButton", true, false) as Button
		if resume != null:
			resume.disabled = _tutorial_loading or _has_no_active_run()

func _retry_tutorial_generation() -> void:
	_clear_pause_error()
	get_tree().paused = false
	_run_bridge.retry_stage_clear()

func _on_bridge_run_ended(summary: Dictionary) -> void:
	_submission_token += 1
	_submission_locked = false
	handle_run_ended(summary)

func _on_bridge_level_transition_committed(_result: Resource, _context: StageContext) -> void:
	_on_reward_closed()

func _on_reward_closed() -> void:
	get_tree().paused = false
	_set_screen(&"combat_hud")

func _on_gamepad_disconnected(_device_id: int) -> void:
	if current_screen == &"loading": return
	get_tree().paused = true
	if current_screen != &"pause": open_pause()
	_set_default_focus(_pause)

func _on_options_changed(settings: Dictionary) -> void:
	_reduce_motion = bool(settings.get("reduce_motion", false))
	if _combat_hud_presenter != null: _combat_hud_presenter.reduce_motion = _reduce_motion
	_sync_crowd_testing_option()

func _build_main_menu_actions() -> void:
	var column := _menu.get_node_or_null("PanelContainer/MarginContainer/VBoxContainer") as VBoxContainer
	if column == null: return
	_continue_button = column.get_node_or_null("ContinueButton") as Button
	_new_game_button = column.get_node_or_null("NewGameButton") as Button
	var options_button := column.get_node_or_null("OptionsButton") as Button
	var quit_button := column.get_node_or_null("QuitButton") as Button
	if _continue_button != null:
		_continue_button.focus_mode = Control.FOCUS_ALL
		_continue_button.hide()
		var continue_label := _continue_button.get_node_or_null("Label") as Label
		if continue_label != null: continue_label.text = "CONTINUE"
		_continue_button.pressed.connect(func(): request_continue.emit(); _request_continue())
		_continue_reason = column.get_node("ContinueReason") as Label
		_retry_button = column.get_node("RetryButton") as Button
		_retry_button.pressed.connect(_retry_menu_action)
	if _new_game_button != null:
		_new_game_button.focus_mode = Control.FOCUS_ALL
		var label := _new_game_button.get_node_or_null("Label") as Label
		if label != null: label.text = "NEW GAME"
		_new_game_button.pressed.connect(func(): show_screen(&"difficulty", _new_game_button))
	if options_button != null:
		options_button.focus_mode = Control.FOCUS_ALL
		options_button.pressed.connect(_open_options.bind(options_button))
	if quit_button != null:
		quit_button.focus_mode = Control.FOCUS_ALL
		quit_button.pressed.connect(_quit_game)
	_configure_focus_order(_menu)

func _wire_pause_actions() -> void:
	if _pause == null: return
	var buttons := _pause.find_children("*", "Button", true, false)
	for node in buttons:
		var button := node as Button
		if button != null: button.focus_mode = Control.FOCUS_ALL
	var resume := _pause.find_child("ResumeButton", true, false) as Button
	var options := _pause.find_child("OptionsButton", true, false) as Button
	var menu := _pause.find_child("QuitToMenuButton", true, false) as Button
	var quit := _pause.find_child("QuitGameButton", true, false) as Button
	var column := _pause.find_child("VBoxContainer", true, false) as VBoxContainer
	var give_up := _pause.find_child("GiveUpButton", true, false) as Button
	if give_up == null and column != null:
		give_up = Button.new()
		give_up.name = "GiveUpButton"
		give_up.text = "Give up"
		give_up.focus_mode = Control.FOCUS_ALL
		give_up.custom_minimum_size = Vector2(0.0, 52.0)
		var menu_index := column.get_children().find(menu)
		column.add_child(give_up)
		column.move_child(give_up, menu_index + 1)
	if give_up != null: give_up.pressed.connect(_give_up)
	if column != null:
		_pause_skip = Button.new()
		_pause_skip.name = "SkipTutorialButton"
		_pause_skip.text = "Skip tutorial"
		_pause_skip.custom_minimum_size = Vector2(0.0, 52.0)
		_pause_skip.hide()
		_pause_skip.pressed.connect(_skip_active_tutorial)
		column.add_child(_pause_skip)
		if resume != null:
			column.move_child(_pause_skip, resume.get_index() + 1)
		_pause_status = column.get_node("PauseStatus") as Label
		_pause_retry = column.get_node("PauseRetryButton") as Button
		_pause_retry.pressed.connect(_retry_pause_action)
	if resume != null: resume.pressed.connect(close_pause)
	if options != null: options.pressed.connect(_open_options.bind(options))
	if menu != null: menu.pressed.connect(func(): quit_to_menu_requested.emit(); _return_to_menu())
	if quit != null: quit.pressed.connect(_quit_game)

func _skip_active_tutorial() -> void:
	if current_screen != &"pause" or _submission_locked or _run_bridge == null or not _run_bridge.has_method("skip_tutorial"):
		return
	_submission_locked = true
	var error: Error = _run_bridge.skip_tutorial()
	_submission_locked = false
	if error != OK:
		_set_pause_error(_bridge_error("Could not skip the tutorial."), _skip_active_tutorial)
		_pause_retry.grab_focus()
		return
	_clear_pause_error()
	_history.clear()
	get_tree().paused = false

func _give_up() -> void:
	if current_screen != &"pause" or _submission_locked or _run_bridge == null or not _run_bridge.has_method("give_up"): return
	_submission_locked = true
	var error: Error = _run_bridge.call("give_up")
	if error != OK:
		_submission_locked = false
		_unbind_discarded_run_hud()
		_set_pause_error(_bridge_error("Could not give up this run."), _give_up)
		return
	_unbind_run_hud()
	_clear_pause_error()
	_set_tutorial_loading(false)
	_submission_token += 1
	_submission_locked = false
	get_tree().paused = false
	quit_to_menu_requested.emit()
	_set_title_visible(true)
	_history.clear()
	_refresh_continue()
	show_screen(&"menu")

func _has_no_active_run() -> bool:
	return _run_bridge is RunUiBridge and not is_instance_valid((_run_bridge as RunUiBridge).controller)

func _unbind_discarded_run_hud() -> void:
	# A failed privacy reset deliberately discards gameplay before doing I/O.
	# Its queued nodes must be detached even though the reset still needs Retry.
	if _has_no_active_run():
		_unbind_run_hud()

func _unbind_run_hud() -> void:
	if is_instance_valid(_combat_hud_presenter):
		_combat_hud_presenter.unbind()
	if is_instance_valid(_options_controller):
		_options_controller.set_combat_controller(null)

func _set_pause_error(message: String, retry_action: Callable) -> void:
	if _pause_status != null: _pause_status.text = message; _pause_status.show()
	if _pause_retry != null: _pause_retry.show()
	_pause_retry_action = retry_action
	if current_screen == &"pause":
		_set_screen(&"pause")
	else:
		show_screen(&"pause")

func _clear_pause_error() -> void:
	if _pause_status != null: _pause_status.hide()
	if _pause_retry != null: _pause_retry.hide()
	_pause_retry_action = Callable()

func _retry_pause_action() -> void:
	if _pause_retry_action.is_valid(): _pause_retry_action.call()

func _open_options(invoking: Control) -> void:
	if _options_controller != null and _run_bridge != null:
		for property in _run_bridge.get_property_list():
			if property.name == "controller":
				var run: RunController = _run_bridge.get("controller")
				if run != null: _options_controller.set_combat_controller(run.player.combat_controller)
				break
	show_screen(&"options", invoking)
