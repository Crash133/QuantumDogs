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
	arena._select_weapon(&"rocket_lance")
	await process_frame
	var player: Player = arena.player
	player.set_physics_process(false)
	player.combat_controller.set_physics_process(false)
	player.combat_controller.targeting_service = null
	player.get_node("WeaponRigPresentation").set_physics_process(false)
	player.global_position = Vector3(0, 0.15, 0)
	player.combat_facing = Vector3.FORWARD
	player.model_pivot.global_basis = Basis.looking_at(-Vector3.FORWARD, Vector3.UP).scaled(player.model_pivot.global_basis.get_scale())
	player.combat_controller.attack_direction = Vector3.FORWARD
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
	combo.advanced.emit(&"rocket_lance", move, 1)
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
	var player: Player = arena.player
	var controller := player.combat_controller
	_start(arena, &"Lunge")
	var intent := controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(bool(intent.get("active", false)) and intent.get("velocity", Vector3.ZERO).is_zero_approx(), "Lance Lunge holds still during startup instead of generic full-node drift")
	controller.combo.node_tick = 7
	intent = controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(intent.get("velocity", Vector3.ZERO).z < -6.0 and absf(intent.get("velocity", Vector3.ZERO).x) < 0.01, "Lance Lunge commits a short forward burst")
	intent = controller.get_signature_lunge_intent(player.global_position + Vector3(0, 0, -2.1), 1.0 / 60.0)
	check(intent.get("velocity", Vector3.ZERO).is_zero_approx(), "committed Lunge cannot exceed its existing two-metre budget")
	controller.combo.node_tick = 15
	intent = controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(bool(intent.get("active", false)) and intent.get("velocity", Vector3.ZERO).is_zero_approx(), "Lunge recovery cannot add ordinary drift")
	controller.combo.current_node = null
	check(controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0).is_empty(), "natural Lunge completion releases movement before adapter tick")
	_start(arena, &"Lunge")
	controller.combo.cancel()
	check(controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0).is_empty(), "Lunge cancellation releases movement ownership")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	var rear: Enemy = arena.enemies_root.get_child(0)
	rear.global_position = Vector3(0, 0, 1.1)
	var front: Enemy = arena._spawn(arena.common_scene, &"common", Vector3(0, 0, -1.4))
	front.set_physics_process(false)
	await _swing(arena, &"Behind Stab")
	check(is_equal_approx(_health(rear), 4990.0), "rear butt-strike hits the enemy behind once for 10")
	check(is_equal_approx(_health(front), 5000.0), "rear butt-strike does not retain the ordinary forward contact")
	arena.queue_free()
	await process_frame

	for move in [&"Circle@Sweep", &"Circle@Stoke"]:
		arena = await _arena()
		var targets: Array[Enemy] = []
		var positions := [Vector3(0, 0, -1.3), Vector3(0, 0, 1.3), Vector3(-1.3, 0, 0), Vector3(1.3, 0, 0)]
		var first: Enemy = arena.enemies_root.get_child(0)
		first.global_position = positions[0]
		targets.append(first)
		for position in positions.slice(1):
			var enemy: Enemy = arena._spawn(arena.common_scene, &"common", position)
			enemy.set_physics_process(false)
			targets.append(enemy)
		var outside: Enemy = arena._spawn(arena.common_scene, &"common", Vector3(0, 0, -3.5))
		outside.set_physics_process(false)
		var high: Enemy = arena._spawn(arena.common_scene, &"common", Vector3(0, 3, -1.3))
		high.set_physics_process(false)
		await _swing(arena, move)
		for enemy in targets:
			check(is_equal_approx(_health(enemy), 4990.0), "%s catches nearby enemies in all directions exactly once" % move)
		check(is_equal_approx(_health(outside), 5000.0) and is_equal_approx(_health(high), 5000.0), "%s preserves finite outer radius and shallow vertical coverage" % move)
		check(is_equal_approx(Engine.time_scale, 1.0), "Lance Circle adds no slowdown")
		arena.queue_free()
		await process_frame

	arena = await _arena()
	var gathered: Enemy = arena.enemies_root.get_child(0)
	gathered.global_position = Vector3(0, 0, -1.5)
	_start(arena, &"Stoke")
	for tick in range(12):
		arena.player.combat_controller.combo.node_tick = tick
		await physics_frame
	check(gathered.reactions.gather.active(), "Stoke still gathers accepted contacts")
	var presenter: LanceAttractionPresenter = arena.feedback.lance_attraction_presenter
	var continuous_effect := presenter.effect
	check(continuous_effect != null, "Lance combo starts one persistent attraction effect")
	var stoke_pulses := continuous_effect.pulse_count if continuous_effect != null else -1
	# Advance a real combo link without cancelling the provider's chain lease.
	arena.player.combat_controller.combo.current_node = arena.player.combat_controller.combo.weapon.graph.get_node(&"Circle@Stoke")
	arena.player.combat_controller.combo.attack_serial += 1
	arena.player.combat_controller.combo.node_tick = 0
	for i in 2:
		await physics_frame
	check(gathered.reactions.gather.active(), "Stoke-to-Circle link retains gathered target lease")
	check(presenter.effect == continuous_effect, "linked move keeps the same attraction effect")
	check(continuous_effect != null and continuous_effect.pulse_count == stoke_pulses, "Circle@Stoke shared variant does not create a Stoke pulse")
	arena.player.combat_controller.combo.current_node = null
	for i in 2:
		await physics_frame
	check(not gathered.reactions.gather.active() and gathered.reactions.planar_velocity.z < -7.9, "natural chain completion releases gathered enemies using existing forward release")
	check(continuous_effect != null and continuous_effect.explosion_count == 1, "natural chain completion starts exactly one visual-only closing explosion")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	var distant: Enemy = arena.enemies_root.get_child(0)
	distant.global_position = Vector3(0, 0, -5)
	var fire_node := _start(arena, &"Fire")
	for tick in range(fire_node.duration_ticks + 1):
		arena.player.combat_controller.combo.node_tick = tick
		await physics_frame
		if tick == 12:
			check(distant.reactions.gather.active(), "Fire's accepted contact enters the existing gather reaction without changing its hit path")
	arena.player.combat_controller.combo.current_node = null
	for i in 12: await physics_frame
	check(is_equal_approx(_health(distant), 4990.0), "Fire keeps its existing six-metre cone and ten damage")
	arena.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("lance_specializations_test: PASS")
	quit(0 if failures.is_empty() else 1)
