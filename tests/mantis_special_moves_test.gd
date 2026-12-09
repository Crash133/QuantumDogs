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
	var controller := player.combat_controller
	controller.set_physics_process(false)
	player.set_physics_process(false)
	controller.combo.cancel()
	controller.combo.press(&"light")
	controller.combo.step()
	controller.combo.node_tick = 8
	controller.combo.press(&"light")
	controller.combo.step()
	controller.combo.node_tick = 8
	controller.combo.press(&"heavy")
	check(controller.combo.current_node.id == &"Ram", "exercise the authored Lunge/X-Cut/Ram branch")
	controller.state = CombatController.State.ATTACKING
	controller.combo.node_tick = 3
	var intent := controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(bool(intent.get("active", false)) and intent.get("velocity", Vector3.ZERO).length() > 0.0, "Ram has a committed forward burst rather than generic full-attack drift")
	var ram := controller.combo.current_node
	var spec := ram.hit_specs[0]
	check(spec.reaction_kind == &"pushback" and spec.knockback.z < 0.0, "Ram authors a directional pushback")
	check(is_equal_approx(spec.damage, 10.0), "Ram retains its original base damage")
	var target: Enemy = arena.enemies_root.get_child(0)
	var contact := HitContactContext.new()
	contact.melee = true
	contact.move_id = &"Ram"
	var stale_hit := HitData.new()
	stale_hit.source = player
	stale_hit.weapon_id = &"mantis_blades"
	stale_hit.feedback_burst_id = &"old-ram"
	stale_hit.contact_context = contact
	stale_hit.reaction_outcome = &"pushback"
	player.get_node("CombatHitAdapter").abilities._on_hit_landed(stale_hit, target)
	intent = controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(intent.get("velocity", Vector3.ZERO).length() > 0.0, "a lingering hit from an older Ram cannot stop a new Ram")
	var hit := HitResolver.new().resolve_contact(spec, 1.0, player, target, null, &"mantis_blades", Basis.IDENTITY, CombatHitAdapter.burst_id(player, controller.combo.attack_serial), contact)
	check(hit != null and hit.reaction_outcome == &"pushback" and target.reactions.planar_velocity.z < 0.0, "confirmed Ram applies the real target pushback reaction")
	intent = controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(intent.get("velocity", Vector3.ZERO).is_zero_approx(), "Ram stops driving the player after accepted contact")
	controller.combo.cancel()
	check(controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0).is_empty(), "cancel releases Ram movement ownership")
	controller.combo.current_node = ram
	controller.combo.attack_serial += 1
	controller.combo.advanced.emit(&"mantis_blades", &"Ram", 3)
	controller.combo.node_tick = 10
	intent = controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0)
	check(bool(intent.get("active", false)) and intent.get("velocity", Vector3.ZERO).is_zero_approx(), "Ram recovery cannot add generic attack drift")
	controller.combo.current_node = null
	check(controller.get_signature_lunge_intent(player.global_position, 1.0 / 60.0).is_empty(), "natural completion releases Ram even before the adapter ticks")
	arena.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("mantis_special_moves_test: PASS")
	quit(0 if failures.is_empty() else 1)
