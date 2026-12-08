class_name PromptGlyphs
extends RefCounted

# Labels and icons share the same active binding.
const XBOX_BUTTONS := ["A", "B", "X", "Y", "Back", "Guide", "Menu", "L3", "R3", "LB", "RB", "D-pad Up", "D-pad Down", "D-pad Left", "D-pad Right"]
const PLAYSTATION_BUTTONS := ["×", "○", "□", "△", "Create", "PS", "Options", "L3", "R3", "L1", "R1", "D-pad Up", "D-pad Down", "D-pad Left", "D-pad Right"]

static func get_glyph(action: StringName, device: DeviceTracker.Device) -> String:
	var event := get_binding(action, device)
	return _event_label(event, device) if event != null else "Unbound"

static func get_binding(action: StringName, device: DeviceTracker.Device) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event in InputMap.action_get_events(action):
		var gamepad := event is InputEventJoypadButton or event is InputEventJoypadMotion
		if gamepad != (device != DeviceTracker.Device.KEYBOARD_MOUSE):
			continue
		return event
	return null

## Asset names from Kenney Input Prompts (CC0). Empty means use the text label.
static func get_icon_names(action: StringName, device: DeviceTracker.Device) -> Array[String]:
	var event := get_binding(action, device)
	if event == null:
		return []
	var names: Array[String] = []
	if event is InputEventWithModifiers:
		if event.ctrl_pressed: names.append("keyboard_ctrl_outline")
		if event.alt_pressed: names.append("keyboard_alt_outline")
		if event.shift_pressed: names.append("keyboard_shift_outline")
		if event.meta_pressed: names.append("keyboard_command_outline")
	var name := _event_icon(event, device)
	if name.is_empty():
		return []
	names.append(name)
	return names

static func _event_icon(event: InputEvent, device: DeviceTracker.Device) -> String:
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code >= KEY_KP_0 and code <= KEY_KP_9:
			return "keyboard_%d_outline" % (code - KEY_KP_0)
		var keypad_icons := {KEY_KP_ENTER: "numpad_enter", KEY_KP_ADD: "numpad_plus",
			KEY_KP_SUBTRACT: "minus", KEY_KP_MULTIPLY: "asterisk", KEY_KP_DIVIDE: "slash_forward",
			KEY_KP_PERIOD: "period"}
		if keypad_icons.has(code):
			return "keyboard_" + keypad_icons[code] + "_outline"
		var key := OS.get_keycode_string(code).to_lower()
		key = {"left": "arrow_left", "right": "arrow_right", "up": "arrow_up", "down": "arrow_down",
			"pageup": "page_up", "pagedown": "page_down", "capslock": "capslock",
			"ctrl": "ctrl", "meta": "command", "kp enter": "numpad_enter"}.get(key, key)
		return "keyboard_" + key + "_outline"
	if event is InputEventMouseButton:
		return {MOUSE_BUTTON_LEFT: "mouse_left_outline", MOUSE_BUTTON_RIGHT: "mouse_right_outline",
			MOUSE_BUTTON_MIDDLE: "mouse_scroll_outline", MOUSE_BUTTON_WHEEL_UP: "mouse_scroll_up_outline",
			MOUSE_BUTTON_WHEEL_DOWN: "mouse_scroll_down_outline", MOUSE_BUTTON_XBUTTON1: "mouse_side_back_outline",
			MOUSE_BUTTON_XBUTTON2: "mouse_side_forward_outline"}.get(event.button_index, "")
	var playstation := device == DeviceTracker.Device.PLAYSTATION
	if event is InputEventJoypadButton:
		var names := [
			"playstation_button_cross", "playstation_button_circle", "playstation_button_square", "playstation_button_triangle",
			"playstation5_button_create", "", "playstation5_button_options", "playstation_button_l3", "playstation_button_r3",
			"playstation_trigger_l1", "playstation_trigger_r1", "playstation_dpad_up", "playstation_dpad_down",
			"playstation_dpad_left", "playstation_dpad_right"
		] if playstation else [
			"xbox_button_a", "xbox_button_b", "xbox_button_x", "xbox_button_y", "xbox_button_view", "xbox_guide",
			"xbox_button_menu", "xbox_ls", "xbox_rs", "xbox_lb", "xbox_rb", "xbox_dpad_up", "xbox_dpad_down",
			"xbox_dpad_left", "xbox_dpad_right"
		]
		if event.button_index >= names.size() or names[event.button_index].is_empty():
			return ""
		return names[event.button_index] + "_outline"
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_TRIGGER_LEFT:
			return "playstation_trigger_l2_outline" if playstation else "xbox_lt_outline"
		if event.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "playstation_trigger_r2_outline" if playstation else "xbox_rt_outline"
		var stick := "l" if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] else "r"
		var direction := ("left" if event.axis_value < 0 else "right") if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else ("up" if event.axis_value < 0 else "down")
		return ("playstation" if playstation else "xbox") + "_stick_" + stick + "_" + direction
	return ""

static func _event_label(event: InputEvent, device: DeviceTracker.Device) -> String:
	if event is InputEventJoypadButton:
		var labels := PLAYSTATION_BUTTONS if device == DeviceTracker.Device.PLAYSTATION else XBOX_BUTTONS
		return labels[event.button_index] if event.button_index < labels.size() else event.as_text()
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_TRIGGER_LEFT:
			return "L2" if device == DeviceTracker.Device.PLAYSTATION else "LT"
		if event.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "R2" if device == DeviceTracker.Device.PLAYSTATION else "RT"
		var stick := "Left Stick" if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] else "Right Stick"
		var direction := ("Left" if event.axis_value < 0.0 else "Right") if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else ("Up" if event.axis_value < 0.0 else "Down")
		return "%s %s" % [stick, direction]
	var label := event.as_text()
	if event is InputEventKey:
		label = OS.get_keycode_string(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
	elif event is InputEventMouseButton:
		label = {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}.get(event.button_index, event.as_text())
	if event is InputEventWithModifiers:
		var modifiers: Array[String] = []
		if event.ctrl_pressed: modifiers.append("Ctrl")
		if event.alt_pressed: modifiers.append("Alt")
		if event.shift_pressed: modifiers.append("Shift")
		if event.meta_pressed: modifiers.append("Meta")
		modifiers.append(label)
		return " + ".join(modifiers)
	return label
