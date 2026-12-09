extends SceneTree

const COSTS := [50.0, 75.0, 100.0, 125.0, 150.0, 200.0, 250.0, 325.0, 400.0]
var failures := PackedStringArray()
var catalog: ProgressionCatalog
var fixture: String

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _run() -> void:
	catalog = IntegrationContent.make_catalog()
	fixture = OS.get_environment("TEMP").path_join("eol_stat_levels_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(fixture)
	_check_purchases_and_builds()
	for reset_kind in ["give_up", "death", "interrupted"]:
		_check_crowd_reset(reset_kind)
	_check_normal_persistence()
	if failures.is_empty():
		print("PASS: levels 1-10, gradual capped bonuses, escalating costs and clean crowd resets")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _check_purchases_and_builds() -> void:
	var profile := PersistentProfile.new()
	profile.style_points = 10000.0
	var service := ProgressionService.new()
	service.profile = profile
	service.catalog = catalog
	service.run = RunProgressionState.begin_run(&"Normal", 17, catalog, &"saber")
	for row: Dictionary in service.profile_snapshot().stats:
		_check(row.level == 1 and row.cap == 10, "Fresh stats must display level 1 of 10")
	for definition in catalog.stat_definitions:
		_check(definition.max_level == 9, "%s must have nine paid upgrades after baseline level one" % definition.stat_id)
		for index in 9:
			var result := profile.try_purchase(definition.stat_id, catalog)
			_check(result.success and result.level == index + 1 and is_equal_approx(result.cost, COSTS[index]), "%s level %d purchase has correct cost and level" % [definition.stat_id, index + 1])
		var balance := profile.style_points
		_check(not profile.try_purchase(definition.stat_id, catalog).success and is_equal_approx(profile.style_points, balance), "Purchase above level 10 must not charge currency")
	_check(is_equal_approx(profile.style_points, 1625.0), "Maxing all five stats must cost 8375 Style Points")
	for row: Dictionary in service.profile_snapshot().stats:
		_check(row.level == 10 and row.cap == 10 and row.capped, "Fully upgraded stats must display level 10 of 10")
	var poor := PersistentProfile.new()
	poor.style_points = 49.0
	_check(not poor.try_purchase(&"damage", catalog).success and is_equal_approx(poor.style_points, 49.0) and poor.stat_levels.is_empty(), "Unaffordable purchase must leave balance and stat unchanged")
	var run := RunProgressionState.begin_run(&"Normal", 17, catalog, &"saber")
	var policy := load("res://Resources/Integration/placeholder_build_policy.tres") as CombatBuildPolicy
	var tuning := CombatTuning.new()
	var weapons := WeaponCatalog.create_default_weapons()
	for level in 10:
		for definition in catalog.stat_definitions:
			profile.stat_levels[definition.stat_id] = level
		var result := CombatBuildCompiler.new().compile(profile, run, catalog, tuning, weapons, policy)
		_check(result.ok, "All stats at level %d must compile into a playable build: %s" % [level, result.get("errors", [])])
		if result.ok:
			var build: CombatRunBuild = result.build
			_check(build.hit_multipliers[&"saber"].is_equal_approx(Vector2(1.0 + level * 0.5 / 9.0, 1.0 + level / 9.0)), "Damage and heat grow gradually without exceeding previous caps")
			_check(is_equal_approx(build.tuning.battery_baseline_drain_per_second, tuning.battery_baseline_drain_per_second * (1.0 - level * 0.4 / 9.0)), "Battery drain improves gradually")
			_check(build.tuning.dash_regen_ticks == roundi(tuning.dash_regen_ticks * (1.0 - level * 0.75 / 9.0)), "Dash recharge improves gradually")
			_check(is_equal_approx(build.tuning.heat_max, tuning.heat_max + level * 40.0 / 9.0), "Heat capacity improves gradually")

func _new_bridge(suffix: String) -> RunUiBridge:
	var bridge := RunUiBridge.new()
	bridge.catalog = catalog
	bridge.profile_store.path = fixture.path_join(suffix + "_profile.cfg")
	bridge.checkpoint_store.path = fixture.path_join(suffix + "_checkpoint.cfg")
	return bridge

func _seed_profile(bridge: RunUiBridge) -> void:
	var profile := PersistentProfile.new()
	profile.style_points = 321.0
	profile.tutorial_completed = true
	for definition in catalog.stat_definitions:
		profile.stat_levels[definition.stat_id] = 9
	_check(bridge.profile_store.save_profile(profile) == OK, "Seeded purchased stats")
	var loaded := bridge.profile_store.load_profile(catalog)
	_check(bridge.profile_store.last_error == OK and loaded.stat_levels.get(&"damage", 0) == 9, "Level ten survives profile save/reload")
	var run := RunProgressionState.begin_run(&"Normal", 41, catalog, &"saber", true)
	_check(bridge.checkpoint_store.save_pending_second_weapon(run, profile) == OK, "Seeded a checkpoint that could otherwise resurrect stats")

func _check_crowd_reset(kind: String) -> void:
	var bridge := _new_bridge(kind)
	bridge.set_crowd_testing_enabled(true)
	_seed_profile(bridge)
	if kind == "death":
		bridge._on_controller_run_ended({})
	elif kind == "interrupted":
		var blocked := bridge.profile_store.path + ".tmp"
		DirAccess.make_dir_absolute(blocked)
		_check(bridge.give_up() != OK, "Interrupted reset must report failure")
		var profile_path := bridge.profile_store.path
		var checkpoint_path := bridge.checkpoint_store.path
		bridge.free()
		DirAccess.remove_absolute(blocked)
		bridge = _new_bridge(kind)
		bridge.profile_store.path = profile_path
		bridge.checkpoint_store.path = checkpoint_path
		_check(bridge.prepare_menu() == OK, "Reset marker must finish cleanup even with crowd mode off")
	else:
		_check(bridge.give_up() == OK, "Crowd Give up must reset data")
	var fresh := bridge.profile_store.load_profile(catalog)
	for definition in catalog.stat_definitions:
		_check(fresh.stat_levels.get(definition.stat_id, 0) == 0, kind + ": every stat must return to zero")
	_check(is_zero_approx(fresh.style_points) and not bridge.continue_available(), kind + ": currency and old checkpoint must also reset")
	bridge.free()

func _check_normal_persistence() -> void:
	var bridge := _new_bridge("normal")
	_seed_profile(bridge)
	_check(bridge.give_up() == OK, "Ordinary Give up must leave normally")
	var saved := bridge.profile_store.load_profile(catalog)
	_check(saved.stat_levels.get(&"damage", 0) == 9, "Ordinary non-reset runs retain purchased stats")
	bridge.free()
