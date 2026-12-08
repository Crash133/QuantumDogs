extends HBoxContainer

const ICON_DIRECTORY := "res://Assets/UI/InputPrompts/"
@export var action: StringName = &"dash"
var _device: DeviceTracker.Device = DeviceTracker.Device.KEYBOARD_MOUSE
var _signature := ""
var _refresh_elapsed := 0.0

func _ready() -> void:
	refresh(_device)

func _process(delta: float) -> void:
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.25 and is_visible_in_tree():
		_refresh_elapsed = 0.0
		refresh(_device)

func refresh(device: DeviceTracker.Device) -> void:
	_device = device
	var caption := PromptGlyphs.get_glyph(action, device)
	var names := PromptGlyphs.get_icon_names(action, device)
	var signature := "%s|%s" % [caption, ",".join(names)]
	if signature == _signature:
		return
	_signature = signature
	var binding := get_node("Binding") as HBoxContainer
	for child in binding.get_children():
		binding.remove_child(child)
		child.queue_free()
	tooltip_text = caption + " — " + (get_node("Action") as Label).text
	var textures: Array[Texture2D] = []
	for name in names:
		var path := ICON_DIRECTORY + name + ".png"
		if not ResourceLoader.exists(path):
			textures.clear()
			break
		textures.append(load(path) as Texture2D)
	if textures.is_empty():
		var fallback := Label.new()
		fallback.text = caption
		fallback.add_theme_font_size_override("font_size", 12)
		binding.add_child(fallback)
		return
	for texture in textures:
		if binding.get_child_count() > 0:
			var plus := Label.new()
			plus.text = "+"
			plus.add_theme_font_size_override("font_size", 12)
			binding.add_child(plus)
		var icon := TextureRect.new()
		icon.texture = texture
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		binding.add_child(icon)
