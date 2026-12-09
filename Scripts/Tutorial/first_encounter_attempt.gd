class_name FirstEncounterAttempt
extends Node

const EXECUTION_REFRESH_SECONDS := 0.35

var run: RunController
var player: Player
var director: EncounterDirector
var context: StageContext
var attempt_id := 0
var _events: Node
## One current target per required enemy role. T2 can hold one drone and one common.
var _targets: Dictionary = {}
var _replacement_queued_roles: Dictionary = {}
var _waiting_manifest_roles: Array[StringName] = []
var _windup_target_id := 0
var _execution_target: Enemy
var _disposed := false

func setup(new_run: RunController, new_player: Player, new_director: EncounterDirector, new_context: StageContext, new_attempt_id: int) -> void:
	run = new_run
	player = new_player
	director = new_director
	context = new_context
	attempt_id = new_attempt_id
	_events = get_node_or_null("/root/CombatEvents")
	if director != null and not director.enemy_spawned.is_connected(_on_enemy_spawned):
		director.enemy_spawned.connect(_on_enemy_spawned)
	if _events != null:
		_events.hit_landed.connect(_on_hit_landed)
		_events.executed.connect(_on_executed)
		_events.dash_used.connect(_on_dash_used)
	if director != null:
		for enemy: Enemy in director.active_enemies():
			_on_enemy_spawned(enemy)
	_ensure_opportunity()

func dispose() -> void:
	if _disposed:
		return
	_disposed = true
	if director != null and is_instance_valid(director) and director.enemy_spawned.is_connected(_on_enemy_spawned):
		director.enemy_spawned.disconnect(_on_enemy_spawned)
	if _events != null and is_instance_valid(_events):
		if _events.hit_landed.is_connected(_on_hit_landed): _events.hit_landed.disconnect(_on_hit_landed)
		if _events.executed.is_connected(_on_executed): _events.executed.disconnect(_on_executed)
		if _events.dash_used.is_connected(_on_dash_used): _events.dash_used.disconnect(_on_dash_used)
	for enemy: Enemy in _targets.values():
		if is_instance_valid(enemy): enemy.despawn()
	_targets.clear()
	_replacement_queued_roles.clear()
	_waiting_manifest_roles.clear()
	_execution_target = null
	_windup_target_id = 0

func _process(_delta: float) -> void:
	if _disposed:
		return
	if not _waiting_manifest_roles.is_empty():
		var pending_roles := _pending_manifest_roles()
		for role_id in _waiting_manifest_roles:
			if not pending_roles.has(role_id):
				_ensure_opportunity()
				break
	if is_instance_valid(_execution_target) and _execution_target.is_alive() and not _execution_target.is_executable():
		_execution_refresh_left -= _delta
		if _execution_refresh_left <= 0.0:
			_execution_refresh_left = EXECUTION_REFRESH_SECONDS
			_force_execution_window(_execution_target)

var _execution_refresh_left := 0.0

static func objective_for_melee_action(action: StringName) -> int:
	match action:
		&"light": return RunProgressionState.Objective.LIGHT
		&"heavy": return RunProgressionState.Objective.HEAVY
		_: return 0

func required_role_ids() -> Array[StringName]:
	var required: Array[StringName] = []
	if run == null:
		return required
	var objectives := run.get_tutorial_objectives()
	if _phase() == RunProgressionState.Phase.TUTORIAL_1:
		if (objectives & RunProgressionState.LESSON_1_MASK) != RunProgressionState.LESSON_1_MASK:
			required.append(&"common")
	elif _phase() == RunProgressionState.Phase.TUTORIAL_2:
		if (objectives & RunProgressionState.Objective.REVOLVER) == 0:
			required.append(&"drone")
		if (objectives & RunProgressionState.Objective.EXECUTION) == 0:
			required.append(&"common")
	return required

func missing_role_ids() -> Array[StringName]:
	var missing: Array[StringName] = []
	var pending_roles := _pending_manifest_roles()
	for role_id in required_role_ids():
		if not _targets.has(role_id) and not _replacement_queued_roles.has(role_id) and not pending_roles.has(role_id):
			missing.append(role_id)
	return missing

## Includes owned replacements, which are outside the director's manifest.
## RunController uses this snapshot for its fallen-enemy sweep.
func active_targets() -> Array[Enemy]:
	var targets: Array[Enemy] = []
	if _disposed:
		return targets
	for enemy: Enemy in _targets.values():
		if is_instance_valid(enemy) and enemy.is_alive():
			targets.append(enemy)
	return targets

func _pending_manifest_roles() -> Array[StringName]:
	var roles: Array[StringName] = []
	if not is_instance_valid(director) or not bool(director.get("_running")):
		return roles
	for enemy_id in director.pending_ids():
		var definition := director.catalog.get_definition(enemy_id) if director.catalog != null else null
		var role_id: StringName = definition.role if definition != null else enemy_id
		if not roles.has(role_id): roles.append(role_id)
	return roles

func _on_enemy_spawned(enemy: Enemy) -> void:
	if _disposed or not is_instance_valid(enemy) or enemy.elite or not _enemy_role_needed(enemy):
		return
	var role_id: StringName = enemy.definition.role
	if _targets.has(role_id) and _targets[role_id] != enemy:
		return
	if _targets.get(role_id) == enemy:
		return
	var key := enemy.get_instance_id()
	_targets[role_id] = enemy
	if not enemy.defeated.is_connected(_on_target_defeated): enemy.defeated.connect(_on_target_defeated)
	if not enemy.despawned.is_connected(_on_target_despawned): enemy.despawned.connect(_on_target_despawned)
	enemy.tree_exiting.connect(_on_target_tree_exiting.bind(role_id, key), CONNECT_ONE_SHOT)
	var role := enemy.get_node_or_null("RoleController") as EnemyRoleController
	if role != null:
		if not role.windup_started.is_connected(_on_windup_started): role.windup_started.connect(_on_windup_started.bind(key))
		if not role.attack_started.is_connected(_on_attack_started): role.attack_started.connect(_on_attack_started.bind(key))
		if not role.attack_interrupted.is_connected(_on_attack_interrupted): role.attack_interrupted.connect(_on_attack_interrupted.bind(key))
	if _is_execution_target(enemy):
		_execution_target = enemy
		_execution_refresh_left = 0.0
		_force_execution_window(enemy)

func _on_hit_landed(hit: HitData, target: Object) -> void:
	if not _is_current_target(target) or hit == null or hit.source != player:
		return
	var objective := 0
	if hit.weapon_id == &"revolver":
		if _phase() == RunProgressionState.Phase.TUTORIAL_2:
			objective = RunProgressionState.Objective.REVOLVER
	elif _phase() == RunProgressionState.Phase.TUTORIAL_1:
		objective = objective_for_melee_action(hit.melee_action)
	if objective != 0:
		_try_credit(objective)

func _on_executed(target: Object) -> void:
	if _is_execution_target(target):
		_try_credit(RunProgressionState.Objective.EXECUTION)

func _on_dash_used(_charges_left: int) -> void:
	if _windup_target_id == 0 or _phase() != RunProgressionState.Phase.TUTORIAL_1:
		return
	var objective := RunProgressionState.Objective.DODGE
	if _objective_pending(objective) and _has_tracked_instance(_windup_target_id):
		_try_credit(objective)
	_close_windup(_windup_target_id)

func _on_windup_started(_attack_id: StringName, target_id: int) -> void:
	if _phase() == RunProgressionState.Phase.TUTORIAL_1 and _objective_pending(RunProgressionState.Objective.DODGE) and _has_tracked_instance(target_id):
		_windup_target_id = target_id

func _on_attack_started(_attack_id: StringName, target_id: int) -> void:
	_close_windup(target_id)

func _on_attack_interrupted(target_id: int) -> void:
	_close_windup(target_id)

func _close_windup(target_id: int) -> void:
	if _windup_target_id == target_id:
		_windup_target_id = 0

func _on_target_defeated(enemy: Enemy) -> void:
	_close_windup(enemy.get_instance_id())
	_retire_target.call_deferred(enemy.definition.role, enemy.get_instance_id())

func _on_target_despawned(enemy: Enemy) -> void:
	_close_windup(enemy.get_instance_id())
	_retire_target.call_deferred(enemy.definition.role, enemy.get_instance_id())

func _on_target_tree_exiting(role_id: StringName, instance_id: int) -> void:
	_close_windup(instance_id)
	_retire_target.call_deferred(role_id, instance_id)

func _retire_target(role_id: StringName, instance_id: int) -> void:
	if _disposed or not _targets.has(role_id):
		return
	var enemy: Enemy = _targets[role_id]
	if is_instance_valid(enemy) and enemy.get_instance_id() != instance_id:
		return
	_targets.erase(role_id)
	_close_windup(instance_id)
	if role_id == &"common":
		_execution_target = null
	_ensure_opportunity()

func _try_credit(objective: int) -> void:
	if _disposed or run == null or not is_instance_valid(run) or not _objective_pending(objective):
		return
	var result: Error = run.credit_tutorial_objective(attempt_id, objective)
	if result == OK:
		if objective == RunProgressionState.Objective.REVOLVER:
			var drone: Enemy = _targets.get(&"drone")
			if is_instance_valid(drone): drone.despawn()
			_ensure_opportunity()
		elif objective == RunProgressionState.Objective.EXECUTION:
			_execution_target = null

func _objective_pending(objective: int) -> bool:
	return (run.get_tutorial_objectives() & objective) == 0

func _phase() -> int:
	return context.phase if context != null else RunProgressionState.Phase.ARCADE

func _enemy_role_needed(enemy: Enemy) -> bool:
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return false
	return enemy.definition != null and required_role_ids().has(enemy.definition.role)

func _is_execution_target(enemy: Enemy) -> bool:
	return _phase() == RunProgressionState.Phase.TUTORIAL_2 and _objective_pending(RunProgressionState.Objective.EXECUTION) and is_instance_valid(enemy) and _targets.get(&"common") == enemy and enemy.definition != null and enemy.definition.role == &"common"

func _is_current_target(target: Object) -> bool:
	return is_instance_valid(target) and target is Enemy and _targets.values().has(target) and not target.elite

func _has_tracked_instance(instance_id: int) -> bool:
	for enemy: Enemy in _targets.values():
		if is_instance_valid(enemy) and enemy.get_instance_id() == instance_id:
			return true
	return false

func _ensure_opportunity() -> void:
	if _disposed:
		return
	# Reuse a still-living director target when a lesson shifts roles (for
	# example, when T2 needs the common and drone targets at the same time).
	if director != null and is_instance_valid(director):
		for enemy: Enemy in director.active_enemies():
			_on_enemy_spawned(enemy)
	_waiting_manifest_roles.clear()
	var pending_roles := _pending_manifest_roles()
	for role_id in required_role_ids():
		if not _targets.has(role_id) and pending_roles.has(role_id):
			_waiting_manifest_roles.append(role_id)
	for role_id in missing_role_ids():
		_replacement_queued_roles[role_id] = true
		_spawn_replacement.call_deferred(role_id)

func _spawn_replacement(role_id: StringName) -> void:
	_replacement_queued_roles.erase(role_id)
	if _disposed or not required_role_ids().has(role_id) or _targets.has(role_id) or director == null or not is_instance_valid(director):
		return
	if _pending_manifest_roles().has(role_id):
		_ensure_opportunity()
		return
	var tags: Array[StringName] = [&"ground"]
	if role_id == &"drone":
		tags = [&"ranged"]
	var catalog := director.catalog if director.catalog != null else EnemyCatalog.new()
	var definition := catalog.get_definition(role_id)
	if definition == null or definition.role == &"elite":
		return
	var anchors: Array = director.get("_anchors")
	var anchor: Node3D
	for candidate in anchors:
		if not is_instance_valid(candidate): continue
		if director.call("_anchor_matches", candidate, tags):
			anchor = candidate
			break
	if anchor == null and role_id == &"drone":
		var any_tags: Array[StringName] = []
		for candidate in anchors:
			if is_instance_valid(candidate) and director.call("_anchor_matches", candidate, any_tags):
				anchor = candidate
				break
	if anchor == null:
		return
	var factory: Callable = director.spawn_factory
	var enemy: Enemy = factory.call(definition) if factory.is_valid() else definition.scene.instantiate() as Enemy
	if enemy == null:
		return
	var difficulty: Dictionary = director.get("_difficulty")
	enemy.setup(definition, player, difficulty)
	enemy.flow_field = director.flow_field
	director.add_child(enemy)
	enemy.global_position = anchor.global_position + (Vector3.UP * definition.hover_height if definition.role == &"drone" else Vector3.ZERO)
	director.enemy_spawned.emit(enemy)

func _force_execution_window(enemy: Enemy) -> void:
	if not is_instance_valid(enemy) or not enemy.is_alive() or enemy.reactions == null or enemy.is_executable():
		return
	var knockdown := HitData.new()
	knockdown.reaction_kind = &"knockdown"
	knockdown.damage = 0.0
	enemy.reactions.apply_hit(knockdown, enemy.is_combat_airborne())
