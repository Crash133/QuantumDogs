extends SceneTree

class MinimalFrontEnd extends FrontEndController:
	func _ready() -> void:
		pass

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _run() -> void:
	var fixture := OS.get_environment("EOL_TEST_ROOT")
	DirAccess.make_dir_recursive_absolute(fixture)
	check_refused_exits(fixture)
	await check_discarded_reset_exits(fixture)
	check_preview_persistence(fixture)
	check_dash_style_reuse()
	check_idle_widgets()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("audit_ui_regression_test: PASS")
	quit(0 if failures.is_empty() else 1)

func check_refused_exits(fixture: String) -> void:
	var bridge := RunUiBridge.new()
	bridge.catalog = IntegrationContent.make_catalog()
	bridge.profile_store.path = fixture.path_join("profile.cfg")
	bridge.checkpoint_store.path = fixture.path_join("checkpoint.cfg")
	var profile := PersistentProfile.new()
	profile.tutorial_completed = true
	var run := RunProgressionState.begin_run(&"Normal", 13, bridge.catalog, &"saber", true)
	check(bridge.checkpoint_store.save_pending_second_weapon(run, profile) == OK, "exit fixture saves checkpoint")
	var blocked := bridge.profile_store.path + ".tmp"
	DirAccess.make_dir_absolute(blocked)
	var controller := RunController.new()
	bridge.controller = controller
	check(bridge.leave_run() != OK, "profile reconciliation failure refuses exit")
	check(not controller._attempt_stopped and bridge.controller == controller, "refused leave preserves a resumable attempt")
	var app := MinimalFrontEnd.new()
	root.add_child(app)
	var presenter := CombatHudPresenter.new()
	var options := OptionsController.new()
	var combat := CombatController.new()
	presenter.run_controller = controller
	options.active_combat = combat
	app._run_bridge = bridge
	app._combat_hud_presenter = presenter
	app._options_controller = options
	for action in [&"_return_to_menu", &"_quit_game", &"_give_up"]:
		app.current_screen = &"pause"
		app.call(action)
		check(presenter.run_controller == controller, "%s refusal retains HUD binding" % action)
		check(options.active_combat == combat, "%s refusal retains combat options" % action)
		check(not app._submission_locked, "%s refusal allows retry" % action)
		paused = true
		app.close_pause()
		check(not paused and bridge.controller == controller, "%s ordinary refusal allows Resume" % action)
	DirAccess.remove_absolute(blocked)
	app._return_to_menu()
	check(controller._attempt_stopped and bridge.controller == null, "successful retry stops and discards attempt")
	check(presenter.run_controller == null and options.active_combat == null, "successful retry releases UI bindings")
	app.free()
	presenter.free()
	options.free()
	combat.free()
	controller.free()
	bridge.free()

func check_discarded_reset_exits(fixture: String) -> void:
	for action in [&"_return_to_menu", &"_quit_game", &"_give_up"]:
		var bridge := RunUiBridge.new()
		bridge.profile_store.path = fixture.path_join(String(action) + "_profile.cfg")
		bridge.checkpoint_store.path = fixture.path_join(String(action) + "_reset.cfg")
		# A directory at the owned marker path forces actual reset I/O failure.
		var blocked := bridge._reset_marker_path()
		DirAccess.make_dir_absolute(blocked)
		var bootstrap := RunBootstrap.new()
		var controller := RunController.new()
		var combat := CombatController.new()
		bootstrap.add_child(controller)
		bootstrap.add_child(combat)
		bridge.bootstrap = bootstrap
		bridge.controller = controller
		var app := MinimalFrontEnd.new()
		root.add_child(app)
		var presenter := CombatHudPresenter.new()
		var options := OptionsController.new()
		presenter.run_controller = controller
		options.active_combat = combat
		app._run_bridge = bridge
		app._combat_hud_presenter = presenter
		app._options_controller = options
		var pause_panel := Control.new()
		var resume := Button.new()
		resume.name = "ResumeButton"
		pause_panel.add_child(resume)
		app.add_child(pause_panel)
		app._pause = pause_panel
		app._screen_nodes[&"pause"] = pause_panel
		app.current_screen = &"pause"
		paused = true
		app.call(action)
		check(bridge.controller == null and bootstrap.is_queued_for_deletion(), "%s failed privacy reset still discards gameplay" % action)
		check(not bridge.last_flow_error.is_empty() and app.current_screen == &"pause", "%s reports refused reset" % action)
		check(presenter.run_controller == null and options.active_combat == null, "%s detaches bindings before discarded nodes are freed" % action)
		check(resume.disabled and not app._tutorial_loading, "%s disables Resume independently of tutorial loading" % action)
		app.close_pause()
		check(paused and app.current_screen == &"pause", "%s cannot resume discarded gameplay" % action)
		await process_frame
		check(not is_instance_valid(controller) and not is_instance_valid(combat), "%s discarded gameplay is freed on next frame" % action)
		check(presenter.run_controller == null and options.active_combat == null, "%s retains no stale gameplay references after deferred deletion" % action)
		DirAccess.remove_absolute(blocked)
		app._retry_pause_action()
		check(not bridge._reset_requested and not paused and not app._pause_retry_action.is_valid(), "%s Retry recovers after reset I/O is repaired" % action)
		app.free()
		presenter.free()
		options.free()
		bridge.free()

func check_preview_persistence(fixture: String) -> void:
	var options := OptionsController.new()
	check(options._display_mode_name(DisplayServer.WINDOW_MODE_FULLSCREEN) == &"borderless", "regular fullscreen snapshots as borderless")
	check(options._display_mode_name(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN) == &"fullscreen", "exclusive fullscreen snapshots as fullscreen")
	check(options._display_mode_name(DisplayServer.WINDOW_MODE_WINDOWED) == &"windowed", "windowed snapshot preserves windowed mode")
	options.store.path = fixture.path_join("options.cfg")
	options.settings = options.store.load_settings()
	options.begin_display_preview({"display_mode": &"fullscreen", "resolution": Vector2i(1920, 1080), "vsync": false})
	# Headless DisplayServer cannot switch real window modes; preserve a known
	# pre-preview snapshot to test persistence independently of that backend.
	options.original_display = {"display_mode": &"borderless", "resolution": Vector2i(1280, 720), "vsync": true}
	options.settings.master_volume = 0.42
	check(options.apply(options.settings) == OK, "volume persists during display preview")
	var saved: Dictionary = options.store.load_settings()
	check(saved.display_mode == &"borderless" and saved.resolution == Vector2i(1280, 720) and saved.vsync, "unconfirmed display values never reach disk")
	check(is_equal_approx(saved.master_volume, 0.42), "preview does not block volume persistence")
	check(options.preview_active and options.settings.display_mode == &"fullscreen", "unrelated apply preserves live preview")
	options.confirm_display_preview()
	saved = options.store.load_settings()
	check(saved.display_mode == &"fullscreen" and saved.resolution == Vector2i(1920, 1080) and not saved.vsync, "confirm persists the candidate display values")
	options.begin_display_preview({"display_mode": &"windowed", "resolution": Vector2i(1600, 900), "vsync": false})
	options.original_display = {"display_mode": &"borderless", "resolution": Vector2i(1280, 720), "vsync": true}
	options.settings.music_volume = 0.31
	options.apply(options.settings)
	options._on_preview_timeout()
	saved = options.store.load_settings()
	check(not options.preview_active and options.settings.display_mode == &"borderless", "timeout reverts the pending preview")
	check(saved.display_mode == &"borderless" and saved.resolution == Vector2i(1280, 720) and saved.vsync and is_equal_approx(saved.music_volume, 0.31), "timeout retains saved display and unrelated settings")
	options.free()

func check_dash_style_reuse() -> void:
	var presenter := CombatHudPresenter.new()
	var hud := Control.new()
	var row := HBoxContainer.new()
	row.name = "DashIcons"
	hud.add_child(row)
	presenter.hud = hud
	presenter._update_dash_icons(2, 3)
	var filled: StyleBox = row.get_child(0).get_theme_stylebox(&"panel")
	var empty: StyleBox = row.get_child(2).get_theme_stylebox(&"panel")
	check(row.get_child(1).get_theme_stylebox(&"panel") == filled, "filled dash icons share a style")
	presenter._update_dash_icons(2, 3)
	check(row.get_child(0).get_theme_stylebox(&"panel") == filled, "unchanged dash charges retain style resources")
	presenter._update_dash_icons(1, 4)
	check(row.get_child(0).get_theme_stylebox(&"panel") == filled and row.get_child(1).get_theme_stylebox(&"panel") == empty, "capacity and charge updates reuse both styles")
	presenter.free()
	hud.free()

func check_idle_widgets() -> void:
	var enemy := load("res://Scenes/Components/EnemyBase.tscn").instantiate() as Node3D
	var display := enemy.get_node("HealthDisplay").duplicate()
	enemy.free()
	root.add_child(display)
	var gauge := display.get_node("MeshInstance3D") as MeshInstance3D
	check(not display.is_processing() and not gauge.visible, "fresh idle gauge stops processing and hides geometry")
	display._on_health_component_health_changed(-20.0, 80.0, 0.8)
	check(display.is_processing() and gauge.visible, "damage wakes and reveals gauge")
	display._process_body(11.0)
	check(not display.is_processing() and not gauge.visible, "settled idle gauge sleeps again")
	display._on_health_component_health_changed(20.0, 100.0, 1.0)
	check(display.is_processing(), "healing wakes a sleeping gauge to update fill")
	display._process_body(0.15)
	check(is_equal_approx(display._fill, 1.0) and not display.is_processing() and not gauge.visible, "healed hidden gauge settles without revealing idle geometry")
	var indicator := EnemyWeakeningIndicator.new()
	display.add_child(indicator)
	check(not indicator.is_processing(), "empty weakening indicator does not process")
	indicator._on_state_changed(1, 0.1)
	check(indicator.visible and indicator.is_visible_in_tree() and indicator.is_processing(), "weakening stays visible beside a sleeping gauge")
	indicator._on_state_changed(0, 0.0)
	check(not indicator.visible and not indicator.is_processing(), "cleared weakening indicator sleeps")
	display.free()
