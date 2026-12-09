extends SceneTree

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _run() -> void:
	var player := preload("res://Scenes/Components/Player.tscn").instantiate() as Player
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	await process_frame
	var controller := player.combat_controller
	controller.battery_drain_enabled = false
	controller.targeting_service = null
	controller.weapon_ability_host = null
	Input.action_press(&"move_right")
	for weapon in controller.weapons:
		controller.combo.set_weapon(weapon)
		for node in weapon.graph.nodes:
			for attack_tick in [0, node.duration_ticks / 2, node.duration_ticks - 1]:
				controller.combo.current_node = node
				controller.combo.node_tick = attack_tick
				controller.state = CombatController.State.ATTACKING
				controller.attack_direction = Vector3.FORWARD
				player.combat_facing = Vector3.FORWARD
				player.velocity = Vector3(5, 0, 0)
				player._physics_process(1.0 / 60.0)
				_check(is_zero_approx(player.velocity.x), "%s/%s allows sideways movement" % [weapon.id, node.id])
				_check(player.combat_facing.is_equal_approx(Vector3.FORWARD), "Attack facing changed")
				var expected_speed := node.lunge_distance * controller.tuning.tick_rate / node.duration_ticks
				_check(is_equal_approx(player.velocity.z, -expected_speed), "%s/%s slide overridden by input" % [weapon.id, node.id])
				controller.dash.configure(controller.tuning)
				controller.step([&"dash"])
				_check(controller.state == CombatController.State.DASHING and controller.combo.current_node == null,
					"%s/%s dash rejected at tick %d" % [weapon.id, node.id, attack_tick])
				_check(controller.dash_direction.is_equal_approx(Vector3.RIGHT), "Dash lost directional input")
				controller.input_buffer.clear()
				controller.heat.reduce_heat(controller.heat.maximum)
				for i in controller.tuning.dash_iframe_ticks + 1:
					controller.step()
	# Starting a new attack chooses a direction once. A buffered chain keeps it.
	controller.combo.set_weapon(controller.weapons[0])
	controller.state = CombatController.State.IDLE
	controller.input_direction = Vector3.FORWARD
	controller.is_airborne = false
	controller.step([&"light"])
	var initial_direction := controller.attack_direction
	var first_node := controller.combo.current_node
	controller.input_direction = Vector3.RIGHT
	for i in first_node.duration_ticks:
		controller.step([&"light"])
		_check(controller.attack_direction.is_equal_approx(initial_direction), "Combo input redirected the attack")
		if controller.combo.current_node != first_node:
			break
	_check(controller.combo.current_node != null and controller.combo.current_node != first_node, "Combo did not chain")
	controller.input_buffer.clear()
	for i in 400:
		controller.step()
		if controller.combo.current_node == null:
			break
	player._physics_process(1.0 / 60.0)
	_check(player.velocity.x > 0.0, "Movement stayed locked after the combo ended")
	Input.action_release(&"move_right")
	player.free()
	if failures.is_empty():
		print("PASS: all weapon nodes lock movement and facing, retain slide, permit directional dash, chain and unlock")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
