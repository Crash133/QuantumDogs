extends SceneTree

const STORE_SCRIPT = preload("res://Scripts/UI/options_store.gd")
const CONTROLLER_SCRIPT = preload("res://Scripts/UI/options_controller.gd")

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _run() -> void:
	var path := OS.get_environment("TEMP").path_join("eol_crowd_testing_options_test_%s.cfg" % Time.get_ticks_usec())
	var absolute_path := ProjectSettings.globalize_path(path)
	var config := ConfigFile.new()
	config.set_value("settings", "master_volume", 0.42)
	config.set_value("settings", "music_volume", 0.31)
	config.set_value("settings", "sfx_volume", 0.73)
	_check(config.save(path) == OK, "Could not create isolated legacy options config")

	var store = STORE_SCRIPT.new()
	store.path = path
	var loaded: Dictionary = store.load_settings()
	_check(loaded.get("crowd_testing", true) == false, "Missing legacy crowd_testing key must default false")
	_check(is_equal_approx(loaded.master_volume, 0.42), "Legacy master volume changed")
	_check(is_equal_approx(loaded.music_volume, 0.31), "Legacy music volume changed")
	_check(is_equal_approx(loaded.sfx_volume, 0.73), "Legacy SFX volume changed")

	var controller = CONTROLLER_SCRIPT.new()
	controller.store = store
	controller.settings = loaded
	controller._crowd_testing_forced = false
	var panel := Control.new()
	var settings_box := VBoxContainer.new()
	settings_box.name = "Settings"
	panel.add_child(settings_box)
	controller.attach_panel(panel)
	var checkbox := panel.find_child("CrowdTestingCheck", true, false) as CheckButton
	_check(checkbox != null and checkbox.text == "Crowd testing", "Options checkbox is missing or incorrectly labelled")
	if checkbox != null:
		checkbox.toggled.emit(true)
		_check(bool(controller.settings.crowd_testing), "Toggling Crowd testing did not update controller settings")
		var saved := store.load_settings()
		_check(bool(saved.crowd_testing), "Toggling Crowd testing did not persist the option")
		_check(is_equal_approx(saved.master_volume, 0.42), "Saving Crowd testing changed master volume")
		_check(is_equal_approx(saved.music_volume, 0.31), "Saving Crowd testing changed music volume")
		_check(is_equal_approx(saved.sfx_volume, 0.73), "Saving Crowd testing changed SFX volume")

	_check(not CONTROLLER_SCRIPT.crowd_testing_forced(PackedStringArray()), "Override unexpectedly active without argument")
	_check(CONTROLLER_SCRIPT.crowd_testing_forced(PackedStringArray(["--crowd-testing"])), "Command line override was not detected")
	controller.settings.crowd_testing = false
	controller._crowd_testing_forced = true
	controller._refresh_controls()
	_check(controller.is_crowd_testing_enabled(), "Command line override did not force the effective option on")
	_check(checkbox.button_pressed and checkbox.disabled, "Forced option should be visible as enabled and locked")

	controller.free()
	panel.free()
	DirAccess.remove_absolute(absolute_path)
	if failures.is_empty():
		print("PASS: legacy default, UI toggle persistence, CLI override and volume preservation")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
