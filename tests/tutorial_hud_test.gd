extends SceneTree

func _initialize() -> void:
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
	var column := hud.get_node("RightColumn/WeaponStatus/WeaponColumn")
	for row_name in ["DashPrompt", "LightPrompt", "HeavyPrompt", "ShootPrompt", "ExecutePrompt"]:
		assert(column.get_node_or_null(row_name) != null)
	assert(hud.find_child("TutorialObjectives", true, false) == null)
	var light := column.get_node("LightPrompt") as HBoxContainer
	var light_label := light.get_node("Action") as Label
	run.service.run.tutorial_objectives = RunProgressionState.Objective.LIGHT
	presenter._refresh_tutorial_hud()
	assert(light_label.text.begins_with("[x]"))
	assert(light.modulate.g > light.modulate.r)
	run.service.run.tutorial_objectives = 0
	run.context.phase = RunProgressionState.Phase.TUTORIAL_2
	run.service.run.phase = RunProgressionState.Phase.TUTORIAL_2
	presenter._refresh_tutorial_hud()
	assert(not light_label.text.begins_with("[x]"))
	assert(light.modulate == Color.WHITE)
	var shoot := column.get_node("ShootPrompt") as HBoxContainer
	var shoot_binding := shoot.get_node("Binding") as HBoxContainer
	assert(shoot_binding.get_child_count() > 0)
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_K
	InputMap.action_erase_events(&"shoot")
	InputMap.action_add_event(&"shoot", rebound)
	presenter.refresh_binding_prompts()
	assert(shoot.tooltip_text.begins_with("K -"))
	assert(shoot_binding.get_child_count() > 0)
	assert(not shoot.tooltip_text.contains("hit an enemy"))
	run.service.run.tutorial_objectives = RunProgressionState.Objective.REVOLVER
	presenter._refresh_tutorial_hud()
	assert((shoot.get_node("Action") as Label).text.begins_with("[x]"))
	assert(shoot.tooltip_text.ends_with("complete"))
	run.service.run.tutorial_objectives = 0
	run.context.phase = RunProgressionState.Phase.ARCADE
	run.service.run.phase = RunProgressionState.Phase.ARCADE
	presenter._refresh_tutorial_hud()
	assert((shoot.get_node("Action") as Label).text == "Revolver")
	assert(shoot.modulate == Color.WHITE)
	assert(shoot.tooltip_text.begins_with("K -"))
	presenter.free()
	run.free()
	hud.free()
	print("PASS: HUD command rows preserve bindings and clear tutorial state across phase and attempt masks")
	quit()
