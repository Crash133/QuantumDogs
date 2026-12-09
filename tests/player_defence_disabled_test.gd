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
	root.add_child(player)
	await process_frame
	var controller := player.combat_controller
	controller.battery_drain_enabled = false
	controller.targeting_service = null
	controller.weapon_ability_host = null
	controller.step([&"light"])
	var attack := controller.combo.current_node
	_check(attack != null, "Player attack starts before defense input")
	controller.step([&"block"], true)
	_check(controller.state == CombatController.State.ATTACKING and controller.combo.current_node == attack,
		"Typed and held defense do not cancel or lock an attack")
	_check(controller.input_buffer.pressed_tick(&"block") < 0, "Disabled defense input is not buffered")
	controller.step([], true)
	_check(controller.state == CombatController.State.ATTACKING and controller.combo.current_node == attack,
		"Held defense does not lock an ongoing attack")

	controller.heat.add_heat(controller.heat.maximum)
	_check(not controller.heat.is_staggered(), "Full player heat does not stagger")
	var hit := HitData.new()
	hit.damage = 7.0
	var battery_before := controller.battery.value
	var result := player.take_hit(hit)
	_check(result == DefenseResolver.Result.DAMAGED, "Incoming hit remains damaging")
	_check(controller.battery.value < battery_before, "Incoming damage reaches the player meter")
	_check(controller.combo.current_node == attack and controller.state == CombatController.State.ATTACKING,
		"Damage at full heat does not stagger or cancel the player attack")

	var enemy_heat := HeatMeter.new()
	enemy_heat.configure(controller.tuning)
	enemy_heat.add_heat(enemy_heat.maximum)
	_check(enemy_heat.is_staggered(), "Enemy heat meter still staggers at maximum heat")

	player.free()
	if failures.is_empty():
		print("PASS: player defense and stagger disabled; damage, attacks and enemy stagger preserved")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
