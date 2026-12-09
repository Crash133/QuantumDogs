extends SceneTree

var failures := PackedStringArray()
var hits: Array[Dictionary] = []
var source_id := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _on_hit(hit: HitData, target: Object) -> void:
	if is_instance_valid(hit.source) and hit.source.get_instance_id() == source_id:
		hits.append({"damage": hit.damage, "heat": hit.heat, "target": target.get_instance_id(), "reaction": hit.reaction_outcome})

func _arena():
	var arena = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena._select_weapon(&"saber")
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
	source_id = player.get_instance_id()
	hits.clear()
	return arena

func _start(arena, move: StringName) -> void:
	var controller: CombatController = arena.player.combat_controller
	controller.combo.cancel()
	controller.combo.current_node = controller.combo.weapon.graph.get_node(move)
	controller.combo.attack_serial += 1
	controller.combo.node_tick = 0
	controller.state = CombatController.State.ATTACKING
	controller.combo.advanced.emit(&"saber", move, 1)

func _cast(arena, move: StringName) -> void:
	_start(arena, move)
	var release_tick: int = arena.player.combat_controller.combo.current_node.hit_specs[0].active_ticks.x
	for tick in range(release_tick + 1):
		arena.player.combat_controller.combo.node_tick = tick
		await physics_frame
	await physics_frame

func _fields(arena) -> Array:
	var host: WeaponAbilityHost = arena.player.get_node("CombatHitAdapter").abilities
	return host.active_attack_fields() if host.has_method("active_attack_fields") else []

func _can_move(arena) -> bool:
	var controller: CombatController = arena.player.combat_controller
	return controller.allows_attack_movement() if controller.has_method("allows_attack_movement") else false

func _health(enemy: Enemy) -> float:
	return enemy.get_node("HealthComponent").get_health()

func _wait_field() -> void:
	for i in 43:
		await physics_frame

func _run() -> void:
	var events := root.get_node("CombatEvents")
	events.hit_landed.connect(_on_hit)
	var arena = await _arena()
	var config: Resource = arena.player.combat_controller.combo.weapon.abilities[1]
	check(is_equal_approx(config.radius, 3.2), "all Storm variants use the requested doubled 3.2m radius")
	var enemy: Enemy = arena.enemies_root.get_child(0)
	enemy.global_position = Vector3(0, 0, -1.2)
	await _cast(arena, &"Storm@Pass")
	var fields := _fields(arena)
	check(fields.size() == 1, "Storm from Pass creates one independent sphere")
	check(_can_move(arena), "Storm releases movement after activation")
	check(arena.player.combat_controller.combo.can_cancel(&"jump"), "released Storm can be cancelled into a jump")
	var field_visuals: Array = arena.feedback.vfx_handler.effect_nodes().filter(func(effect): return effect.get_script().resource_path.ends_with("storm_slash_effect.gd"))
	check(field_visuals.size() == 1 and field_visuals[0].get_child_count() >= 36, "released Storm presents one dense spatial slash volume")
	check(is_equal_approx(_health(enemy), 4996.5), "first spatial cut deals 3.5 rather than an old 14-damage blade hit")
	check(enemy.reactions.stun_seconds_left == 0.0 and enemy.reactions.air.hold_ticks_left == 0 and enemy.reactions.planar_velocity.is_zero_approx(), "early cuts allow escape without flinch, hold or push")
	if not fields.is_empty():
		var center: Vector3 = fields[0].global_position
		check(center.is_equal_approx(Vector3(0, 0.15 + arena.player.body_scale, 0)), "Pass sphere captures the player's release center")
		Input.action_press(&"move_right")
		arena.player.set_physics_process(true)
		for i in 5:
			await physics_frame
		Input.action_release(&"move_right")
		arena.player.set_physics_process(false)
		check(arena.player.global_position.x > 0.1 and fields[0].global_position.is_equal_approx(center), "player can walk away while sphere stays fixed")
	enemy.global_position = Vector3(5, 0, 0)
	await _wait_field()
	check(is_equal_approx(_health(enemy), 4996.5), "escaping after the first cut avoids the remaining damage")
	check(_fields(arena).is_empty(), "sphere expires after its short burst")
	check(arena.feedback.vfx_handler.effect_nodes().filter(func(effect): return effect.get_script().resource_path.ends_with("storm_slash_effect.gd")).is_empty(), "field expiry also clears spatial slash presentation")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	enemy = arena.enemies_root.get_child(0)
	enemy.global_position = Vector3(0, 0, -1.2)
	arena.player.combat_controller.battery.value = 50.0
	arena.player.combat_controller.heat.value = 50.0
	await _cast(arena, &"Storm@Pass")
	# Once released, even changing weapon cannot move/delete the cast field.
	arena.player.combat_controller.combo.set_weapon(load("res://Assets/Weapons/mantis_blades.tres"))
	await _wait_field()
	check(hits.size() == 4 and is_equal_approx(_health(enemy), 4986.0), "four real pulses total fourteen damage with no duplicate blade or per-frame hit")
	check(is_equal_approx(arena.player.combat_controller.battery.value, 50.0 + arena.player.combat_controller.tuning.battery_hit_heal), "four cuts share one original source battery-recovery budget")
	check(is_equal_approx(arena.player.combat_controller.heat.value, 50.0 - arena.player.combat_controller.tuning.heat_hit_reduce), "four cuts share one original source heat-relief budget")
	check(is_equal_approx(hits.reduce(func(sum, hit): return sum + hit.heat, 0.0), 20.0), "Storm retains its original twenty target heat")
	check(enemy.reactions.planar_velocity.z < -5.9, "Pass finishing cut pushes grounded targets away from the sphere center")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	enemy = arena.enemies_root.get_child(0)
	enemy.global_position = Vector3(-0.5, 0, -1.95)
	var air: Enemy = arena._spawn(arena.common_scene, &"common", Vector3(0.5, 1.2, -1.95))
	air.set_physics_process(false)
	air.reactions.air.launch(5.0, 0)
	await _cast(arena, &"Storm@L-Sweep")
	fields = _fields(arena)
	check(fields.size() == 1, "L-Sweep creates its own forward sphere")
	if not fields.is_empty():
		check(absf(fields[0].global_position.z + 3.55) < 0.01, "doubled forward sphere's near rim still starts 0.35m ahead of the player")
	check(air.reactions.air.vertical_velocity > 0.0 and air.reactions.air.hold_ticks_left == 0, "early cuts don't freeze or prematurely slam airborne enemies")
	await _wait_field()
	check(is_equal_approx(_health(enemy), 4986.0) and enemy.reactions.is_knocked_down(), "L-Sweep finishes grounded targets with knockdown")
	check(is_equal_approx(_health(air), 4986.0) and air.reactions.air.vertical_velocity < 0.0, "finishing cut slams airborne targets down")
	arena.queue_free()
	await process_frame

	arena = await _arena()
	enemy = arena.enemies_root.get_child(0)
	enemy.global_position = Vector3(0.95, 0, -3.55)
	await _cast(arena, &"Up Slash")
	fields = _fields(arena)
	check(fields.size() == 1 and _can_move(arena), "Overhead Cut now releases a forward Storm and player movement")
	check(is_equal_approx(_health(enemy), 4996.5), "Overhead Storm starts with a 3.5 damage cut, without the old blade hit")
	if not fields.is_empty():
		check(absf(fields[0].global_position.z + 3.55) < 0.01, "Overhead Storm shares the forward sphere placement")
	await _wait_field()
	check(is_equal_approx(_health(enemy), 4986.0), "Overhead Storm retains fourteen total damage")
	arena.queue_free()
	await process_frame
	arena = await _arena()
	_start(arena, &"Storm@Pass")
	arena.player.combat_controller.combo.node_tick = 4
	await physics_frame
	arena.player.combat_controller.combo.cancel()
	await physics_frame
	check(_fields(arena).is_empty(), "cancelling before release creates no field")
	await _cast(arena, &"Storm@Pass")
	fields = _fields(arena)
	var old_id: int = fields[0].hitbox_id if not fields.is_empty() else -1
	arena.reset_scenario(&"common_chain")
	check(_fields(arena).is_empty() and not arena.hit_manager.hitboxes.has(old_id), "Reset removes field geometry before replacing targets")
	arena.queue_free()
	await process_frame
	events.hit_landed.disconnect(_on_hit)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("storm_cut_test: PASS")
	quit(0 if failures.is_empty() else 1)
