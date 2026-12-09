extends SceneTree

var failures := PackedStringArray()

class Target extends Node3D:
	var health := 1000.0
	func take_hit(hit: HitData) -> void:
		health -= hit.damage
		hit.reaction_outcome = &"flinch"
	func get_combat_center() -> Vector3:
		return global_position + Vector3.UP

func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var director := FeedbackDirector.new()
	director.catalog = load("res://Resources/GameFeel/catalog.tres")
	director.time_handler = FeedbackTimeHandler.new()
	var time_msec := [1000]
	director.time_handler.clock = func() -> int: return time_msec[0]
	director.add_child(director.time_handler)
	director.vfx_handler = FeedbackVfxHandler.new()
	director.add_child(director.vfx_handler)
	world.add_child(director)
	director.target_handler.clock = func() -> int: return time_msec[0]
	director.bind_world(world)
	var source := Node3D.new()
	world.add_child(source)
	# Exercise the real adapter/snapshot boundary: attack_id is a dedupe id,
	# not the move name, and lingering proxies must retain their original move.
	var controller := CombatController.new()
	controller.combo.set_weapon(load("res://Assets/Weapons/greatsword.tres"))
	controller.combo.current_node = controller.combo.weapon.graph.get_node(&"Slam Ground")
	var adapter := CombatHitAdapter.new()
	var manager := HitManagerNode.new()
	adapter.controller = controller
	adapter.combatant = source
	adapter.manager = manager
	var proxy := HitboxProxy.new()
	adapter._configure_spec(proxy, controller.combo.current_node.hit_specs[0])
	var captured := manager.snapshot_contact(proxy, null)
	_check(captured.get("move_id") == &"Slam Ground", "native snapshot retains the authored move name independently of the burst id")
	controller.combo.current_node = controller.combo.weapon.graph.get_node(&"Earthquake")
	_check(manager.snapshot_contact(proxy, null).get("move_id") == &"Slam Ground", "retired hitboxes cannot inherit a later combo move")
	proxy.free()
	adapter.free()
	manager.free()
	controller.free()
	var target := Target.new()
	world.add_child(target)
	target.position = Vector3(2, 0, 0)
	var visual := Node3D.new()
	visual.name = "RoleVisual"
	target.add_child(visual)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	visual.add_child(mesh)
	var previous_overlay := StandardMaterial3D.new()
	mesh.material_overlay = previous_overlay
	for fixture in [["mantis_blades", "Left Sweep", "routine_hit", &"cut"], ["saber", "Storm@Pass", "finisher", &"circle"], ["rocket_lance", "Stoke", "heavy_hit", &"drill"], ["greatsword", "Slam", "heavy_hit", &"slam"], ["mantis_blades", "Uppercut", "routine_hit", &"rise"], ["rocket_lance", "Lunge", "routine_hit", &"thrust"]]:
		director.clear_level()
		var hit := _hit(fixture[0], fixture[1], fixture[2], source)
		director._on_hit_landed(hit, target)
		_check(is_equal_approx(Engine.time_scale, 1.0), "%s/%s must keep the combo clock flowing" % [fixture[0], fixture[1]])
		_check(mesh.material_overlay != previous_overlay, "confirmed hit flashes the target")
		_check(target.position == Vector3(2, 0, 0), "visual recoil never moves the collision body")
		var positions := director.vfx_handler.effect_positions()
		_check(not positions.is_empty() and positions.back().is_equal_approx(Vector3(1.5, 1, 0)), "impact uses captured contact instead of actor origin")
		var effects := director.vfx_handler.effect_nodes()
		_check(not effects.is_empty() and effects.back().get("motif") == fixture[3], "contact renders the move's specialized motif")
	director.clear_level()
	_check(mesh.material_overlay == previous_overlay and visual.position.is_zero_approx(), "level clear restores overlay and visual position")
	var slam := _hit("greatsword", "Slam Ground", "heavy_hit", source)
	director._on_hit_landed(slam, target)
	_check(is_equal_approx(Engine.time_scale, 0.85), "Slam Ground has a soft dip, never a freeze")
	var stop_end: int = director.time_handler.get("_end_msec")
	director._on_hit_landed(slam, target)
	_check(director.time_handler.get("_end_msec") == stop_end, "a crowd contact cannot extend the same swing's dip")
	time_msec[0] = 1036
	director.time_handler._process_body(0.0)
	_check(is_equal_approx(Engine.time_scale, 1.0), "soft dip releases on real time")
	time_msec[0] = 1400
	director._on_hit_landed(slam, target)
	_check(is_equal_approx(Engine.time_scale, 1.0), "lingering contacts cannot restart a swing's dip after the time handler dedupe window")
	director.clear_level()
	var resisted := _hit("greatsword", "Slam Ground", "heavy_hit", source)
	resisted.reaction_outcome = &"resisted"
	director._on_hit_landed(resisted, target)
	_check(is_equal_approx(Engine.time_scale, 1.0) and mesh.material_overlay == previous_overlay, "closed armor receives no successful-hit flourish")
	director.clear_level()
	director.set_accessibility(true, 0.0)
	director._on_hit_landed(_hit("saber", "Swipe 1", "routine_hit", source), target)
	_check(mesh.material_overlay == previous_overlay and visual.position.is_zero_approx(), "accessibility disables flash and recoil")
	director.set_accessibility(false, 1.0)
	director.clear_level()
	director._on_hit_landed(_hit("mantis_blades", "Lunge", "routine_hit", source), target)
	director._on_hit_landed(_hit("mantis_blades", "X-Cut", "routine_hit", source), target)
	time_msec[0] += 300
	director.target_handler._process(0.0)
	_check(mesh.material_overlay == previous_overlay and visual.position.is_zero_approx(), "rapid hits settle without accumulating offsets or losing the original overlay")
	director._on_hit_landed(_hit("saber", "Up Slash", "heavy_hit", source), target)
	target.queue_free()
	await process_frame
	director.clear_level()
	world.queue_free()
	await process_frame
	if failures.is_empty():
		print("weapon_impact_feedback_test: PASS")
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _hit(weapon: String, move: String, cue: String, source: Node3D) -> HitData:
	var hit := HitData.new()
	hit.source = source
	hit.weapon_id = StringName(weapon)
	hit.feedback_cue_id = StringName(cue)
	hit.feedback_burst_id = StringName("swing:%s:%s" % [weapon, move])
	hit.reaction_outcome = &"flinch"
	hit.contact_context = HitContactContext.new()
	hit.contact_context.melee = true
	hit.contact_context.attack_id = hit.feedback_burst_id
	hit.contact_context.set("move_id", StringName(move))
	hit.contact_context.has_world_point = true
	hit.contact_context.world_point = Vector3(1.5, 1, 0)
	return hit
