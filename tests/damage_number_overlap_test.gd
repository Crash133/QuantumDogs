extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _run() -> void:
	var arena: Node3D = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.player.set_physics_process(false)
	var handler: Node = arena.feedback.damage_number_handler
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.global_position = Vector3(0, 2, 10)
	camera.current = true
	var target_a := Node3D.new()
	var target_b := Node3D.new()
	arena.add_child(target_a)
	arena.add_child(target_b)
	target_a.global_position = Vector3(0, 1, 0)
	target_b.global_position = Vector3(0, 1, -10)
	var hit := HitData.new()
	hit.source = arena.player
	hit.damage = 10.0
	var contact := HitContactContext.new()
	contact.has_world_point = true
	hit.contact_context = contact
	# Widely separated world points project to the exact same text center.
	contact.world_point = Vector3(0, 2, 0) - Vector3.UP * handler.center_offset
	handler.play(hit, target_a)
	contact.world_point = Vector3(0, 2, -10) - Vector3.UP * handler.center_offset
	handler.play(hit, target_b)
	await process_frame
	var labels: Array = handler.effect_nodes()
	check(labels.size() == 1, "overlapping numbers from different targets and depths merge")
	if labels.size() == 1:
		check(is_equal_approx(labels[0].total_damage, 20.0), "merged label preserves both damage amounts")
		check(is_equal_approx(labels[0].glass_fill_alpha(), 0.8), "colored glass fill uses 80 percent opacity")
		check(is_equal_approx(labels[0].outline_modulate.a, 1.0), "outline remains fully opaque")
	# Initially separate labels also merge when camera movement aligns them.
	handler.clear_level()
	contact.world_point = Vector3(-2, 2, 0)
	handler.play(hit, target_a)
	contact.world_point = Vector3(2, 2, 0)
	handler.play(hit, target_b)
	check(handler.effect_nodes().size() == 2, "separate screen positions keep separate labels")
	camera.global_position = Vector3(10, 2, 0)
	camera.look_at(Vector3(0, 2, 0))
	await process_frame
	await process_frame
	labels = handler.effect_nodes()
	check(labels.size() == 1, "existing labels merge when the camera makes them overlap")
	camera.global_position = Vector3(0, 2, 10)
	camera.look_at(Vector3(0, 2, 0))
	await process_frame
	check(handler.effect_nodes().size() == 1, "camera movement never splits a merged label")
	handler.clear_level()
	contact.world_point = Vector3(0, 2, 20)
	handler.play(hit, target_a)
	contact.world_point = Vector3(0, 2, -10)
	handler.play(hit, target_b)
	await process_frame
	check(handler.effect_nodes().size() == 2, "behind-camera labels cannot merge with visible labels")
	handler.clear_level()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	contact.world_point = Vector3(0, 2, 0)
	handler.play(hit, target_a)
	contact.world_point = Vector3(0, 2, -10)
	handler.play(hit, target_b)
	await process_frame
	labels = handler.effect_nodes()
	check(labels.size() == 1, "orthographic camera also merges overlapping damage from different depths")
	if labels.size() == 1:
		labels[0].call("_process", 0.6)
		check(labels[0].glass_fill_alpha() < 0.8 and labels[0].outline_modulate.a == 1.0, "glass fill fades while outline stays opaque")
	# Merging live labels inherits remaining life, rather than starting over.
	handler.clear_level()
	handler.set_process(false)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	contact.world_point = Vector3(-2, 2, 0)
	handler.play(hit, target_a)
	contact.world_point = Vector3(2, 2, 0)
	handler.play(hit, target_b)
	await process_frame
	labels = handler.effect_nodes()
	if labels.size() == 2:
		for label in labels:
			label.set_process(false)
			label.set("_age", 0.0)
		labels[0].call("_process", 0.35)
		labels[1].call("_process", 0.1)
		# Keep anchors aligned while retaining their different ages.
		labels[1].global_position = labels[0].global_position
		handler.call("_process", 0.0)
		labels = handler.effect_nodes()
		check(labels.size() == 1, "aged labels merge into one total")
		if labels.size() == 1:
			check(is_equal_approx(labels[0].get("_age"), 0.1), "merged number inherits youngest elapsed lifetime")
			labels[0].call("_process", 0.65)
			check(not labels[0].is_queued_for_deletion(), "merged number retains youngest remaining readability time")
			labels[0].call("_process", 0.06)
			check(labels[0].is_queued_for_deletion(), "merging existing numbers does not restart a full lifetime")
	else:
		check(false, "lifetime test starts with two separate labels")
	arena.queue_free()
	await process_frame
	if failures.is_empty():
		print("damage_number_overlap_test: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
