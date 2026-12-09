class_name FirstEncounterChoiceView
extends Control

signal starter_chosen(starter_id: StringName)
signal skip_choice(skip: bool)
signal back_requested

const STARTER_SCREEN := preload("res://Scenes/UI/RewardScreen.tscn")
const STARTER_IDS: Array[StringName] = [&"saber", &"mantis_blades"]

var _starter_panel: RewardScreen
var _skip_panel: PanelContainer
var _starter_submitted := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_starter_panel = STARTER_SCREEN.instantiate() as RewardScreen
	_starter_panel.name = "StarterPanel"
	add_child(_starter_panel)
	_starter_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_starter_panel.view_model.selection_submitted.connect(_on_starter_submitted)
	_starter_panel.pause_requested.connect(func() -> void: back_requested.emit())
	(_starter_panel.find_child("Title", true, false) as Label).text = "First weapon"
	(_starter_panel.find_child("DeckInfo", true, false) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_starter_panel.find_child("RewardPauseButton", true, false) as Button).text = "Back"

	_skip_panel = _build_panel("Tutorial")
	_skip_panel.name = "SkipPanel"
	var skip_column := _content_column(_skip_panel)
	_add_button(skip_column, "Play tutorial", "PlayTutorialButton", func() -> void: skip_choice.emit(false))
	_add_button(skip_column, "Skip tutorial", "SkipTutorialButton", func() -> void: skip_choice.emit(true))
	_add_button(skip_column, "Back", "BackButton", func() -> void: back_requested.emit())
	add_child(_centered(_skip_panel))
	hide()

func show_starter() -> void:
	_starter_submitted = false
	_starter_panel.present({"required_count": 1, "weapons": STARTER_IDS.duplicate(), "milestone": true}, {})
	_starter_panel.show()
	_skip_panel.get_parent().hide()
	show()

func show_skip(eligible: bool) -> void:
	_starter_panel.hide()
	_skip_panel.get_parent().visible = eligible
	visible = eligible

func _on_starter_submitted(ids: Array[StringName]) -> void:
	if _starter_submitted or not _starter_panel.is_visible_in_tree(): return
	if ids.size() != 1 or ids[0] not in STARTER_IDS: return
	_starter_submitted = true
	starter_chosen.emit(ids[0])

func _build_panel(title_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420.0, 0.0)
	var margin := MarginContainer.new()
	margin.name = "MarginContainer"
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	var column := VBoxContainer.new()
	column.name = "Content"
	column.add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	column.add_child(title)
	margin.add_child(column)
	panel.add_child(margin)
	return panel

func _content_column(panel: PanelContainer) -> VBoxContainer:
	return panel.get_node("MarginContainer/Content") as VBoxContainer

func _centered(panel: Control) -> CenterContainer:
	var center := CenterContainer.new()
	center.name = panel.name + "Layer"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	return center

func _add_button(column: VBoxContainer, label: String, node_name: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(340.0, 52.0)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(callback)
	column.add_child(button)
