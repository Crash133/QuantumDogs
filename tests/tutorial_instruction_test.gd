extends SceneTree

var failures := PackedStringArray()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	InputRebinder.new().reset_defaults()
	var hud := load("res://Scenes/UI/CombatHud.tscn").instantiate() as Control
	root.add_child(hud)
	var presenter := CombatHudPresenter.new()
	root.add_child(presenter)
	presenter.attach_hud(hud)
	var run := RunController.new()
	run.context = StageContext.new()
	run.context.phase = RunProgressionState.Phase.TUTORIAL_1
	run.service.run = RunProgressionState.new()
	run.service.run.phase = RunProgressionState.Phase.TUTORIAL_1
	presenter.run_controller = run
	presenter._refresh_tutorial_hud()
	var prompt := hud.get_node_or_null("TutorialInstruction") as Control
	_check(prompt != null, "Tutorial must show a prominent instruction panel")
	if prompt != null:
		var instruction := prompt.find_child("Action", true, false) as Label
		var progress := prompt.find_child("Progress", true, false) as Label
		var binding := prompt.find_child("Binding", true, false) as HBoxContainer
		_check(prompt.visible and instruction.text.contains("light hit"), "First objective must explain landing a light hit")
		_check(progress.text.contains("1 / 3"), "Lesson 1 must show first-step progress")
		_check(binding.get_child_count() > 0, "Current instruction must display its input")
		var column := hud.get_node("RightColumn/WeaponStatus/WeaponColumn")
		for row_name in ["DashPrompt", "LightPrompt", "HeavyPrompt", "ShootPrompt", "ExecutePrompt"]:
			_check(not (column.get_node(row_name) as Control).visible, "Tutorial must hide competing command row " + row_name)
		run.service.run.tutorial_objectives = RunProgressionState.Objective.HEAVY
		presenter._refresh_tutorial_hud()
		_check(instruction.text.contains("light hit"), "Early heavy completion must leave light as the current objective")
		run.service.run.tutorial_objectives |= RunProgressionState.Objective.LIGHT
		presenter._refresh_tutorial_hud()
		_check(instruction.text.contains("Dodge") and instruction.text.contains("prepares"), "Skip completed objectives and explain dodge timing")
		_check(progress.text.contains("3 / 3"), "Skipped objectives must count toward lesson progress")
		run.service.run.tutorial_objectives = RunProgressionState.LESSON_1_MASK
		presenter._refresh_tutorial_hud()
		_check(not prompt.visible, "No stale instruction after every lesson objective is complete")
		run.service.run.tutorial_objectives = 0
		presenter._refresh_tutorial_hud()
		_check(prompt.visible and instruction.text.contains("light hit"), "A retry must restore the first instruction")
		run.service.run.phase = RunProgressionState.Phase.TUTORIAL_2
		presenter._refresh_tutorial_hud()
		_check(instruction.text.contains("revolver") and progress.text.contains("1 / 2"), "Lesson 2 must teach shooting first")
		var rebound := InputEventKey.new()
		rebound.physical_keycode = KEY_K
		InputMap.action_erase_events(&"shoot")
		InputMap.action_add_event(&"shoot", rebound)
		presenter.refresh_binding_prompts()
		var key_icon := binding.get_child(0) as TextureRect
		_check(key_icon != null and key_icon.texture.resource_path.ends_with("keyboard_k_outline.png"), "Rebinding must update the prominent input icon")
		run.service.run.tutorial_objectives |= RunProgressionState.Objective.REVOLVER
		presenter._refresh_tutorial_hud()
		_check(instruction.text.contains("knocked-down") and instruction.text.contains("execute"), "Execution instruction must explain its target condition")
		var tracker := DeviceTracker.new()
		tracker.current_device = DeviceTracker.Device.XBOX
		presenter.device_tracker = tracker
		presenter._on_device_changed(DeviceTracker.Device.XBOX)
		var controller_icon := binding.get_child(0) as TextureRect
		_check(controller_icon != null and controller_icon.texture.resource_path.contains("xbox"), "Device changes must update the prominent input icon")
		run.service.run.phase = RunProgressionState.Phase.ARCADE
		presenter._refresh_tutorial_hud()
		_check(not prompt.visible, "Arcade must hide tutorial instructions")
		_check((column.get_node("LightPrompt") as Control).visible, "Ordinary command rows must return after the tutorial")
		run.service.run.phase = RunProgressionState.Phase.TUTORIAL_1
		run.service.run.tutorial_objectives = 0
		presenter._refresh_tutorial_hud()
		presenter.unbind()
		_check(not prompt.visible, "Unbinding must hide stale tutorial instructions")
		tracker.free()
	InputRebinder.new().reset_defaults()
	presenter.free()
	run.free()
	hud.free()
	if failures.is_empty():
		print("PASS: one tutorial instruction advances, restores, hides and follows active bindings/devices")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
