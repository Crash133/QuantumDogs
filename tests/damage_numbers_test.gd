extends SceneTree

var failures := PackedStringArray()

func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var arena: Node3D = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var director: FeedbackDirector = arena.feedback
	var handler: Node = director.get("damage_number_handler")
	_check(handler != null, "director owns a damage-number handler")
	if handler == null:
		arena.queue_free()
		await process_frame
		_finish()
		return
	var target: Node3D = arena.enemies_root.get_child(0)
	var source: Player = arena.player
	var events := root.get_node("CombatEvents")
	_check(handler.call("effect_nodes").is_empty(), "idle and whiff without landed events show no numbers")
	var resolver := HitResolver.new()
	var spec := HitSpec.new()
	spec.damage = 3.5
	spec.feedback_cue_id = &""
	spec.reaction_kind = &"none"
	var now := [1000]
	handler.set("clock", func() -> int: return now[0])
	director.clear_level()
	var hit := resolver.resolve_contact(spec, 1.0, source, target)
	var labels: Array = handler.call("effect_nodes")
	_check(labels.size() == 1 and labels[0].text == "4", "resolved damage renders rounded text even without a cue")
	var initial_scale: float = labels[0].scale.x
	_check(labels[0].modulate.is_equal_approx(Color(1.0, 1.0, 1.0, 0.0)), "small totals begin with white glass tint and no flat fill")
	for i in 3:
		now[0] += 150
		resolver.resolve_contact(spec, 1.0, source, target)
	labels = handler.call("effect_nodes")
	_check(labels.size() == 1 and labels[0].text == "14", "four nearby Storm pulses merge their unrounded amounts into 14")
	labels[0].call("_process", 0.2)
	_check(labels[0].scale.x > initial_scale and labels[0].modulate.b < 1.0, "accumulated damage visibly grows and shifts toward orange")
	now[0] += 300
	resolver.resolve_contact(spec, 1.0, source, target)
	labels = handler.call("effect_nodes")
	_check(labels.size() == 2 and labels[0].side == -labels[1].side, "expired merge window starts a separate alternating label")
	target.position.x += 2.0
	resolver.resolve_contact(spec, 1.0, source, target)
	_check(handler.call("effect_nodes").size() == 3, "distant contacts do not merge")
	var other := Node3D.new()
	arena.add_child(other)
	other.global_position = target.get_combat_center() - Vector3.UP
	events.emit_signal("hit_landed", hit, other)
	_check(handler.call("effect_nodes").size() == 4, "different targets at separate projected positions retain separate totals")
	other.queue_free()
	_check(labels[0].fixed_size and labels[0].font_size >= 48, "labels remain readable")
	var camera := target.get_viewport().get_camera_3d()
	_check(camera == null or labels[0].get("_right").is_equal_approx(camera.global_basis.x.normalized()), "arc follows the active camera's screen right")
	for amount in [0.0, -2.0, INF, NAN]:
		hit.damage = amount
		events.emit_signal("hit_landed", hit, target)
	_check(handler.call("effect_nodes").size() == 4, "zero, healing and invalid amounts do not render")
	hit.damage = 12.6
	hit.source = target
	events.emit_signal("hit_landed", hit, source)
	events.emit_signal("hit_landed", hit, target)
	_check(handler.call("effect_nodes").size() == 4, "enemy attacks cannot render player damage numbers")
	hit.source = source
	for i in 40:
		now[0] += 300
		events.emit_signal("hit_landed", hit, target)
	labels = handler.call("effect_nodes")
	_check(labels.size() == 32 and labels.back().text == "13", "bounded labels evict oldest and round actual damage")
	hit.damage = 50.0
	events.emit_signal("hit_landed", hit, target)
	labels.back().call("_process", 0.2)
	_check(labels.back().modulate.r > 0.95 and labels.back().modulate.g < 0.65 and labels.back().modulate.b < 0.25, "large merged total becomes orange")
	hit.damage = 100000.0
	events.emit_signal("hit_landed", hit, target)
	labels.back().call("_process", 0.2)
	_check(labels.back().scale.x <= 1.55, "large totals keep a capped readable size")
	target.queue_free()
	await process_frame
	_check(not handler.call("effect_nodes").is_empty(), "damage totals outlive their struck target even when their labels merge")
	director.clear_level()
	_check(handler.call("effect_nodes").is_empty(), "level clear removes numbers")
	arena.reset_scenario(&"common_chain")
	target = arena.enemies_root.get_child(0)
	director._on_executed(target)
	events.emit_signal("hit_landed", hit, target)
	_check(handler.call("effect_nodes").is_empty(), "execution suppression also applies to damage numbers")
	director.clear_level()
	var contact := HitContactContext.new()
	contact.has_world_point = true
	contact.world_point = Vector3(1, 2, 3)
	hit.contact_context = contact
	director.set_accessibility(true, 0.0)
	events.emit_signal("hit_landed", hit, target)
	labels = handler.call("effect_nodes")
	_check(labels.size() == 1, "zero flash strength retains numeric information")
	var number: Node3D = labels[0]
	var origin := number.global_position
	_check(origin.is_equal_approx(contact.world_point + Vector3.UP * float(handler.get("center_offset"))), "number starts at captured contact plus a readable offset")
	number.call("_process", 0.2)
	_check(number.global_position.x == origin.x and number.global_position.z == origin.z and number.scale.is_equal_approx(Vector3.ONE * number.get("base_scale")), "reduced motion removes lateral movement and pop")
	number.call("_process", 1.0)
	await process_frame
	_check(handler.call("effect_nodes").is_empty(), "expired numbers free themselves")
	events.emit_signal("hit_landed", hit, target)
	director.bind_world(arena)
	_check(handler.call("effect_nodes").is_empty(), "world rebind clears numbers")
	# A sustained stream must stay near its anchor and eventually roll over.
	hit.damage = 1.0
	for i in 16:
		events.emit_signal("hit_landed", hit, target)
		var live: Array = handler.call("effect_nodes")
		live.back().call("_process", 0.15)
		now[0] += 150
	labels = handler.call("effect_nodes")
	_check(labels.size() >= 2, "continuous hits eventually start a fresh total")
	for label in labels:
		_check(label.global_position.distance_to(label.get("_origin")) < 1.0, "refreshed numbers cannot drift indefinitely from their anchor")
	director.clear_level()
	for i in 135:
		var dummy := Node3D.new()
		arena.add_child(dummy)
		events.emit_signal("hit_landed", hit, dummy)
		dummy.queue_free()
	_check(handler.get("_target_counts").size() <= 128, "per-target history remains bounded")
	var detached: Node3D = handler.call("effect_nodes").back()
	director.queue_free()
	await process_frame
	await process_frame
	_check(not is_instance_valid(detached), "director teardown removes detached labels")
	arena.queue_free()
	await process_frame
	_finish()

func _finish() -> void:
	if failures.is_empty():
		print("damage_numbers_test: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
