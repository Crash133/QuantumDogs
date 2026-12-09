@tool
class_name StormCutAbility
extends WeaponAbility

@export_range(0.5, 6.0, 0.1, "suffix:m") var radius := 3.2
@export_range(0.0, 1.0, 0.05, "suffix:m") var forward_clearance := 0.35
@export_range(12, 120, 1, "suffix:ticks @60Hz") var duration_ticks := 36
@export_range(2, 8, 1) var cut_count := 4

func validate(weapon: WeaponData) -> Array[String]:
	var errors: Array[String] = []
	if not is_finite(radius) or radius <= 0.0 or not is_finite(forward_clearance) or forward_clearance < 0.0 or duration_ticks < cut_count or cut_count < 2:
		errors.append("StormCutAbility needs a positive radius/duration and at least two cuts")
	for id in [&"Storm@Pass", &"Storm@L-Sweep", &"Up Slash"]:
		if weapon.graph.get_node(id) == null:
			errors.append("StormCutAbility is missing %s" % id)
	return errors

func create_runtime(_context: WeaponAbilityContext) -> WeaponAbilityRuntime:
	return Runtime.new()

class Runtime extends WeaponAbilityRuntime:
	const FIELD := preload("res://Scripts/Combat/stationary_attack_field.gd")
	var _cast_serial := -1
	var _movement_released := false

	func attack_started(_node: ComboNode) -> void:
		_movement_released = false

	func tick(node: ComboNode, node_tick: int, _hitboxes: Array[HitboxProxy]) -> void:
		if node == null or node.id not in [&"Storm@Pass", &"Storm@L-Sweep", &"Up Slash"] or node.hit_specs.is_empty():
			return
		var serial := context.controller.combo.attack_serial
		if _cast_serial == serial or node_tick != node.hit_specs[0].active_ticks.x:
			return
		_cast_serial = serial
		var config := ability as StormCutAbility
		var actor := context.combatant as Node3D
		if actor == null:
			return
		var facing := context.controller.attack_direction
		facing.y = 0.0
		facing = facing.normalized() if not facing.is_zero_approx() else Vector3.FORWARD
		var center := actor.global_position + Vector3.UP * ((actor as Player).body_scale if actor is Player else 1.0)
		if node.id != &"Storm@Pass":
			center += facing * (config.radius + config.forward_clearance)
		var field := FIELD.new()
		field.manager = context.manager
		field.owner_combatant = actor
		field.weapon_id = context.weapon.id
		field.move_id = node.id
		field.melee_action = context.controller.combo.admitted_input
		field.cast_pose = Transform3D(Basis.looking_at(facing, Vector3.UP), center)
		field.source_spec = node.hit_specs[0]
		field.radius = config.radius
		field.duration_ticks = config.duration_ticks
		field.cut_count = config.cut_count
		field.cast_key = StringName("storm:%s:%d" % [actor.get_instance_id(), serial])
		context.host.spawn_persistent_attack(field)
		_movement_released = true

	func allows_attack_movement() -> bool:
		var combo := context.controller.combo
		return _movement_released and combo.attack_serial == _cast_serial and combo.current_node != null and combo.current_node.id in [&"Storm@Pass", &"Storm@L-Sweep", &"Up Slash"]

	func cancel_movement() -> void:
		_movement_released = false
