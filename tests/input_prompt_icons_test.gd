extends SceneTree

func _initialize() -> void:
	InputRebinder.new().reset_defaults()
	var keyboard := DeviceTracker.Device.KEYBOARD_MOUSE
	assert(PromptGlyphs.get_icon_names(&"heavy", keyboard) == ["keyboard_alt_outline", "mouse_left_outline"])
	assert(PromptGlyphs.get_icon_names(&"dash", DeviceTracker.Device.XBOX) == ["xbox_button_b_outline"])
	assert(PromptGlyphs.get_icon_names(&"light", DeviceTracker.Device.PLAYSTATION) == ["playstation_button_square_outline"])
	for device in DeviceTracker.Device.values():
		for action in InputRebinder.BINDABLE_ACTIONS:
			for icon_name in PromptGlyphs.get_icon_names(action, device):
				assert(ResourceLoader.exists("res://Assets/UI/InputPrompts/" + icon_name + ".png"), icon_name)
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_K
	InputMap.action_erase_events(&"dash")
	InputMap.action_add_event(&"dash", rebound)
	assert(PromptGlyphs.get_icon_names(&"dash", keyboard) == ["keyboard_k_outline"])
	assert(PromptGlyphs.get_glyph(&"dash", keyboard) == "K")
	assert(PromptGlyphs.get_icon_names(&"dash", DeviceTracker.Device.XBOX).is_empty())
	rebound.physical_keycode = KEY_KP_7
	assert(PromptGlyphs.get_icon_names(&"dash", keyboard) == ["keyboard_7_outline"])
	print("PASS: input icons match defaults, modifiers, controller families and rebound keys")
	quit()
