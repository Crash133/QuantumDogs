extends SceneTree

class LiveTarget:
	extends RefCounted
	func take_hit(_hit: HitData) -> void:
		pass
	func is_alive() -> bool:
		return true

class CreditRun:
	extends RunController
	var mask := 0
	var next_error: Error = ERR_CANT_CREATE
	func get_tutorial_objectives() -> int:
		return mask
	func credit_tutorial_objective(_attempt_id: int, objective: int) -> Error:
		if next_error == OK:
			mask |= objective
		return next_error

class TutorialTarget:
	extends Enemy
	var live := true
	func _init() -> void:
		var health := HealthComponent.new()
		health.name = "HealthComponent"
		add_child(health)
	func _ready() -> void:
		_health.died.connect(func(_amount: float) -> void: fall_out())
	func _physics_process(_delta: float) -> void:
		pass
	func is_alive() -> bool:
		return live and is_inside_tree() and not is_queued_for_deletion()
	func despawn() -> void:
		if not live: return
		live = false
		despawned.emit(self)
		queue_free()
	func fall_out() -> void:
		live = false
		defeated.emit(self)
		queue_free()

class TutorialAnchor:
	extends Node3D
	var tags: Array[StringName] = [&"ground"]
	var capacity := 2

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var hit := HitData.new()
	check(hit.get("melee_action") == &"", "HitData exposes an empty admitted melee action by default")
	var proxy := HitboxProxy.new()
	check(proxy.get("melee_action") == &"", "hitbox proxy carries an empty admitted melee action by default")
	check(FirstEncounterAttempt.objective_for_melee_action(&"light") == RunProgressionState.Objective.LIGHT, "light edge maps to the light objective")
	check(FirstEncounterAttempt.objective_for_melee_action(&"heavy") == RunProgressionState.Objective.HEAVY, "heavy edge maps to the heavy objective")
	check(FirstEncounterAttempt.objective_for_melee_action(&"unknown") == 0, "unknown edge cannot earn a melee objective")
	var spec := HitSpec.new()
	var landed := HitResolver.new().resolve_contact(spec, 1.0, null, LiveTarget.new(), null, &"saber", null, &"", null, &"heavy")
	check(landed != null and landed.melee_action == &"heavy", "resolver preserves the admitted edge action on landed HitData")
	var node := ComboNode.new()
	node.id = &"shared_move"
	node.duration_ticks = 12
	var light_edge := ComboEdge.new()
	light_edge.input = &"light"
	light_edge.target = node.id
	var heavy_edge := ComboEdge.new()
	heavy_edge.input = &"heavy"
	heavy_edge.target = node.id
	var graph := ComboGraph.new()
	graph.nodes = [node]
	graph.rest_edges = [light_edge, heavy_edge]
	var weapon := WeaponData.new()
	weapon.id = &"saber"
	weapon.graph = graph
	for action: StringName in [&"light", &"heavy"]:
		var combo := ComboRunner.new()
		combo.set_weapon(weapon)
		check(combo.press(action) and combo.current_node == node and combo.admitted_input == action, "%s admitted edge survives a shared destination node" % action)
	var owner := CreditRun.new()
	var context := StageContext.new()
	context.phase = RunProgressionState.Phase.TUTORIAL_1
	var attempt := FirstEncounterAttempt.new()
	attempt.run = owner
	attempt.context = context
	attempt.attempt_id = 9
	attempt._try_credit(RunProgressionState.Objective.LIGHT)
	check(owner.mask == 0 and attempt._objective_pending(RunProgressionState.Objective.LIGHT), "failed durable credit leaves the objective available")
	owner.next_error = OK
	attempt._try_credit(RunProgressionState.Objective.LIGHT)
	check(owner.mask == RunProgressionState.Objective.LIGHT and not attempt._objective_pending(RunProgressionState.Objective.LIGHT), "objective becomes complete only after durable credit succeeds")
	context.phase = RunProgressionState.Phase.TUTORIAL_2
	owner.mask = RunProgressionState.LESSON_1_MASK
	if attempt.has_method("required_role_ids"):
		var needed: Array = attempt.call("required_role_ids")
		check(needed.has(&"drone") and needed.has(&"common"), "T2 exposes revolver and execution targets concurrently")
		owner.mask |= RunProgressionState.Objective.EXECUTION
		check(attempt.call("required_role_ids") == [&"drone"], "execution before shooting leaves the revolver target available")
		owner.mask &= ~RunProgressionState.Objective.EXECUTION
		owner.mask |= RunProgressionState.Objective.REVOLVER
		check(attempt.call("required_role_ids") == [&"common"], "shooting before execution leaves the common target available")
	else:
		check(false, "T2 exposes revolver and execution targets concurrently")
	if attempt.has_method("missing_role_ids"):
		context.phase = RunProgressionState.Phase.TUTORIAL_1
		owner.mask = 0
		var renewable := true
		for _death in range(13):
			renewable = renewable and attempt.call("missing_role_ids") == [&"common"]
			attempt._targets.clear()
			attempt.set("_replacement_queued_roles", {})
		check(renewable, "premature kills beyond twelve retain a renewable target opportunity")
		context.phase = RunProgressionState.Phase.TUTORIAL_2
		owner.mask = RunProgressionState.LESSON_1_MASK
		attempt._targets[&"common"] = null
		var queued: Dictionary = attempt.get("_replacement_queued_roles")
		queued[&"drone"] = true
		attempt.set("_replacement_queued_roles", queued)
		check(attempt.call("missing_role_ids").is_empty(), "one target and one queued replacement per role prevent excess concurrent spawns")
	else:
		check(false, "premature kills beyond twelve retain a renewable target opportunity")
	attempt.dispose()
	attempt.free()
	owner.free()
	proxy.free()
	await _check_manifest_and_owned_recovery()
	if failures == 0:
		print("PASS: first encounter provenance")
	quit(failures)

func _check_manifest_and_owned_recovery() -> void:
	var owner := CreditRun.new()
	var director := EncounterDirector.new()
	var anchor := TutorialAnchor.new()
	root.add_child(anchor)
	root.add_child(director)
	director.set_physics_process(false)
	director.catalog = EnemyCatalog.new()
	director.spawn_factory = func(_definition: EnemyDefinition) -> Enemy: return TutorialTarget.new()
	var anchors: Array[Node3D] = [anchor]
	var roster := EncounterDefinition.new()
	var entry := EncounterEntry.new()
	entry.enemy_id = &"common"
	entry.count = 1
	entry.spawn_tags = [&"ground"]
	roster.entries.append(entry)
	check(director.start_encounter(roster, anchors, 1, {}, 1, 1), "fixture starts a pending common manifest")
	var stage := StageContext.new()
	stage.phase = RunProgressionState.Phase.TUTORIAL_1
	var attempt := FirstEncounterAttempt.new()
	root.add_child(attempt)
	attempt.setup(owner, null, director, stage, 10)
	attempt.set_process(false)
	check(attempt._replacement_queued_roles.is_empty(), "startup pending common suppresses a replacement queue")
	await process_frame
	check(attempt._targets.is_empty() and director.get_child_count() == 0, "startup waits for the manifest instead of spawning an extra common")
	director.step_physics()
	check(attempt._targets.size() == 1 and director.active_enemies().size() == 1 and director.get_child_count() == 1, "manifest common becomes the single credited target")
	attempt.dispose()
	await process_frame
	attempt.free()
	director.cancel_encounter()
	# Cancellation removes a manifest that had been reserving the common role.
	check(director.start_encounter(roster, anchors, 2, {}, 1, 1), "fixture restarts a pending common manifest")
	attempt = FirstEncounterAttempt.new()
	root.add_child(attempt)
	attempt.setup(owner, null, director, stage, 11)
	attempt.set_process(false)
	director.cancel_encounter()
	attempt._process(0.1)
	await process_frame
	check(attempt._targets.size() == 1, "removed pending manifest renews an independently owned target")
	if attempt.has_method("active_targets"):
		var owned: Array[Enemy] = attempt.call("active_targets")
		check(owned.size() == 1 and director.active_enemies().is_empty(), "active_targets exposes a replacement absent from director tracking")
		if owned.size() == 1:
			var fallen: TutorialTarget = owned[0]
			fallen.global_position.y = -100.0
			check(attempt.call("active_targets").has(fallen), "fallen live tutorial target remains visible to the run fall sweep")
			fallen._health.reduce_health(fallen._health.get_health())
			check(attempt.call("active_targets").is_empty(), "active_targets excludes a defeated target before deferred retirement")
			await process_frame
			check(attempt.call("active_targets").size() == 1, "external fall retirement renews the tutorial opportunity")
			var renews_after_kills := true
			for _kill in range(13):
				var targets: Array[Enemy] = attempt.call("active_targets")
				if targets.size() != 1:
					renews_after_kills = false
					break
				var target: TutorialTarget = targets[0]
				target.fall_out()
				await process_frame
				renews_after_kills = renews_after_kills and attempt.call("active_targets").size() == 1
			check(renews_after_kills, "thirteen actual premature kills renew exactly one owned target each")
	else:
		check(false, "active_targets exposes a replacement absent from director tracking")
	attempt.dispose()
	attempt._process(0.1)
	await process_frame
	check(attempt._targets.is_empty() and attempt._replacement_queued_roles.is_empty(), "disposed pending recovery cannot respawn targets")
	attempt.free()
	# A failed/stopped director may retain pending IDs, but cannot deliver them.
	check(director.start_encounter(roster, anchors, 3, {}, 1, 1), "fixture starts a manifest before director stop")
	attempt = FirstEncounterAttempt.new()
	root.add_child(attempt)
	attempt.setup(owner, null, director, stage, 12)
	attempt.set_process(false)
	director.set("_running", false)
	attempt._process(0.1)
	await process_frame
	check(attempt.call("active_targets").size() == 1, "stopped director pending IDs do not permanently reserve the role")
	attempt.dispose()
	await process_frame
	check(attempt.call("active_targets").is_empty(), "disposed attempt publishes no active tutorial targets")
	attempt.free()
	director.free()
	anchor.free()
	owner.free()

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)
