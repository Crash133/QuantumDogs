class_name LanceAttractionEffect
extends Node3D

var pulse_count := 0
var reduced_motion := false
var flash_strength := 1.0
@export var core_radius := 0.18
@export var ring_outer_radius := 0.55
@export var streak_outer_radius := 0.75
@export_range(1, 24) var streak_count := 8
@export var ring_rotation_degrees_per_second := 60.0
@export var expand_scale := 1.8
@export var expand_seconds := 0.04
@export var contract_seconds := 0.14
@export var max_pulse_scale := 2.0
@export var release_seconds := 0.12
@export var closing_explosion_seconds := 0.18
@export var closing_explosion_scale := 2.2
var _pulse_age := -1.0
var _release_age := -1.0
var _ending_age := -1.0
var _phase := 0.0
var _seeded_angle := 0.0
var _flow_phase := 0.0
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _streaks: Array[MeshInstance3D] = []
var _streak_base_angles: Array[float] = []
var _materials: Array[StandardMaterial3D] = []
var _material_alphas: Array[float] = []
var explosion_count := 0
var simulation_actor: Node

func _ready() -> void:
	_core = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = core_radius
	sphere.height = core_radius * 2.0
	_core.mesh = sphere
	_core.material_override = _material(Color(0.008, 0.018, 0.03, 1.0))
	_materials.append(_core.material_override)
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = ring_outer_radius * 0.88
	torus.outer_radius = ring_outer_radius
	_ring.mesh = torus
	_ring.material_override = _material(Color(0.02, 0.78, 1.0, 0.82))
	_materials.append(_ring.material_override)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	for i in streak_count:
		var streak := MeshInstance3D.new()
		streak.mesh = _spiral_mesh(float(i) * TAU / float(maxi(1, streak_count)))
		streak.material_override = _material(Color(0.12, 0.64, 0.9, 0.5))
		_materials.append(streak.material_override)
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.rotation.x = deg_to_rad(65.0 + fposmod(float(i) * 43.0, 50.0))
		streak.rotation.y = TAU * float(i) / float(maxi(1, streak_count))
		_streak_base_angles.append(streak.rotation.y)
		add_child(streak)
		_streaks.append(streak)

func _spiral_mesh(start_angle: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	const segments := 24
	for step in range(segments + 1):
		var t := float(step) / float(segments)
		var radius := lerpf(streak_outer_radius, core_radius * 1.15, t)
		var angle := start_angle + t * TAU * 0.8
		var point := Vector3(cos(angle) * radius, 0.015 * sin(angle * 1.5), sin(angle) * radius)
		var next_t := minf(t + 0.01, 1.0)
		var next_radius := lerpf(streak_outer_radius, core_radius * 1.15, next_t)
		var next_angle := start_angle + next_t * TAU * 0.8
		var next_point := Vector3(cos(next_angle) * next_radius, 0.015 * sin(next_angle * 1.5), sin(next_angle) * next_radius)
		var side := (next_point - point).cross(Vector3.UP).normalized() * lerpf(0.025, 0.008, t)
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(t, 0.0))
		tool.add_vertex(point - side)
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(t, 1.0))
		tool.add_vertex(point + side)
	var mesh := tool.commit() as ArrayMesh
	return mesh

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	# The core also fades during the close; alpha must affect every material.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_alphas.append(color.a)
	material.no_depth_test = false
	return material


func pulse() -> void:
	pulse_count += 1
	_pulse_age = 0.0
	_release_age = -1.0
	var seed_value := float(absi(hash(str(get_instance_id(), ":", pulse_count))) % 10000) / 10000.0
	_phase = seed_value * TAU
	_seeded_angle = lerpf(-8.0, 8.0, seed_value)

func set_accessibility(is_reduced: bool, strength: float) -> void:
	reduced_motion = is_reduced
	flash_strength = clampf(strength, 0.0, 1.0)

func release() -> void:
	_pulse_age = -1.0
	_release_age = 0.0

func finish_chain() -> void:
	if _ending_age >= 0.0: return
	explosion_count += 1
	_pulse_age = -1.0
	_ending_age = 0.0

func _process(delta: float) -> void:
	var local_delta := delta
	var domains := get_tree().get_first_node_in_group("combat_time_domains") as CombatTimeDomains
	if is_instance_valid(simulation_actor) and domains != null: local_delta *= domains.factor_for(simulation_actor)
	if not reduced_motion:
		_ring.rotate_y(deg_to_rad(ring_rotation_degrees_per_second) * local_delta)
		_flow_phase = fposmod(_flow_phase + local_delta * 0.7, 1.0)
		for i in _streaks.size():
			_streaks[i].rotate_y(local_delta * (0.6 + float(i) * 0.035))
			var flow := fposmod(_flow_phase + float(i) / float(maxi(1, _streaks.size())), 1.0)
			_streaks[i].scale = Vector3.ONE * (1.0 - flow * 0.78)
	if _pulse_age >= 0.0:
		_pulse_age += local_delta
	var scale_value := 1.0
	if _pulse_age >= 0.0 and not reduced_motion:
		var pulse_strength := clampf(flash_strength, 0.0, 1.0)
		var top := minf(max_pulse_scale, (1.0 + (expand_scale - 1.0) * pulse_strength) * (1.0 + sin(_phase) * 0.05 * pulse_strength))
		if _pulse_age < expand_seconds:
			scale_value = lerpf(1.0, top, _pulse_age / maxf(expand_seconds, 0.001))
		elif _pulse_age < expand_seconds + contract_seconds:
			scale_value = lerpf(top, 1.0, (_pulse_age - expand_seconds) / maxf(contract_seconds, 0.001))
		else:
			_pulse_age = -1.0
	scale = Vector3.ONE * scale_value
	if _pulse_age >= 0.0 and not reduced_motion:
		for i in _streaks.size():
			_streaks[i].rotation.y = _streak_base_angles[i] + deg_to_rad(_seeded_angle)
	else:
		for i in _streaks.size():
			_streaks[i].rotation.y = _streak_base_angles[i]
	if _release_age >= 0.0:
		_release_age += local_delta
		var alpha := clampf(1.0 - _release_age / maxf(release_seconds, 0.001), 0.0, 1.0)
		scale = Vector3.ONE * alpha
		_set_alpha(alpha)
		if alpha <= 0.0: queue_free()
	if _ending_age >= 0.0:
		_ending_age += local_delta
		var progress := clampf(_ending_age / maxf(closing_explosion_seconds, 0.001), 0.0, 1.0)
		var final_scale := 1.0 if reduced_motion else lerpf(1.0, closing_explosion_scale, progress)
		scale = Vector3.ONE * final_scale
		_set_alpha(1.0 - progress)
		if progress >= 1.0: queue_free()

func _set_alpha(alpha: float) -> void:
	for index in _materials.size():
		var material := _materials[index]
		var color := material.albedo_color
		color.a = _material_alphas[index] * alpha
		material.albedo_color = color
