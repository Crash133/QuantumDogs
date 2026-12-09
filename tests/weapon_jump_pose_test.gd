extends SceneTree

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var player := preload("res://Scenes/Components/Player.tscn").instantiate() as Player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	await process_frame
	var rig := player.get_node("WeaponRigPresentation") as WeaponRigPresentation
	var controller := player.combat_controller
	for id in ["saber", "greatsword", "mantis_blades", "rocket_lance"]:
		var weapon := load("res://Assets/Weapons/%s.tres" % id) as WeaponData
		controller.is_airborne = false
		controller.combo.set_weapon(weapon)
		rig.animation_player.advance(5.0) # Finish the grounded equip pose.
		rig._physics_process(0.0)
		controller.is_airborne = true
		player.velocity.y = player.JUMP_VELOCITY
		rig._physics_process(0.0)
		_expect(rig, weapon.poses.jump_start)
		var rise_seconds: float = player.JUMP_VELOCITY / player.GRAVITY
		var takeoff_length := rig.animation_player.current_animation_length
		if not is_equal_approx(rig.animation_player.get_playing_speed() * rise_seconds, takeoff_length):
			failures.append("%s takeoff does not fit the ascent" % id)
		rig.animation_player.advance(rise_seconds)
		player.velocity.y = -0.01
		rig._physics_process(0.0)
		_expect(rig, weapon.poses.jump_idle)
		controller.is_airborne = false
		rig._physics_process(0.0)
		_expect(rig, weapon.poses.jump_end)
		rig.animation_player.advance(2.0)
		rig._physics_process(0.0)
		_expect(rig, weapon.poses.idle)
		controller.is_airborne = true # Step off a ledge.
		player.velocity.y = -1.0
		rig._physics_process(0.0)
		_expect(rig, weapon.poses.jump_idle)
	player.free()
	if failures.is_empty():
		print("PASS: takeoff, descent, landing, idle and ledge falls for all four weapons")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)

func _expect(rig: WeaponRigPresentation, clip: StringName) -> void:
	var expected := rig.player.get_node("CombatPoseMixer").runtime_clip_for(clip) as StringName
	if expected == &"" or rig.animation_player.assigned_animation != expected:
		failures.append("Expected %s, got %s" % [clip, rig.animation_player.assigned_animation])
