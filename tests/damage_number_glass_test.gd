extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position.z = 5.0
	camera.current = true
	var number = load("res://Scripts/Presentation/damage_number.gd").new()
	world.add_child(number)
	number.configure(10.0, Vector3.ZERO, Vector3.RIGHT, 1.0, 0.8, 0.0, 0.0, true, 48, 0.0018)
	await process_frame
	await process_frame
	var failures: Array[String] = []
	if not number.has_method("glass_fill_alpha"):
		failures.append("damage number needs a separate clear-glass fill instead of flat text alpha")
	else:
		if not is_equal_approx(number.glass_fill_alpha(), 0.8) or number.modulate.a != 0.0 or number.outline_modulate.a != 1.0:
			failures.append("colored glass uses 80 percent opacity while outline stays fully opaque")
		var mesh: MeshInstance3D = number.get("_glass_mesh")
		if mesh == null or mesh.mesh == null or not mesh.global_transform.origin.is_finite():
			failures.append("glass glyph volume must be camera-facing and valid")
		number.merge_damage(40.0, 1000)
		number._process(0.1)
		await process_frame
		if number.get("_mask_label").text != "50":
			failures.append("merged total must update its glass glyph mask")
	world.queue_free()
	await process_frame
	if failures.is_empty():
		print("damage_number_glass_test: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
