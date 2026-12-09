extends SceneTree

class CountingHandler:
	extends "res://Scripts/GameFeel/feedback_damage_number_handler.gd"
	var rectangle_calls := 0
	var rectangle_overrides: Dictionary = {}
	var growth_survivor_id := 0
	var grown_rectangle := Rect2()

	func _screen_rect(number: Label3D, camera: Camera3D) -> Rect2:
		rectangle_calls += 1
		var instance_id: int = number.get_instance_id()
		if instance_id == growth_survivor_id and float(number.get("total_damage")) >= 20.0:
			return grown_rectangle
		if rectangle_overrides.has(instance_id):
			return rectangle_overrides[instance_id]
		return super._screen_rect(number, camera)

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _make_fixture_label(arena: Node3D, amount: float, at: Vector3) -> Label3D:
	var number_script: Script = load("res://Scripts/Presentation/damage_number.gd")
	var label: Label3D = number_script.new()
	arena.add_child(label)
	label.call("configure", amount, at, Vector3.RIGHT, 1.0, 0.8, 0.0, 0.0, true, 48, 0.0018)
	label.set("target_id", 77)
	label.set_process(false)
	label.set_physics_process(false)
	return label

func _run() -> void:
	var arena: Node3D = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.player.set_physics_process(false)
	var original: Node = arena.feedback.damage_number_handler
	original.set_process(false)
	original.clear_level()
	var handler := CountingHandler.new()
	arena.add_child(handler)
	handler.bind(arena)
	handler.set_process(false)
	handler.merge_distance = 0.0
	handler.rise = 0.0
	handler.lateral_arc = 0.0
	handler.set("_reduced_motion", true)
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.position = Vector3(0.0, 0.0, 30.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 40.0
	camera.current = true
	var hit := HitData.new()
	hit.source = arena.player
	hit.damage = 10.0
	var contact := HitContactContext.new()
	contact.has_world_point = true
	hit.contact_context = contact
	var positions: Array[Vector3] = []
	for row in 4:
		for column in 8:
			positions.append(Vector3(-14.0 + column * 4.0, -6.0 + row * 4.0, 0.0))
	for index in positions.size():
		var target := Node3D.new()
		arena.add_child(target)
		contact.world_point = positions[index]
		_check(handler.play(hit, target), "configured label %d spawns" % index)
	await process_frame
	var labels: Array[Node3D] = handler.effect_nodes()
	_check(labels.size() == 32, "fixture contains 32 live configured labels")
	for label in labels:
		label.set_process(false)
		label.set_physics_process(false)
		label.target_id = 77
	var rectangles: Array[Rect2] = []
	for label in labels:
		var rect: Rect2 = handler._screen_rect(label, camera)
		rectangles.append(rect)
		_check(rect.has_area(), "configured labels have nonempty screen rectangles")
	for i in rectangles.size():
		for j in range(i + 1, rectangles.size()):
			_check(not rectangles[i].intersects(rectangles[j]), "fixture rectangles are pairwise disjoint (%d, %d)" % [i, j])
	handler.rectangle_calls = 0
	handler._merge_screen_overlaps()
	_check(handler.rectangle_calls <= 32, "one uninterrupted scan calculates at most one rectangle per label (got %d)" % handler.rectangle_calls)
	_check(handler.effect_nodes().size() == 32, "non-overlapping fixture remains unmerged")
	# Keep both calls synchronous in the same frame. Geometry changes between calls
	# must not see rectangles retained by the earlier invocation.
	labels[1].global_position = labels[0].global_position
	handler._merge_screen_overlaps()
	_check(handler.effect_nodes().size() == 31, "first synchronous pass merges newly overlapping labels")
	_check(handler.effect_nodes()[0] == labels[0], "oldest candidate keeps its identity after a merge")
	labels[3].global_position = labels[2].global_position
	handler._merge_screen_overlaps()
	_check(handler.effect_nodes().size() == 30, "second same-frame pass uses fresh rectangles for the same target")
	# Finite inputs whose sum overflows are a refused merge. Both candidates and
	# their totals must remain available after the scan.
	handler.clear_level()
	var number_script: Script = load("res://Scripts/Presentation/damage_number.gd")
	var overflow_a: Label3D = number_script.new()
	var overflow_b: Label3D = number_script.new()
	arena.add_child(overflow_a)
	arena.add_child(overflow_b)
	for overflow_label in [overflow_a, overflow_b]:
		overflow_label.configure(10.0, Vector3.ZERO, Vector3.RIGHT, 1.0, 0.8, 0.0, 0.0, true, 48, 0.0018)
		overflow_label.set("total_damage", 1.0e308)
		overflow_label.set_process(false)
		overflow_label.set_physics_process(false)
		overflow_label.set("target_id", 77)
	handler._numbers = [overflow_a, overflow_b]
	await process_frame
	handler.rectangle_calls = 0
	handler._merge_screen_overlaps()
	_check(handler.effect_nodes().size() == 2, "overflow refusal keeps both labels alive")
	_check(overflow_a.get("total_damage") == 1.0e308 and overflow_b.get("total_damage") == 1.0e308, "overflow refusal preserves both finite totals")
	_check(handler.rectangle_calls <= 2, "refused merge retains cached candidate rectangles")
	# Deterministic rectangles isolate the scan's restart and index-removal cases;
	# real geometry behavior remains exercised by damage_number_overlap_test.gd.
	handler.clear_level()
	handler.rectangle_overrides.clear()
	handler.growth_survivor_id = 0
	var chain_a := _make_fixture_label(arena, 10.0, Vector3.ZERO)
	var chain_b := _make_fixture_label(arena, 10.0, Vector3(1.0, 0.0, 0.0))
	var chain_c := _make_fixture_label(arena, 10.0, Vector3(2.0, 0.0, 0.0))
	chain_a.set("_age", 0.3)
	chain_a.set("lifetime", 0.8)
	chain_b.set("_age", 0.2)
	chain_b.set("lifetime", 0.7)
	chain_c.set("_age", 0.1)
	chain_c.set("lifetime", 0.6)
	var a_id: int = chain_a.get_instance_id()
	var b_id: int = chain_b.get_instance_id()
	var c_id: int = chain_c.get_instance_id()
	handler._numbers = [chain_a, chain_b, chain_c]
	handler.rectangle_overrides[a_id] = Rect2(0.0, 0.0, 1.0, 1.0)
	handler.rectangle_overrides[b_id] = Rect2(0.5, 0.0, 1.0, 1.0)
	handler.rectangle_overrides[c_id] = Rect2(2.0, 0.0, 1.0, 1.0)
	handler.growth_survivor_id = a_id
	handler.grown_rectangle = Rect2(0.0, 0.0, 3.0, 1.0)
	_check(handler.rectangle_overrides[a_id].intersects(handler.rectangle_overrides[b_id]), "chain precondition: A and B overlap")
	_check(not handler.rectangle_overrides[a_id].intersects(handler.rectangle_overrides[c_id]) and not handler.rectangle_overrides[b_id].intersects(handler.rectangle_overrides[c_id]), "chain precondition: C is initially separate")
	_check(handler.grown_rectangle.intersects(handler.rectangle_overrides[c_id]), "chain precondition: enlarged A intersects C")
	handler._merge_screen_overlaps()
	_check(handler.effect_nodes().size() == 1 and handler.effect_nodes()[0] == chain_a, "restarted scan merges C after A grows")
	_check(is_equal_approx(float(chain_a.get("total_damage")), 30.0), "growth chain preserves all accumulated damage")
	_check(chain_a.global_position.is_equal_approx(Vector3.ZERO), "growth chain keeps the oldest label anchor")
	_check(is_equal_approx(float(chain_a.get("_age")), 0.1) and is_equal_approx(float(chain_a.get("lifetime")), 0.6), "growth chain keeps the youngest remaining lifetime")
	# A scans and caches all four first. Removing C from the middle must not make
	# D's prior slot rectangle appear to belong to D after the array shifts.
	handler.clear_level()
	handler.rectangle_overrides.clear()
	handler.growth_survivor_id = 0
	var separate_a := _make_fixture_label(arena, 10.0, Vector3.ZERO)
	var middle_b := _make_fixture_label(arena, 10.0, Vector3(10.0, 0.0, 0.0))
	var middle_c := _make_fixture_label(arena, 20.0, Vector3(11.0, 0.0, 0.0))
	var separate_d := _make_fixture_label(arena, 10.0, Vector3(30.0, 0.0, 0.0))
	handler._numbers = [separate_a, middle_b, middle_c, separate_d]
	handler.rectangle_overrides[separate_a.get_instance_id()] = Rect2(0.0, 0.0, 1.0, 1.0)
	handler.rectangle_overrides[middle_b.get_instance_id()] = Rect2(10.0, 0.0, 1.0, 1.0)
	handler.rectangle_overrides[middle_c.get_instance_id()] = Rect2(10.5, 0.0, 1.0, 1.0)
	handler.rectangle_overrides[separate_d.get_instance_id()] = Rect2(30.0, 0.0, 1.0, 1.0)
	handler.rectangle_calls = 0
	handler._merge_screen_overlaps()
	var shifted_labels: Array[Node3D] = handler.effect_nodes()
	_check(shifted_labels.size() == 3 and shifted_labels[0] == separate_a and shifted_labels[1] == middle_b and shifted_labels[2] == separate_d, "middle removal keeps A, B survivor, and shifted D identities")
	_check(is_equal_approx(float(middle_b.get("total_damage")), 30.0), "B retains B+C total after C is removed")
	_check(handler.rectangle_calls <= 5, "middle removal uses at most N+M rectangles")
	arena.queue_free()
	await process_frame
	if failures.is_empty():
		print("damage_number_overlap_cache_test: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
