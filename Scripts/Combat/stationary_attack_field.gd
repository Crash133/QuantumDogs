extends HitboxProxy
## A released, fixed sphere. Each cut owns one native contact batch and hit set.

var cast_pose := Transform3D.IDENTITY
var source_spec: HitSpec
var radius := 8
var duration_ticks := 72
var cut_count := 4
var cast_key: StringName
var _source_snapshot: HitSpec
var _elapsed := 0.0
var _next_cut := 0
var _ended := false
var _events: Node

func _ready() -> void:
	top_level = true
	global_transform = cast_pose
	profile_shape = &"sphere"
	profile_size = Vector3.ONE * radius
	linger_ticks = 0
	decay_curve = PackedFloat32Array([1.0])
	_source_snapshot = source_spec.duplicate(true) as HitSpec
	time_domain_actor = self
	has_reaction_basis = true
	reaction_basis = cast_pose.basis
	radial_reaction = move_id == &"Storm@Pass"
	track_only_when_active = true
	super._ready()
	if hitbox_id < 0:
		queue_free()
		return
	manager.contact_step_finished.connect(_after_contact_step)
	_events = get_node_or_null("/root/CombatEvents")
	if _events != null:
		_events.area_attack_started.emit(self, radius, float(duration_ticks) / 60.0)
	_begin_cut()

func _begin_cut() -> void:
	hit_spec = _source_snapshot.duplicate(true) as HitSpec
	hit_spec.damage /= float(cut_count)
	hit_spec.resource_gain_multiplier /= float(cut_count)
	hit_spec.linger_ticks = 0
	hit_spec.melee_contact_enabled = true
	if _next_cut < cut_count - 1:
		hit_spec.reaction_kind = &"none"
		hit_spec.stun_ticks = 0
		hit_spec.heat = 0.0
		hit_spec.knockback = Vector3.ZERO
		hit_spec.interrupts_armor = false
		hit_spec.effect = &""
		hit_spec.feedback_cue_id = &""
	else:
		hit_spec.effect = &"storm_air_slam"
	feedback_burst_id = StringName("%s:%d" % [cast_key, _next_cut])
	_next_cut += 1
	refresh()
	set_active(true)

func _after_contact_step(_native_usec: int, _total_usec: int, _contact_count: int) -> void:
	if _ended:
		return
	if not is_instance_valid(owner_combatant):
		release()
		return
	set_active(false)
	discard_trails()
	_elapsed += manager.local_tick_delta_for(self)
	if _elapsed >= duration_ticks:
		release()
	elif _next_cut < cut_count and _elapsed >= float(duration_ticks * _next_cut) / float(cut_count):
		_begin_cut()

func release() -> void:
	if _ended:
		return
	_ended = true
	if is_instance_valid(manager):
		if manager.contact_step_finished.is_connected(_after_contact_step):
			manager.contact_step_finished.disconnect(_after_contact_step)
		if hitbox_id >= 0:
			set_active(false)
			discard_trails()
			manager.unregister_hitbox_proxy(self)
			hitbox_id = -1
	if is_instance_valid(_events):
		_events.area_attack_ended.emit(cast_key)
	queue_free()

func _exit_tree() -> void:
	release()
