extends PanelContainer
## One binding-aware instruction. Progress remains owned by RunController.

const PROMPT_ROW := preload("res://Scripts/UI/input_prompt_row.gd")
const LESSONS := {
	RunProgressionState.Phase.TUTORIAL_1: [
		{"bit": RunProgressionState.Objective.LIGHT, "action": &"light", "text": "Land a light hit"},
		{"bit": RunProgressionState.Objective.HEAVY, "action": &"heavy", "text": "Land a heavy hit"},
		{"bit": RunProgressionState.Objective.DODGE, "action": &"dash", "text": "Dodge while the enemy prepares to attack"},
	],
	RunProgressionState.Phase.TUTORIAL_2: [
		{"bit": RunProgressionState.Objective.REVOLVER, "action": &"shoot", "text": "Shoot an enemy with the revolver"},
		{"bit": RunProgressionState.Objective.EXECUTION, "action": &"execute", "text": "Approach a knocked-down enemy and execute"},
	],
}

var _row: HBoxContainer
var _instruction: Label
var _progress: Label

func _init() -> void:
	name = "TutorialInstruction"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	# The vitals/encounter block occupies the top-left 145 logical pixels.
	offset_top = 160.0
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.03, 0.05, 0.1, 0.94)
	panel.set_content_margin_all(18.0)
	panel.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_row = HBoxContainer.new()
	_row.set_script(PROMPT_ROW)
	_row.add_theme_constant_override("separation", 16)
	var binding := HBoxContainer.new()
	binding.name = "Binding"
	binding.alignment = BoxContainer.ALIGNMENT_CENTER
	binding.add_theme_constant_override("separation", 2)
	_row.add_child(binding)
	_instruction = Label.new()
	_instruction.name = "Action"
	_instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction.add_theme_font_size_override("font_size", 23)
	_instruction.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
	_row.add_child(_instruction)
	column.add_child(_row)
	_progress = Label.new()
	_progress.name = "Progress"
	_progress.add_theme_font_size_override("font_size", 13)
	_progress.add_theme_color_override("font_color", Color(0.25, 0.9, 1.0))
	column.add_child(_progress)
	_set_mouse_passthrough(self)
	hide()

func _ready() -> void:
	get_parent().resized.connect(_layout_width)
	_layout_width()

func _layout_width() -> void:
	var width := minf(640.0, maxf(240.0, (get_parent() as Control).size.x - 48.0))
	offset_left = -width * 0.5
	offset_right = width * 0.5

func _set_mouse_passthrough(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			_set_mouse_passthrough(child)

func present(phase: int, mask: int, device: DeviceTracker.Device) -> void:
	var objectives: Array = LESSONS.get(phase, [])
	var completed := 0
	var current: Dictionary = {}
	for objective: Dictionary in objectives:
		if (mask & int(objective.bit)) != 0:
			completed += 1
		elif current.is_empty():
			current = objective
	visible = not current.is_empty()
	if not visible:
		return
	_instruction.text = current.text
	_progress.text = "LESSON %d   /   %d / %d" % [1 if phase == RunProgressionState.Phase.TUTORIAL_1 else 2, completed + 1, objectives.size()]
	_row.set("action", current.action)
	_row.call("refresh", device)
