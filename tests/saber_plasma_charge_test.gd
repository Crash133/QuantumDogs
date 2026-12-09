extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _run() -> void:
	var arena: Node3D = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena._select_weapon(&"saber")
	var player: Player = arena.player
	player.set_physics_process(false)
	player.combat_controller.set_physics_process(false)
	var adapter: CombatHitAdapter = player.get_node("CombatHitAdapter")
	var host: WeaponAbilityHost = adapter.abilities
	var runtime = host.find_runtime(host.context.weapon.abilities[0].get_script())
	var move: ComboNode = host.context.weapon.graph.get_node(&"Swipe 1")
	for i in 6:
		runtime.attack_started(move)
	check(runtime.charge_count() == 0 and not runtime.is_charged(), "whiffed Saber attacks never charge plasma")
	# Feed actual accepted contacts through the resolver and CombatEvents/host.
	var target: Enemy = arena.enemies_root.get_child(0)
	target.set_physics_process(false)
	var resolver := HitResolver.new()
	var spec := HitSpec.new()
	spec.damage = 1.0
	spec.reaction_kind = &"none"
	spec.feedback_cue_id = &""
	resolver.resolve_contact(spec, 1.0, player, target, null, &"mantis")
	check(runtime.charge_count() == 0, "other weapons do not charge Saber")
	spec.damage = 0.0
	resolver.resolve_contact(spec, 1.0, player, target, null, &"saber")
	check(runtime.charge_count() == 0, "zero-damage contacts do not charge plasma")
	spec.damage = 1.0
	for i in 4:
		resolver.resolve_contact(spec, 1.0, player, target, null, &"saber")
	check(runtime.charge_count() == 4 and not runtime.is_charged(), "four confirmed Saber hits remain below the five-hit threshold")
	resolver.resolve_contact(spec, 1.0, player, target, null, &"saber")
	check(runtime.charge_count() == 5 and runtime.is_charged(), "fifth landed Saber hit charges plasma")
	for i in 3:
		resolver.resolve_contact(spec, 1.0, player, target, null, &"saber")
	check(runtime.charge_count() == 5, "charged counter remains capped")
	player.combat_controller.combo.set_weapon(load("res://Assets/Weapons/mantis_blades.tres"))
	player.combat_controller.combo.set_weapon(load("res://Assets/Weapons/saber.tres"))
	runtime = host.find_runtime(host.context.weapon.abilities[0].get_script())
	check(runtime.charge_count() == 0 and not runtime.is_charged(), "switching away still clears Saber charge")
	runtime = null
	arena.queue_free()
	await process_frame
	if failures.is_empty():
		print("saber_plasma_charge_test: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
