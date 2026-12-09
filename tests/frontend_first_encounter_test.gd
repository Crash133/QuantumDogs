extends SceneTree

const ChoiceView = preload("res://Scripts/UI/first_encounter_choice_view.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var view = ChoiceView.new()
	root.add_child(view)
	await process_frame
	var received: Array = []
	view.starter_chosen.connect(func(starter_id: StringName) -> void: received.append(starter_id))
	view.skip_choice.connect(func(skip: bool) -> void: received.append(skip))
	view.back_requested.connect(func() -> void: received.append(&"back"))
	view.show_starter()
	var starter := view.get_node("StarterPanel") as RewardScreen
	var panel := starter.find_child("ProgressionRewardPanel", true, false) as ProgressionRewardPanel
	assert(starter.controller == null)
	assert(starter.view_model._service == null and starter.view_model._controller == null)
	assert(starter.view_model.offer.weapons == [&"saber", &"mantis_blades"])
	assert(panel.choices.get_child_count() == 2)
	assert(panel.confirm.disabled)
	# Even a programmatic invalid submission cannot start a run.
	panel.confirm.pressed.emit()
	starter.view_model.submit_selection([&"greatsword"])
	starter.view_model.submit_selection([&"saber", &"mantis_blades"])
	assert(received.is_empty())
	var saber := panel.choices.get_child(0) as Button
	var mantis := panel.choices.get_child(1) as Button
	saber.button_pressed = true
	mantis.button_pressed = true
	assert(not saber.button_pressed and mantis.button_pressed)
	assert(panel.selected == [&"mantis_blades"] and not panel.confirm.disabled)
	panel.confirm.pressed.emit()
	panel.confirm.pressed.emit()
	assert(received == [&"mantis_blades"])
	# Reopening clears the previous choice and its submission latch.
	view.show_starter()
	assert(panel.selected.is_empty() and panel.confirm.disabled)
	assert(not panel.choices.get_child(0).button_pressed and not panel.choices.get_child(1).button_pressed)
	(panel.choices.get_child(0) as Button).button_pressed = true
	panel.confirm.pressed.emit()
	assert(received == [&"mantis_blades", &"saber"])
	(starter.find_child("RewardPauseButton", true, false) as Button).pressed.emit()
	assert(received.back() == &"back")
	view.show_skip(false)
	assert(not view.find_child("SkipPanel", true, false).get_parent().visible)
	view.show_skip(true)
	assert(view.find_child("SkipPanel", true, false).get_parent().visible)
	starter.view_model.submit_selection([&"saber"])
	(view.find_child("PlayTutorialButton", true, false) as Button).pressed.emit()
	(view.find_child("SkipTutorialButton", true, false) as Button).pressed.emit()
	(view.find_child("BackButton", true, false) as Button).pressed.emit()
	assert(received == [&"mantis_blades", &"saber", &"back", false, true, &"back"])
	view.queue_free()
	saber = null
	mantis = null
	starter = null
	panel = null
	await process_frame
	print("frontend_first_encounter_test: PASS")
	quit(0)
