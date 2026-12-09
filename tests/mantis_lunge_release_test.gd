extends SceneTree

var failures := PackedStringArray()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var player := preload("res://Scenes/Components/Player.tscn").instantiate() as Player
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	await process_frame
	var controller := player.combat_controller
	controller.battery_drain_enabled = false
	controller.targeting_service = null
	var mantis: WeaponData
	for weapon in controller.weapons:
		if weapon.id == &"mantis_blades":
			mantis = weapon
	controller.combo.set_weapon(mantis)
	var host := WeaponAbilityHost.new()
	player.add_child(host)
	host.setup(controller, player, null)
	controller.weapon_ability_host = host
	var target := Node3D.new()
	root.add_child(target)
	target.position = Vector3(0, 0, -0.5)
	var runtime := host.find_runtime(preload("res://Scripts/Combat/mantis_signature_lunge.gd"))
	_check(runtime != null, "Mantis must expose its signature ability")
	Input.action_press(&"move_right")
	for scenario in ["arrived", "blocked", "target_lost", "chained", "cancelled"]:
		player.position = Vector3.ZERO
		player.velocity = Vector3.ZERO
		target.position = Vector3(0, 0, -0.5 if scenario == "arrived" else -8.0)
		controller.combo.cancel()
		controller.input_buffer.clear()
		controller.state = CombatController.State.IDLE
		runtime.revolver_hit(target)
		_check(controller.combo.press(&"light"), "Mantis opener must start")
		_check(controller.combo.current_node.id == &"Lunge", "Scenario must exercise the real Lunge node")
		controller.state = CombatController.State.ATTACKING
		host.tick(controller.combo.current_node, 0, [])
		var intent := host.signature_lunge_intent(player.position, 1.0 / 60.0)
		_check(bool(intent.get("active", false)), "Lunge must initially own movement")
		if scenario == "blocked":
			for i in 40:
				intent = host.signature_lunge_intent(player.position, 1.0 / 60.0)
			_check((intent.get("velocity") as Vector3).is_zero_approx(), "Blocked scenario must stop lunge motion")
		if scenario == "target_lost":
			root.remove_child(target)
		if scenario == "cancelled":
			controller.combo.cancel()
		elif scenario == "chained":
			var opener := controller.combo.current_node
			for i in opener.duration_ticks + 2:
				controller.combo.step()
				controller.combo.press(&"light")
				if controller.combo.current_node != opener:
					break
			_check(controller.combo.current_node != null and controller.combo.current_node != opener, "Lunge must chain into a follow-up")
			host.tick(controller.combo.current_node, controller.combo.node_tick, [])
			_check(host.signature_lunge_intent(player.position, 1.0 / 60.0).is_empty(), "Lunge must release movement when a follow-up starts")
		for i in 200:
			controller.combo.step()
			host.tick(controller.combo.current_node, controller.combo.node_tick, [])
			if controller.combo.current_node == null:
				break
		controller.state = CombatController.State.IDLE
		_check(host.signature_lunge_intent(player.position, 1.0 / 60.0).is_empty(), scenario + ": completed lunge must release movement")
		player._physics_process(1.0 / 60.0)
		_check(player.velocity.x > 0.0, scenario + ": player must move after lunge ends")
		if scenario == "target_lost":
			root.add_child(target)
	Input.action_release(&"move_right")
	player.free()
	target.free()
	if failures.is_empty():
		print("PASS: Mantis arrival, blocked route, target loss, chaining and cancellation release player movement")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
