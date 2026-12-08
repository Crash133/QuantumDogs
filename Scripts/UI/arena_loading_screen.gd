extends ColorRect

const OPEN_SECONDS := 0.22
const CLOSE_SECONDS := 0.14
var _transition: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0
	var crt := ShaderMaterial.new()
	crt.shader = preload("res://Shaders/arena_loading.gdshader")
	material = crt
	var caption := Label.new()
	caption.text = "GENERATING ARENA"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", RewardStyle.FONT)
	caption.add_theme_font_size_override("font_size", 24)
	caption.add_theme_color_override("font_color", Color("#ffcf83"))
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func reveal(reduced_motion: bool) -> void:
	(material as ShaderMaterial).set_shader_parameter("reduced_motion", reduced_motion)
	show()
	_kill_transition()
	if reduced_motion:
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_transition.tween_property(self, "modulate:a", 1.0, OPEN_SECONDS)

func dismiss(reduced_motion: bool) -> void:
	_kill_transition()
	if reduced_motion:
		hide()
		modulate.a = 0.0
		return
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_transition.tween_property(self, "modulate:a", 0.0, CLOSE_SECONDS)
	_transition.tween_callback(hide)

func _kill_transition() -> void:
	if _transition != null and _transition.is_running():
		_transition.kill()
