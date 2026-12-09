extends SceneTree

var submitted: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var panel := preload("res://Scenes/Progression/RewardSelection.tscn").instantiate() as ProgressionRewardPanel
	root.add_child(panel)
	var model := ProgressionRewardViewModel.new()
	model.selection_submitted.connect(func(ids: Array[StringName]): submitted.assign(ids))
	model.present({"required_count": 1, "weapons": [&"saber", &"greatsword"]}, {})
	panel.set_view_model(model)
	var first := panel.choices.get_child(0) as Button
	var second := panel.choices.get_child(1) as Button
	first.button_pressed = true
	second.button_pressed = true
	if first.button_pressed or not second.button_pressed or panel.confirm.disabled:
		push_error("Choosing another weapon must replace the first and keep Confirm available")
		quit(1)
		return
	panel.refresh()
	panel.confirm.pressed.emit()
	if submitted != [&"greatsword"] or not panel.choices.get_child(1).button_pressed:
		push_error("The selected weapon must survive refresh and be the only submitted reward")
		quit(1)
		return
	var a := WeaponUpgradeDefinition.new()
	a.upgrade_id = &"a"
	var b := WeaponUpgradeDefinition.new()
	b.upgrade_id = &"b"
	model.present({"required_count": 2, "upgrades": [a, b]}, {})
	panel.set_view_model(model)
	panel.choices.get_child(0).button_pressed = true
	panel.choices.get_child(1).button_pressed = true
	panel.confirm.pressed.emit()
	if panel.confirm.disabled or submitted != [&"a", &"b"]:
		push_error("A two-pick upgrade offer must still accept both upgrades")
		quit(1)
		return
	print("PASS: weapon replacement, refresh, confirmation, and two-pick upgrades")
	panel.queue_free()
	await process_frame
	await process_frame
	quit()
