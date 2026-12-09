extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not ResourceLoader.exists("res://Scenes/CombatTesting.tscn"):
		push_error("CombatTesting scene must be available to run directly with F6")
		quit(1)
		return
	var arena = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var failures := PackedStringArray()
	if arena.player.combat_controller.weapons.size() != 4:
		failures.append("sandbox provides all four authored weapons")
	if arena.player.combat_controller.battery_drain_enabled:
		failures.append("sandbox disables battery drain")
	for fixture in [[&"common_chain", 1], [&"crowd_sweep", 8], [&"elite_openings", 1], [&"common_chain", 1]]:
		arena.reset_scenario(fixture[0])
		if arena.enemies_root.get_child_count() != fixture[1]:
			failures.append("reset produces exactly %d targets for %s" % [fixture[1], fixture[0]])
		for enemy in arena.enemies_root.get_children():
			if enemy.enemy_attacks_enabled:
				failures.append("targets are passive by default")
			var role = enemy.get_node("RoleController")
			role.step_physics(1.0)
			if role.state != &"pursue" or not enemy.direction.is_zero_approx():
				failures.append("passive targets must not wind up attacks, show telegraphs, or chase")
			if enemy.get_node("HealthComponent").max_health < 1000.0:
				failures.append("targets have enough health for full combo walkthroughs")
	if arena.get_node_or_null("TestingHud") == null:
		failures.append("sandbox displays controls and current attack")
	var controller = arena.player.combat_controller
	var adapter = arena.player.get_node("CombatHitAdapter")
	controller.set_physics_process(false)
	adapter.set_physics_process(false)
	controller.combo.press(&"light")
	controller.state = CombatController.State.ATTACKING
	controller.combo.node_tick = 7
	adapter._physics_process(0.0)
	var attack_ids := []
	for id in arena.hit_manager.hitboxes:
		var proxy = arena.hit_manager.hitboxes[id]
		if proxy.owner_combatant == arena.player and proxy.hit_spec != null:
			attack_ids.append(id)
	if attack_ids.is_empty():
		failures.append("reset test must exercise a real active melee hitbox")
	arena.reset_scenario(&"common_chain")
	for id in attack_ids:
		if arena.hit_manager.hitboxes.has(id):
			failures.append("reset must remove pre-reset native attacks before spawning fresh targets")
	arena.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("combat_testing_scene_test: PASS")
	quit(0 if failures.is_empty() else 1)
