extends SceneTree

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _run() -> void:
	var arena = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var player: Player = arena.player
	player.set_physics_process(false)
	player.combat_controller.set_physics_process(false)
	player.global_position = Vector3(0, 0.15, 0)
	var target: Enemy = arena.enemies_root.get_child(0)
	target.global_position = Vector3(0, 0.01, -1.3)
	for i in 3:
		await physics_frame
	var weapon := load("res://Assets/Weapons/mantis_blades.tres") as WeaponData
	var spec := weapon.graph.get_node(&"Overhead Throw").hit_specs[0]
	var contact := HitContactContext.new()
	contact.melee = true
	contact.move_id = &"Overhead Throw"
	var resolver := HitResolver.new()
	var hit := resolver.resolve_contact(spec, 1.0, player, target, null, &"mantis_blades", Basis.IDENTITY, &"throw-test", contact)
	check(hit != null and hit.reaction_outcome == &"overhead_throw", "confirmed Overhead Throw starts a real throw rather than an ordinary flinch")
	check(is_equal_approx(hit.damage, 10.0), "throw keeps its original damage, with no landing damage")
	var peak := target.global_position.y
	var landed := false
	for i in 100:
		await physics_frame
		if i == 10:
			var followup := resolver.resolve_contact(weapon.graph.get_node(&"Uppercut").hit_specs[0], 1.0, player, target, null, &"mantis_blades", Basis.IDENTITY, &"mid-throw-uppercut", contact)
			check(target.reactions.air.hold_ticks_left == 0 and followup.reaction_outcome != &"launch", "a launcher hit during Throw cannot freeze the arc or trigger player aerial follow")
		peak = maxf(peak, target.global_position.y)
		if target.reactions.is_knocked_down():
			landed = true
			break
	check(peak > 1.65, "throw arcs high enough to pass over the player")
	check(landed and target.global_position.z > player.global_position.z + 0.8, "thrown target lands behind the player and is knocked down")
	check(is_equal_approx(target.get_node("HealthComponent").get_health(), 4979.5), "only the two confirmed hits deal damage with the second hit using one weakening stack; landing adds none")
	check(player.global_position.is_equal_approx(Vector3(0, 0.15, 0)), "throw never teleports or carries the player")
	# A prior launch must not retain a stronger sideways impulse over the throw.
	arena.reset_scenario(&"common_chain")
	var airborne_target: Enemy = arena.enemies_root.get_child(0)
	airborne_target.global_position = Vector3(0, 0.1, -1.3)
	var launch := HitData.new()
	launch.reaction_kind = &"launch"
	launch.knockback = Vector3(8, 6, 0)
	airborne_target.reactions.apply_hit(launch, false)
	var redirect := resolver.resolve_contact(spec, 1.0, player, airborne_target, null, &"mantis_blades", Basis.IDENTITY, &"air-throw", contact)
	check(redirect.reaction_outcome == &"overhead_throw" and absf(airborne_target.reactions.planar_velocity.x) < 0.01 and airborne_target.reactions.planar_velocity.z > 0.0, "throw replaces an existing airborne impulse with its captured rearward trajectory")
	# Elite immunity is permanent, including during an armor opening.
	arena.reset_scenario(&"elite_openings")
	var elite: Enemy = arena.enemies_root.get_child(0)
	for i in 3:
		await physics_frame
	elite.reactions.open_from_parry()
	var elite_hit := resolver.resolve_contact(spec, 1.0, player, elite, null, &"mantis_blades", Basis.IDENTITY, &"elite-throw-test", contact)
	check(elite_hit != null and elite_hit.reaction_outcome != &"overhead_throw" and not elite.reactions.air.airborne and elite.reactions.planar_velocity.is_zero_approx(), "even an opened elite cannot be thrown")
	# Flying targets keep the accepted arc instead of immediately overriding it
	# with the ordinary drone drop reaction.
	arena.reset_scenario(&"common_chain")
	for old_target in arena.enemies_root.get_children():
		arena.enemies_root.remove_child(old_target)
		old_target.queue_free()
	player.global_position = Vector3(0, 0.15, 0)
	var drone: Enemy = arena._spawn(arena.drone_scene, &"drone", Vector3(0, 1, -1.3))
	var drone_hit := resolver.resolve_contact(spec, 1.0, player, drone, null, &"mantis_blades", Basis.IDENTITY, &"drone-throw", contact)
	check(drone_hit.reaction_outcome == &"overhead_throw" and drone.reactions.air.vertical_velocity > 0.0 and not drone.flying, "an eligible drone keeps the throw arc instead of replacing it with a drop")
	for i in 100:
		await physics_frame
		if drone.reactions.is_knocked_down():
			break
	check(drone.reactions.is_knocked_down() and drone.global_position.z > 0.8, "thrown drone lands behind into its normal downed recovery")
	# Backward travel is still collision-resolved when the landing spot is walled off.
	arena.reset_scenario(&"common_chain")
	player.global_position = Vector3(0, 0.15, -6.5)
	var wall_target: Enemy = arena.enemies_root.get_child(0)
	wall_target.global_position = Vector3(0, 0.01, -5.3)
	resolver.resolve_contact(spec, 1.0, player, wall_target, null, &"mantis_blades", Basis(Vector3.UP, PI), &"wall-throw", contact)
	for i in 100:
		await physics_frame
		if wall_target.reactions.is_knocked_down():
			break
	# Wall face is -7.5; the authored body capsule radius is about 0.212 m.
	check(wall_target.reactions.is_knocked_down() and wall_target.global_position.z > -7.31 and wall_target.reactions.planar_velocity.is_zero_approx(), "a blocked throw stops at the wall, lands and releases horizontal motion")
	arena.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("mantis_throw_test: PASS")
	quit(0 if failures.is_empty() else 1)
