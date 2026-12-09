extends SceneTree

var failures := PackedStringArray()
var catalog: ProgressionCatalog
var fixture: String

class FailSecondSave extends ProfileStore:
	var calls := 0
	func save_profile(profile: PersistentProfile) -> Error:
		calls += 1
		if calls == 2:
			last_error = ERR_CANT_CREATE
			return last_error
		return super.save_profile(profile)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	catalog = IntegrationContent.make_catalog()
	fixture = OS.get_environment("TEMP").path_join("eol_wallet_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(fixture)
	_check_new_game()
	_check_failed_new_game()
	_check_death()
	_check_menu_and_give_up()
	_check_failed_give_up()
	if failures.is_empty():
		print("PASS: new runs, death and Give up forfeit unspent currency; same-run Continue and purchased stats survive")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _profile() -> PersistentProfile:
	var profile := PersistentProfile.new()
	profile.style_points = 321.0
	profile.tutorial_completed = true
	profile.stat_levels[&"damage"] = 2
	return profile

func _check_new_game() -> void:
	var controller := RunController.new()
	controller.catalog = catalog
	controller._base_tuning = CombatTuning.new()
	controller._base_weapons = WeaponCatalog.create_default_weapons()
	controller.build_policy = load("res://Resources/Integration/placeholder_build_policy.tres")
	controller.profile_store.path = fixture.path_join("new_profile.cfg")
	controller.checkpoint_store.path = fixture.path_join("new_checkpoint.cfg")
	controller.profile_store.save_profile(_profile())
	var invalid := controller._prepare_new_game(&"invalid", 7, &"saber", true)
	_check(not invalid.get("success", false) and is_equal_approx(controller.profile_store.load_profile(catalog).style_points, 321.0), "Refused new run must preserve the existing wallet")
	var prepared := controller._prepare_new_game(&"Normal", 7, &"saber", true)
	_check(prepared.get("success", false), "New run must prepare successfully")
	if prepared.get("success", false):
		_check(is_zero_approx(prepared.profile.style_points), "New run starts with zero currency")
		_check(prepared.profile.stat_levels.get(&"damage", 0) == 2, "New run retains bought permanent stats")
	_check(is_zero_approx(controller.profile_store.load_profile(catalog).style_points), "New run persists an empty wallet")
	var checkpoint := controller.checkpoint_store.load_checkpoint(catalog)
	_check(not checkpoint.is_empty() and is_zero_approx(checkpoint.get("profile_style_points", -1.0)), "New checkpoint must not restore old currency")
	controller.free()

func _check_failed_new_game() -> void:
	var controller := RunController.new()
	controller.catalog = catalog
	controller._base_tuning = CombatTuning.new()
	controller._base_weapons = WeaponCatalog.create_default_weapons()
	controller.build_policy = load("res://Resources/Integration/placeholder_build_policy.tres")
	var store := FailSecondSave.new()
	store.path = fixture.path_join("failed_new_profile.cfg")
	controller.profile_store = store
	controller.checkpoint_store.path = fixture.path_join("failed_new_checkpoint.cfg")
	store.save_profile(_profile())
	store.calls = 0
	var old_run := RunProgressionState.begin_run(&"Normal", 11, catalog, &"saber", true)
	controller.checkpoint_store.save_pending_second_weapon(old_run, _profile())
	var prepared := controller._prepare_new_game(&"Normal", 99, &"saber", true)
	_check(not prepared.get("success", false), "Failed wallet save refuses new run")
	var old_checkpoint := controller.checkpoint_store.load_checkpoint(catalog)
	_check(not old_checkpoint.is_empty() and old_checkpoint.run.run_seed == 11, "Failed new wallet save must preserve the old Continue checkpoint")
	_check(is_equal_approx(store.load_profile(catalog).style_points, 321.0), "Failed new wallet save preserves the old run's currency")
	controller.free()

func _check_death() -> void:
	var store := ProfileStore.new()
	store.path = fixture.path_join("death_profile.cfg")
	var service := ProgressionService.new()
	service.configure(_profile(), RunProgressionState.begin_run(&"Normal", 9, catalog, &"saber"), catalog, store)
	store.save_profile(service.profile)
	service.on_player_dead(1)
	_check(is_equal_approx(service.profile.style_points, 321.0), "A revive must retain the current run wallet")
	service.on_player_dead(0)
	_check(is_zero_approx(service.profile.style_points) and is_zero_approx(store.load_profile(catalog).style_points), "Final death forfeits and persists unspent currency")
	_check(service.profile.stat_levels.get(&"damage", 0) == 2, "Ordinary death retains permanent stats")

func _check_menu_and_give_up() -> void:
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store.path = fixture.path_join("bridge_profile.cfg")
	bridge.checkpoint_store.path = fixture.path_join("bridge_checkpoint.cfg")
	var profile := _profile()
	bridge.profile_store.save_profile(profile)
	var run := RunProgressionState.begin_run(&"Normal", 11, catalog, &"saber", true)
	bridge.checkpoint_store.save_pending_second_weapon(run, profile)
	_check(bridge.leave_run() == OK, "Returning to menu must preserve Continue")
	_check(is_equal_approx(bridge.profile_store.load_profile(catalog).style_points, 321.0), "Returning to the menu within a run keeps checkpoint currency")
	_check(bridge.give_up() == OK, "Give up succeeds")
	_check(is_zero_approx(bridge.profile_store.load_profile(catalog).style_points), "Give up forfeits currency")
	_check(bridge.prepare_menu() == OK and is_zero_approx(bridge.profile_store.load_profile(catalog).style_points), "Checkpoint reconciliation cannot resurrect forfeited currency")
	_check(bridge.continue_available(), "Give up still preserves existing tutorial/Continue behavior")
	_check(bridge.profile_store.load_profile(catalog).stat_levels.get(&"damage", 0) == 2, "Give up preserves purchased permanent stats")
	bridge.free()

func _check_failed_give_up() -> void:
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store.path = fixture.path_join("failed_giveup_profile.cfg")
	bridge.checkpoint_store.path = fixture.path_join("failed_giveup_checkpoint.cfg")
	bridge.profile_store.save_profile(_profile())
	var run := RunProgressionState.begin_run(&"Normal", 13, catalog, &"saber", true)
	bridge.checkpoint_store.save_pending_second_weapon(run, _profile())
	var controller := RunController.new()
	bridge.controller = controller
	var blocked := bridge.checkpoint_store.path + ".tmp"
	DirAccess.make_dir_absolute(blocked)
	_check(bridge.give_up() != OK, "Failed checkpoint wallet save refuses Give up")
	_check(bridge.controller == controller and not controller._attempt_stopped, "Failed Give up must keep gameplay available for retry")
	DirAccess.remove_absolute(blocked)
	bridge.controller = null
	controller.free()
	bridge.free()
