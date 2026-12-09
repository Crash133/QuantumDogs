@tool
class_name GatherThrowAbility
extends WeaponAbility

## While a node tagged node_tag runs, landed hits with effect hit_effect pull
## targets toward a point in front of the attacker. Leaving the tagged nodes
## (or unequipping) throws them along the last facing. Death/deletion only
## releases. Movement only: no extra hit, damage or healing.

@export var node_tag: StringName = &"ghost_drill"
@export var hit_effect: StringName = &"ghost_drill"
@export var gather_distance: float = 2.0
@export var gather_speed: float = 8.0
@export var throw_speed: float = 8.0
## Opt in only for weapons whose gathered leases span their full combo chain.
@export var gather_all_combo_nodes: bool = false
## Allow accepted damaging contacts with any authored effect to enroll a target.
@export var accept_any_effect: bool = false
## Zero preserves the contact-only policy for other weapons.
@export_range(0.0, 12.0, 0.1, "suffix:m") var proximity_radius: float = 0.0
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var proximity_edge_speed: float = 2.0
@export_range(0.1, 8.0, 0.1) var proximity_exponent: float = 3.0
@export var pull_flying_vertically: bool = false

func validate(weapon: WeaponData) -> Array[String]:
	var errors: Array[String] = []
	var tagged := false
	if weapon.graph != null:
		for combo_node in weapon.graph.nodes:
			if combo_node != null and combo_node.tags.has(node_tag):
				tagged = true
	if not tagged:
		errors.append("GatherThrowAbility tag '%s' is on no combo node" % node_tag)
	if gather_distance < 0.0 or gather_speed < 0.0 or throw_speed < 0.0:
		errors.append("GatherThrowAbility distances and speeds cannot be negative")
	if not is_finite(proximity_radius) or proximity_radius < 0.0 or not is_finite(proximity_edge_speed) or proximity_edge_speed < 0.0 or not is_finite(proximity_exponent) or proximity_exponent <= 0.0:
		errors.append("GatherThrowAbility proximity settings must be finite and nonnegative, with a positive exponent")
	return errors

func create_runtime(_context: WeaponAbilityContext) -> WeaponAbilityRuntime:
	return Runtime.new()

class Runtime extends WeaponAbilityRuntime:
	var targets: Array[Node3D] = []
	var _last_direction := Vector3.FORWARD
	var _enabled := false
	var _chain_active := false

	func equipped() -> void:
		_enabled = true

	func unequipped() -> void:
		_release_all(_throw_velocity())
		_enabled = false

	func released() -> void:
		_release_all(Vector3.ZERO)
		_enabled = false

	func is_gathering() -> bool:
		var node: ComboNode = context.controller.combo.current_node if is_instance_valid(context.controller) else null
		if not _enabled or not _alive() or node == null:
			return false
		var gather_ability := ability as GatherThrowAbility
		return node.tags.has(gather_ability.node_tag) or (gather_ability.gather_all_combo_nodes and _chain_active)

	func gather_position() -> Vector3:
		return (context.combatant as Node3D).global_position + _direction() * (ability as GatherThrowAbility).gather_distance

	func presentation_position() -> Vector3:
		return gather_position()

	func tick(node: ComboNode, _node_tick: int, _hitboxes: Array[HitboxProxy]) -> void:
		var gather_ability := ability as GatherThrowAbility
		var eligible_node := node != null and (gather_ability.gather_all_combo_nodes or node.tags.has(gather_ability.node_tag))
		if eligible_node and _alive():
			_last_direction = _direction()
			_chain_active = true
			_refresh_proximity()
			return
		if _chain_active:
			var ended_position := gather_position()
			var natural_end := _alive()
			_chain_active = false
			_release_all(_throw_velocity() if natural_end else Vector3.ZERO)
			if natural_end and (ability as GatherThrowAbility).gather_all_combo_nodes and is_instance_valid(context.host):
				context.host.gather_chain_ended.emit(ended_position)
		elif not _alive():
			_chain_active = false
			_release_all(Vector3.ZERO)

	func hit_landed(hit: HitData, target: Object) -> void:
		var gather_ability := ability as GatherThrowAbility
		if (not gather_ability.accept_any_effect and hit.effect != gather_ability.hit_effect) or not is_gathering() or hit.damage <= 0.0 or not is_finite(hit.damage):
			return
		if not is_instance_valid(target) or not target is Node3D or not target.has_method("begin_combat_gather") or not target.has_method("end_combat_gather") or not target.is_alive():
			return
		if gather_ability.proximity_radius > 0.0 and target.global_position.distance_to(gather_position()) > gather_ability.proximity_radius:
			return
		# Track only accepted leases; closed elite armor refuses one.
		if target.begin_combat_gather(context.host, (ability as GatherThrowAbility).gather_speed) and not targets.has(target):
			targets.append(target)
	func pull_speed_at(position: Vector3) -> float:
		var config := ability as GatherThrowAbility
		if config.proximity_radius <= 0.0: return config.gather_speed
		var closeness := clampf(1.0 - position.distance_to(gather_position()) / config.proximity_radius, 0.0, 1.0)
		var exponent := clampf(config.proximity_exponent, 0.1, 8.0)
		var curve := (exp(exponent * closeness) - 1.0) / (exp(exponent) - 1.0)
		return lerpf(minf(config.proximity_edge_speed, config.gather_speed), config.gather_speed, curve)
	func _refresh_proximity() -> void:
		var config := ability as GatherThrowAbility
		if config.proximity_radius <= 0.0: return
		var center := gather_position()
		for index in range(targets.size() - 1, -1, -1):
			var target := targets[index]
			if not is_instance_valid(target):
				targets.remove_at(index)
			elif not target.is_alive() or target.global_position.distance_to(center) > config.proximity_radius:
				target.end_combat_gather(context.host, Vector3.ZERO)
				targets.remove_at(index)
		for target in context.host.get_tree().get_nodes_in_group("enemy_combatants"):
			if not target is Enemy or target.is_queued_for_deletion() or not target.is_alive() or targets.has(target): continue
			if target.get_world_3d() != (context.combatant as Node3D).get_world_3d() or target.global_position.distance_to(center) > config.proximity_radius: continue
			if target.begin_combat_proximity_gather(context.host, config.gather_speed): targets.append(target)

	func cancel_gather() -> void:
		_chain_active = false
		_release_all(Vector3.ZERO)

	func _alive() -> bool:
		var combatant := context.combatant
		return is_instance_valid(combatant) and not combatant.is_queued_for_deletion() and is_instance_valid(context.controller) and context.controller.state != CombatController.State.DEAD

	func _throw_velocity() -> Vector3:
		return _last_direction * (ability as GatherThrowAbility).throw_speed if _alive() else Vector3.ZERO

	func _direction() -> Vector3:
		var facing := context.controller.attack_direction
		facing.y = 0.0
		return facing.normalized() if not facing.is_zero_approx() else _last_direction

	func _release_all(velocity: Vector3) -> void:
		for target in targets:
			if is_instance_valid(target):
				target.end_combat_gather(context.host, velocity)
		targets.clear()
