extends SceneTree

var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check_fill(display: Node, fill: float, trail: float, context: String) -> void:
	var mat: ShaderMaterial = display.get_node("MeshInstance3D").get_active_material(0)
	for parameter in [["height", fill], ["damage_height", trail]]:
		var actual = mat.get_shader_parameter(parameter[0])
		if actual == null or not is_finite(float(actual)) or not is_equal_approx(float(actual), parameter[1]):
			failures.append("%s %s expected %s, got %s" % [context, parameter[0], parameter[1], actual])

func _run() -> void:
	var arena = load("res://Scenes/CombatTesting.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.reset_scenario(&"crowd_sweep")
	var enemy = arena.enemies_root.get_child(0)
	var health: HealthComponent = enemy.get_node("HealthComponent")
	var display = enemy.get_node("HealthDisplay")
	var other = arena.enemies_root.get_child(1).get_node("HealthDisplay")
	display.set_process(false)
	other.set_process(false)
	if health.max_health != 5000.0:
		failures.append("real arena target must have 5000 health")
	display._process_body(0.0)
	check_fill(display, 1.0, 1.0, "fresh setup")
	var mat: ShaderMaterial = display.get_node("MeshInstance3D").get_active_material(0)
	var other_mat: ShaderMaterial = other.get_node("MeshInstance3D").get_active_material(0)
	if mat == other_mat:
		failures.append("enemy materials must be isolated")
	if mat.get_shader_parameter("alp") != 0.0:
		failures.append("fresh setup stays hidden, alpha=%s idle=%s" % [mat.get_shader_parameter("alp"), display.idle_time])
	health.reduce_health(1000.0)
	display._process_body(0.075)
	check_fill(display, 0.9, 1.0, "half fill")
	if mat.get_shader_parameter("alp") != 1.0:
		failures.append("damage reveals bar")
	display._process_body(0.275)
	check_fill(display, 0.8, 1.0, "hold ends")
	display._process_body(0.15)
	check_fill(display, 0.8, 0.9, "half trail drain")
	health.reduce_health(1000.0)
	check_fill(display, 0.8, 0.9, "second hit does not snap trail upward")
	display._process_body(0.35)
	check_fill(display, 0.6, 0.9, "second hit restarts hold")
	display._process_body(0.15)
	check_fill(display, 0.6, 0.75, "second trail drain")
	health.heal_health(1000.0)
	display._process_body(0.075)
	check_fill(display, 0.7, 0.7, "healing clears stale white chunk")
	display._process_body(0.075)
	check_fill(display, 0.8, 0.8, "healing reaches health")
	check_fill(other, 1.0, 1.0, "other enemy is unchanged")
	display._process_body(10.1)
	if mat.get_shader_parameter("alp") != 0.0:
		failures.append("idle bar hides after ten seconds")
	# Enemy queues its body for deletion on lethal damage; feedback must not
	# extend that lifetime, but the died-only signal still updates its bar.
	health.reduce_health(health.get_health())
	display._process_body(0.075)
	check_fill(display, 0.4, 0.8, "lethal died signal targets zero")
	if not enemy.is_queued_for_deletion():
		failures.append("lethal feedback must preserve immediate enemy queue_free")
	# Authored signals can arrive before the display enters the tree.
	var early_enemy = load("res://Scenes/Components/EnemyBase.tscn").instantiate()
	var early = early_enemy.get_node("HealthDisplay").duplicate()
	early_enemy.free()
	early._on_health_component_health_changed(-1000.0, 4000.0, 0.8)
	root.add_child(early)
	early.set_process(false)
	early._process_body(0.15)
	check_fill(early, 0.8, 1.0, "pre-ready damage is retained")
	early._on_health_component_health_changed(-1.0, 0.0, NAN)
	early._process_body(1.0)
	check_fill(early, 0.8, 0.8, "invalid percentages leave finite fill")
	early._on_health_component_health_changed(1.0, 6000.0, 1.2)
	early._process_body(0.15)
	check_fill(early, 1.0, 1.0, "overheal is clamped")
	early._on_health_component_health_changed(-6000.0, -1.0, -0.1)
	early._process_body(1.0)
	check_fill(early, 0.0, 0.0, "overdamage is clamped")
	early.queue_free()
	arena.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("enemy_health_depletion_test: PASS")
	quit(0 if failures.is_empty() else 1)
