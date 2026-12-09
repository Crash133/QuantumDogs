extends SceneTree

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _arena():
	var arena = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena._select_weapon(&"saber")
	await process_frame
	var player: Player = arena.player
	player.set_physics_process(false)
	player.combat_controller.set_physics_process(false)
	player.get_node("WeaponRigPresentation").set_physics_process(false)
	player.global_position = Vector3(0, 0.15, 0)
	player.combat_facing = Vector3.FORWARD
	player.model_pivot.global_basis = Basis.looking_at(-Vector3.FORWARD, Vector3.UP).scaled(player.model_pivot.global_basis.get_scale())
	player.combat_controller.attack_direction = Vector3.FORWARD
	player.combat_controller.targeting_service = null # Keep the fixture's committed forward direction.
	for enemy in arena.enemies_root.get_children():
		enemy.set_physics_process(false)
	return arena

func _start(arena, move: StringName) -> ComboNode:
	var controller: CombatController = arena.player.combat_controller
	var combo := controller.combo
	combo.cancel()
	combo.current_node = combo.weapon.graph.get_node(move)
	combo.attack_serial += 1
	combo.node_tick = 0
	controller.state = CombatController.State.ATTACKING
	combo.advanced.emit(&"saber", move, 1)
	return combo.current_node

func _swing(arena, move: StringName) -> void:
	var node := _start(arena, move)
	for tick in range(node.duration_ticks + 1):
		arena.player.combat_controller.combo.node_tick = tick
		await physics_frame
	arena.player.combat_controller.combo.current_node = null
	for i in 12:
		await physics_frame

func _health(enemy: Enemy) -> float:
	return enemy.get_node("HealthComponent").get_health()

func _run() -> void:
	var arena = await _arena()
	var front: Enemy = arena.enemies_root.get_child(0)
	front.global_position = Vector3(0, 0, -1.4)
	var side: Enemy = arena._spawn(arena.common_scene, &"common", Vector3(0.95, 0, -1.4))
	side.set_physics_process(false)
	await _swing(arena, &"Up Slash")
	check(is_equal_approx(_health(front), 4986.0), "Overhead Storm totals fourteen damage on its forward target")
	check(is_equal_approx(_health(side), 4986.0), "Overhead Storm includes off-axis targets inside its forward sphere")
	check(is_equal_approx(Engine.time_scale, 1.0), "overhead cut adds no hit-stop")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	arena.reset_scenario(&"elite_openings")
	var elite: Enemy = arena.enemies_root.get_child(0)
	elite.set_physics_process(false)
	elite.global_position = Vector3(0, 0, -1.4)
	await _swing(arena, &"Up Slash")
	check(elite.reactions._opening_left > 0.0 and is_equal_approx(_health(elite), 4986.0), "Overhead Storm opens closed elite armor without increasing damage")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	var adapter: CombatHitAdapter = arena.player.get_node("CombatHitAdapter")
	# Resolve from the loaded config; a direct class constant in this async test
	# creates a static GDScript dependency cycle during engine shutdown.
	var runtime = adapter.abilities.find_runtime(adapter.abilities.context.weapon.abilities[0].get_script())
	var storm: ComboNode = arena.player.combat_controller.combo.weapon.graph.get_node(&"Storm@Pass")
	var charge_hit := HitData.new()
	charge_hit.damage = 1.0
	for i in 5:
		runtime.hit_landed(charge_hit, null)
	check(runtime.is_charged(), "plasma charges from five landed hits")
	_start(arena, &"Storm@Pass")
	for tick in range(14):
		arena.player.combat_controller.combo.node_tick = tick
		await physics_frame
	var pool: CombatProjectilePool = adapter.abilities.context.projectile_pool
	check(runtime.is_charged() and pool != null and pool.active_count() == 1, "charged Storm still launches exactly one plasma flight")
	if pool != null:
		for flight in pool.get_children():
			if flight is CombatProjectile and flight.is_active:
				check(flight.velocity.normalized().dot(Vector3.FORWARD) > 0.999 and absf(flight.global_position.x) < 0.01, "moving blade contact must not change the plasma's forward aim or spawn lane")
				check(flight.hit_spec.reaction_kind == &"pushback" and is_equal_approx(flight.hit_spec.damage, 14.0), "plasma retains its copied Storm reaction and damage")
		arena.reset_scenario(&"common_chain")
		check(pool.active_count() == 0, "sandbox reset clears live plasma before fresh targets appear")
	arena.queue_free()
	await process_frame
	runtime = null
	pool = null
	storm = null
	adapter = null
	arena = null
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("saber_specializations_test: PASS")
	quit(0 if failures.is_empty() else 1)
