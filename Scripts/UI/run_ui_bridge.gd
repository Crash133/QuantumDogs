class_name RunUiBridge
extends Node

signal level_started(depth: int, context: StageContext)
signal reward_offered(offer: Dictionary)
signal transition_failed(error: String)
signal run_ended(summary: Dictionary)
signal level_transition_committed(result: Resource, context: StageContext)
signal tutorial_generation_started

const BOOTSTRAP_SCENE := "res://Scenes/Integration/RunBootstrap.tscn"
const OPTIONS_STORE_SCRIPT = preload("res://Scripts/UI/options_store.gd")

var catalog: ProgressionCatalog = IntegrationContent.make_catalog()
var profile_store := ProfileStore.new()
var checkpoint_store := RunCheckpointStore.new()
var bootstrap: RunBootstrap
var controller: RunController
var last_flow_error := ""
var last_mode: StringName = &"Normal"
var _seed := 0
var _startup_resources: Array[Resource] = []
var _crowd_testing_enabled := false
var _reset_requested := false

func set_crowd_testing_enabled(value: bool) -> void:
	_crowd_testing_enabled = value
	if is_instance_valid(controller):
		controller.crowd_testing_enabled = value

func can_skip_tutorial() -> bool:
	if prepare_menu() != OK:
		return false
	var profile := profile_store.load_profile(catalog)
	return profile_store.last_error == OK and profile.tutorial_completed

func can_skip_active_tutorial() -> bool:
	return is_instance_valid(controller) and controller.can_skip_active_tutorial()

func skip_tutorial() -> Error:
	if not is_instance_valid(controller):
		last_flow_error = "Tutorial skip is unavailable."
		return ERR_UNAVAILABLE
	var error := controller.skip_tutorial()
	last_flow_error = controller.last_flow_error
	return error

## Keep the loaded resources alive so constructors and subsequent runs reuse
## the same weapon clips and enemy scenes from Godot's cache.
func prepare_run_resources() -> bool:
	if not _startup_resources.is_empty():
		return true
	var resources: Array[Resource] = []
	var paths: Array[String] = WeaponCatalog.WEAPON_PATHS.duplicate()
	paths.append(BOOTSTRAP_SCENE)
	paths.append_array(EnemyCatalog.SCENE_PATHS.values())
	for path in paths:
		if ResourceLoader.load_threaded_request(path) != OK:
			last_flow_error = "Could not load " + path.get_file()
			return false
		var status := ResourceLoader.load_threaded_get_status(path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			last_flow_error = "Could not load " + path.get_file()
			return false
		resources.append(ResourceLoader.load_threaded_get(path))
	for resource in resources:
		if resource is WeaponData:
			await CombatPoseMixer.prepare_weapon_clips(resource, get_tree())
	_startup_resources = resources
	return true

func continue_available() -> bool:
	if _reset_requested or _reset_marker_exists():
		return false
	if controller != null and controller.service.run != null and controller.service.run.ended:
		return false
	return checkpoint_store.has_valid_checkpoint(catalog)

func prepare_menu() -> Error:
	last_flow_error = ""
	if _reset_requested or _reset_marker_exists():
		return _finish_crowd_reset()
	profile_store.last_error = OK
	var error := checkpoint_store.reconcile_profile(profile_store, catalog)
	if error != OK:
		last_flow_error = "Could not reconcile the active run: " + error_string(error)
	return error

func start_new_run(mode: StringName, starter_id: StringName = &"", skip_tutorial: bool = false) -> bool:
	if is_instance_valid(controller):
		return false
	last_mode = mode
	var reconcile_error := prepare_menu()
	if reconcile_error != OK:
		if _reset_requested or _reset_marker_exists():
			return false
		# Confirmed New Game may replace an invalid checkpoint, but it cannot
		# proceed when profile persistence itself failed.
		if profile_store.last_error != OK: return false
		if not checkpoint_store.has_checkpoint(): return false
	if not _ensure_controller(): return false
	controller.profile_store = profile_store
	controller.checkpoint_store = checkpoint_store
	controller.catalog = catalog
	controller.profile_store.last_error = OK
	var ok := controller.start_new_run(mode, _seed if _seed != 0 else randi(), starter_id, skip_tutorial)
	last_flow_error = controller.last_flow_error
	if ok:
		_seed = randi()
		last_flow_error = ""
	else:
		_discard_run()
	return ok

func continue_run() -> bool:
	if is_instance_valid(controller):
		return false
	if prepare_menu() != OK: return false
	if not continue_available():
		last_flow_error = "No valid active-run checkpoint is available."
		return false
	if not _ensure_controller(): return false
	controller.profile_store = profile_store
	controller.checkpoint_store = checkpoint_store
	controller.catalog = catalog
	var ok := controller.continue_run()
	last_flow_error = controller.last_flow_error
	if not ok:
		_discard_run()
	return ok

func leave_run() -> Error:
	if is_instance_valid(controller):
		controller.stop_attempt()
	var error := prepare_menu()
	if error != OK: return error
	_discard_run()
	return OK

func give_up() -> Error:
	if _crowd_testing_enabled or _reset_requested or _reset_marker_exists():
		_reset_requested = true
		return _finish_crowd_reset()
	var error := prepare_menu()
	if error != OK:
		return error
	var profile := profile_store.load_profile(catalog)
	if FileAccess.file_exists(profile_store.path) and profile_store.last_error != OK:
		last_flow_error = "Could not load the run wallet: " + error_string(profile_store.last_error)
		return profile_store.last_error
	var previous_balance := profile.style_points
	profile.style_points = 0.0
	error = profile_store.save_profile(profile)
	if error != OK:
		last_flow_error = "Could not save the forfeited run currency: " + error_string(error)
		return error
	error = checkpoint_store.forfeit_currency()
	if error != OK:
		profile.style_points = previous_balance
		var rollback_error := profile_store.save_profile(profile)
		last_flow_error = "Could not forfeit checkpoint currency: " + error_string(error)
		if rollback_error != OK:
			last_flow_error += "; wallet recovery failed: " + error_string(rollback_error)
		return error
	_discard_run()
	return OK

func _reset_marker_path() -> String:
	return ProjectSettings.globalize_path(checkpoint_store.path + ".reset_pending")

func _reset_marker_exists() -> bool:
	return FileAccess.file_exists(_reset_marker_path()) or DirAccess.dir_exists_absolute(_reset_marker_path())

func _finish_crowd_reset() -> Error:
	_reset_requested = true
	_discard_run()
	_seed = 0
	last_mode = &"Normal"
	var marker := _reset_marker_path()
	if DirAccess.dir_exists_absolute(marker):
		return _reset_failed(ERR_FILE_BAD_PATH)
	if not FileAccess.file_exists(marker):
		var payload := ConfigFile.new()
		payload.set_value("reset", "pending", true)
		var marker_error := payload.save(marker + ".tmp")
		if marker_error == OK:
			marker_error = DirAccess.rename_absolute(marker + ".tmp", marker)
		if marker_error != OK:
			return _reset_failed(marker_error)
	var error := checkpoint_store.clear_all()
	if error == OK:
		error = profile_store.clear_all()
	if error == OK and FileAccess.file_exists(marker + ".tmp"):
		error = DirAccess.remove_absolute(marker + ".tmp")
	if error == OK:
		error = DirAccess.remove_absolute(marker)
	if error != OK:
		return _reset_failed(error)
	_reset_requested = false
	last_flow_error = ""
	return OK

func _reset_failed(error: Error) -> Error:
	last_flow_error = "Could not clear the tester's progress: " + error_string(error)
	return error

## A refused start must not leave its world (camera, falling player) behind the menu.
func _discard_run() -> void:
	if is_instance_valid(controller):
		controller.stop_attempt()
	if is_instance_valid(bootstrap):
		bootstrap.process_mode = Node.PROCESS_MODE_DISABLED
		bootstrap.queue_free()
	bootstrap = null
	controller = null

func attach_controller(run_controller: RunController) -> void:
	controller = run_controller
	if controller == null: return
	controller.level_started.connect(func(depth: int, context: StageContext) -> void: level_started.emit(depth, context))
	controller.reward_offered.connect(func(offer: Dictionary) -> void: reward_offered.emit(offer))
	controller.transition_failed.connect(_on_transition_failed)
	controller.run_ended.connect(_on_controller_run_ended)
	controller.tutorial_generation_started.connect(func() -> void: tutorial_generation_started.emit())
	controller.level_transition_committed.connect(func(result: Resource, context: StageContext) -> void: level_transition_committed.emit(result, context))

func retry_stage_clear() -> void:
	if controller == null: return
	controller.retry_stage_clear()

func _ensure_controller() -> bool:
	last_flow_error = ""
	if controller != null and is_instance_valid(controller): return true
	var packed := load(BOOTSTRAP_SCENE) as PackedScene
	if packed == null:
		last_flow_error = "Run startup scene could not be loaded."
		return false
	bootstrap = packed.instantiate() as RunBootstrap
	bootstrap.autostart = false
	if bootstrap.run != null:
		bootstrap.run.catalog = catalog
	# The front end always processes (menus work while paused); gameplay must freeze with the tree.
	bootstrap.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(bootstrap)
	if bootstrap.run == null:
		last_flow_error = "Combat could not start because the native hit library is unavailable."
		bootstrap.queue_free()
		bootstrap = null
		return false
	controller = bootstrap.run
	controller.profile_store = profile_store
	controller.checkpoint_store = checkpoint_store
	controller.catalog = catalog
	controller.crowd_testing_enabled = _crowd_testing_enabled
	_apply_run_options()
	attach_controller(controller)
	return true

func _apply_run_options() -> void:
	if controller == null or controller.player == null or controller.player.combat_controller == null: return
	var options_store: RefCounted = OPTIONS_STORE_SCRIPT.new()
	var settings: Dictionary = options_store.load_settings()
	controller.player.combat_controller.battery_drain_enabled = bool(settings.get("battery_drain_enabled", true))
	if controller.player.combat_controller.battery != null:
		controller.player.combat_controller.battery.drain_enabled = bool(settings.get("battery_drain_enabled", true))

func _on_transition_failed(error: String) -> void:
	last_flow_error = error
	if (
		is_instance_valid(controller) and controller.context == null
		and controller.coordinator.current_offer.is_empty()
		and (controller.service.run == null or controller.service.run.phase != RunProgressionState.Phase.TUTORIAL_2)
	):
		_discard_run()
	transition_failed.emit(error)

func _on_controller_run_ended(summary: Dictionary) -> void:
	if _crowd_testing_enabled or _reset_requested or _reset_marker_exists():
		var reset_error := _finish_crowd_reset()
		if reset_error != OK:
			summary["checkpoint_error"] = last_flow_error
	else:
		_discard_run()
	run_ended.emit(summary)
