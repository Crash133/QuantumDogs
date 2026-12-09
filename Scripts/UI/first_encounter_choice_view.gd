class_name FirstEncounterChoiceView
extends Control

signal starter_chosen(starter_id: StringName)
signal back_requested

const STARTER_SCREEN := preload("res://Scenes/UI/RewardScreen.tscn")
const STARTER_IDS: Array[StringName] = [&"saber", &"mantis_blades"]

var _starter_panel: RewardScreen
var _starter_submitted := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_starter_panel = STARTER_SCREEN.instantiate() as RewardScreen
	_starter_panel.name = "StarterPanel"
	add_child(_starter_panel)
	_starter_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_starter_panel.get_node("Shade") as ColorRect).color = Color.BLACK
	_starter_panel.view_model.selection_submitted.connect(_on_starter_submitted)
	_starter_panel.pause_requested.connect(func() -> void: back_requested.emit())
	(_starter_panel.find_child("Title", true, false) as Label).text = "First weapon"
	(_starter_panel.find_child("DeckInfo", true, false) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_starter_panel.find_child("RewardPauseButton", true, false) as Button).text = "Back"

	hide()

func show_starter() -> void:
	_starter_submitted = false
	_starter_panel.present({"required_count": 1, "weapons": STARTER_IDS.duplicate(), "milestone": true}, {})
	_starter_panel.show()
	show()

func _on_starter_submitted(ids: Array[StringName]) -> void:
	if _starter_submitted or not _starter_panel.is_visible_in_tree(): return
	if ids.size() != 1 or ids[0] not in STARTER_IDS: return
	_starter_submitted = true
	starter_chosen.emit(ids[0])
