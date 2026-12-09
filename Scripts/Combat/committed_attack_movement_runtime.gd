class_name CommittedAttackMovementRuntime
extends WeaponAbilityRuntime

var _config: CommittedAttackMovement
var _active := false
var _stopped := false
var _serial := -1
var _origin := Vector3.ZERO
var _direction := Vector3.FORWARD

func configure(config: CommittedAttackMovement, runtime_context: WeaponAbilityContext) -> void:
	_config = config
	context = runtime_context

func attack_started(node: ComboNode) -> void:
	cancel_movement()
	if node == null or node.id != _config.node_id or context == null or context.controller == null or not context.combatant is Node3D:
		return
	_active = true
	_serial = context.controller.combo.attack_serial
	_origin = (context.combatant as Node3D).global_position
	_direction = context.controller.attack_direction
	_direction.y = 0.0
	_direction = _direction.normalized() if not _direction.is_zero_approx() else Vector3.FORWARD

func movement_intent(actor_position: Vector3, delta: float) -> Dictionary:
	var combo := context.controller.combo if context != null and context.controller != null else null
	if not _active or combo == null or combo.current_node == null or combo.current_node.id != _config.node_id or combo.attack_serial != _serial:
		cancel_movement()
		return {}
	var velocity := Vector3.ZERO
	var tick := combo.node_tick
	if tick > _config.end_tick:
		_stopped = true
	if not _stopped and tick >= _config.start_tick:
		var travelled := maxf(0.0, (actor_position - _origin).dot(_direction))
		var remaining := maxf(0.0, _config.travel_distance - travelled)
		var speed := _config.travel_distance * 60.0 / float(_config.end_tick - _config.start_tick + 1)
		if delta > 0.0:
			speed = minf(speed, remaining / delta)
		if remaining <= 0.001:
			_stopped = true
		else:
			velocity = _direction * speed
	# Ownership through recovery suppresses the ordinary attack's drift.
	return {"active": true, "target": null, "velocity": velocity}

func hit_landed(hit: HitData, _target: Object) -> void:
	if _active and hit != null and hit.feedback_burst_id == CombatHitAdapter.burst_id(context.combatant, _serial) and hit.contact_context != null and hit.contact_context.move_id == _config.node_id and hit.reaction_outcome != &"resisted":
		_stopped = true

func cancel_movement() -> void:
	_active = false
	_stopped = false
	_serial = -1

func unequipped() -> void:
	cancel_movement()

func released() -> void:
	cancel_movement()
