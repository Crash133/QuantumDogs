class_name EnemyWeakeningIndicator
extends Node3D

@export_group("Layout")
@export_range(12, 64, 1, "suffix:px") var icon_size_px: int = 24
@export_range(12, 36, 1, "suffix:px") var count_size_px: int = 18
@export_range(0.0, 2.0, 0.05, "suffix:m") var vertical_offset: float = 1.3
@export_range(-120.0, 120.0, 1.0, "suffix:px") var horizontal_offset_px: float = -96.0
@export_range(0.0, 256.0, 1.0, "suffix:px") var maximum_crowd_shift_px: float = 200.0
@export_range(0.5, 2.0, 0.05) var health_meter_size_ratio: float = 1.0
@export_range(0.0, 16.0, 1.0, "suffix:px") var health_meter_gap_px: float = 4.0
@export_group("Glow and feedback")
@export_range(0.0, 4.0, 0.1) var glow_strength: float = 1.2
@export_range(0.0, 0.08, 0.005, "suffix:s") var flicker_seconds: float = 0.08

var reduced_motion := false
var flash_strength := 1.0
var flicker_remaining := 0.0
var stack_count := 0
var _state: EnemyWeakeningState
var _billboard: Sprite3D
var _count_label: Label3D
var _health_gauge: MeshInstance3D
var _icon_pixels := 24.0
var _count_pixels := 18.0
var _flicker_phase := 0.0
static var _layout_frame := -1
static var _layout_viewport := 0
static var _layout_offsets: Dictionary = {}
static var _layout_signature: Array = []

func _ready() -> void:
	add_to_group("enemy_weakening_indicators")
	_build_visual()
	visible = false
	set_process(false)

func _build_visual() -> void:
	_billboard = Sprite3D.new()
	_billboard.name = "Billboard"
	_billboard.texture = load("res://Assets/UI/Status/faulty_circuit.svg") as Texture2D
	_billboard.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_billboard.fixed_size = true
	_billboard.no_depth_test = false
	_billboard.pixel_size = 0.01
	_billboard.scale = Vector3.ONE * float(icon_size_px) / 24.0
	_billboard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_billboard)
	_count_label = Label3D.new()
	_count_label.name = "Count"
	_count_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_count_label.fixed_size = true
	_count_label.no_depth_test = false
	_count_label.font_size = count_size_px
	_count_label.modulate = Color(1.0, 0.74, 0.32)
	_count_label.outline_size = 4
	_count_label.outline_modulate = Color(0.055, 0.025, 0.01, 1.0)
	_count_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_count_label)
	position.y = vertical_offset
	_set_flicker_alpha(1.0)

func bind(state: EnemyWeakeningState, health_gauge: MeshInstance3D = null) -> void:
	if is_instance_valid(_state) and _state.changed.is_connected(_on_state_changed):
		_state.changed.disconnect(_on_state_changed)
	_state = state
	_health_gauge = health_gauge
	flicker_remaining = 0.0
	if is_instance_valid(_state):
		if not _state.changed.is_connected(_on_state_changed):
			_state.changed.connect(_on_state_changed)
		_sync_state(_state.get_stack_count())
	else:
		_sync_state(0)

func set_accessibility(use_reduced_motion: bool, strength: float) -> void:
	reduced_motion = use_reduced_motion
	flash_strength = clampf(strength, 0.0, 1.0) if is_finite(strength) else 0.0
	if reduced_motion or flash_strength <= 0.0:
		flicker_remaining = 0.0
		_set_flicker_alpha(1.0)

func clear() -> void:
	if is_instance_valid(_state) and _state.changed.is_connected(_on_state_changed):
		_state.changed.disconnect(_on_state_changed)
	_state = null
	_health_gauge = null
	flicker_remaining = 0.0
	stack_count = 0
	visible = false
	set_process(false)
	if is_instance_valid(_count_label):
		_count_label.text = ""
	_set_flicker_alpha(1.0)

func get_count_text() -> String:
	return _count_label.text if is_instance_valid(_count_label) else ""

func get_visual_sprite() -> Sprite3D:
	return _billboard

func _on_state_changed(next_count: int, _damage_bonus: float) -> void:
	var gained_stack := next_count > stack_count
	_sync_state(next_count)
	if gained_stack and not reduced_motion and flash_strength > 0.0:
		flicker_remaining = minf(flicker_seconds, 0.08)
		_flicker_phase = 0.0

func _sync_state(next_count: int) -> void:
	_layout_frame = -1
	stack_count = maxi(0, next_count)
	if is_instance_valid(_count_label):
		_count_label.text = "×%d" % stack_count if stack_count > 0 else ""
	# A hit can reveal us after our process callback has already run. Resolve
	# the new anchor and clear any old offset before the first visible frame.
	if stack_count > 0 and is_inside_tree():
		_update_label_offset()
	visible = stack_count > 0
	set_process(visible)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_update_label_offset()
	if flicker_remaining <= 0.0 or not is_finite(delta) or delta <= 0.0:
		return
	flicker_remaining = maxf(0.0, flicker_remaining - delta)
	_flicker_phase += delta
	if flicker_remaining == 0.0:
		_set_flicker_alpha(1.0)
	else:
		var pulse := 0.55 + 0.45 * absf(sin(_flicker_phase * 95.0))
		_set_flicker_alpha(lerpf(1.0, pulse, flash_strength))

func _set_flicker_alpha(alpha: float) -> void:
	if is_instance_valid(_billboard):
		var brightness := clampf(0.85 + glow_strength * 0.12, 0.0, 1.3)
		_billboard.modulate = Color(brightness, brightness, brightness, alpha)
	if is_instance_valid(_count_label):
		_count_label.modulate = Color(1.0, 0.74, 0.32, alpha)

func _sync_health_anchor(camera: Camera3D) -> void:
	_icon_pixels = float(icon_size_px)
	_count_pixels = float(count_size_px)
	if not is_instance_valid(_health_gauge) or _health_gauge.mesh == null:
		return
	# Match the real billboard gauge, including enemy scale and camera distance.
	var height := _health_gauge.mesh.get_aabb().size.y * _health_gauge.global_basis.get_scale().y
	var world_per_pixel := 2.0 / (maxf(0.001, absf(camera.get_camera_projection().y.y)) * maxf(1.0, get_viewport().get_visible_rect().size.y))
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		world_per_pixel *= maxf(0.05, -(camera.global_transform.affine_inverse() * _health_gauge.global_position).z)
	_icon_pixels = clampf(height / world_per_pixel * health_meter_size_ratio, 8.0, 64.0)
	_count_pixels = clampf(_icon_pixels * 0.7, 8.0, float(count_size_px))
	global_position = _health_gauge.global_position + camera.global_basis.y * (height * 0.5 + (_icon_pixels * 0.5 + health_meter_gap_px) * world_per_pixel)

func _horizontal_offset() -> float:
	return 0.0 if is_instance_valid(_health_gauge) else horizontal_offset_px

func _update_label_offset() -> void:
	if not is_instance_valid(_count_label):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		if is_instance_valid(_billboard):
			_billboard.position = Vector3.RIGHT * horizontal_offset_px * 0.01
		_count_label.position = Vector3.RIGHT * (horizontal_offset_px + icon_size_px * 0.5 + 6.0 + count_size_px * 0.9) * 0.01
		return
	_sync_health_anchor(camera)
	var view_size := get_viewport().get_visible_rect().size
	var projection := camera.get_camera_projection()
	var projection_y := maxf(0.001, absf(projection.y.y))
	var camera_space := camera.global_transform.affine_inverse() * global_position
	var depth := maxf(0.05, -camera_space.z)
	var pixel_world_size := 2.0 / (projection_y * maxf(1.0, view_size.y))
	var fixed_pixel_size := 2.0 / maxf(1.0, view_size.y)
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		pixel_world_size *= depth
		fixed_pixel_size /= projection_y
	# Fixed-size billboards remove distance scaling, not viewport/FOV scaling.
	# Normalize their geometry so the exported dimensions really are pixels.
	var parent_scale := global_basis.get_scale().clamp(Vector3.ONE * 0.0001, Vector3.ONE * 10000.0)
	_billboard.pixel_size = fixed_pixel_size
	_billboard.scale = Vector3.ONE * _icon_pixels / _billboard.texture.get_width() / parent_scale
	_count_label.pixel_size = fixed_pixel_size
	_count_label.scale = Vector3.ONE / parent_scale
	_count_label.font_size = maxi(8, int(round(_count_pixels)))
	var shift := Vector2.ZERO
	if not is_instance_valid(_health_gauge):
		_refresh_crowd_layout(camera)
		shift = _layout_offsets.get(get_instance_id(), Vector2.ZERO)
	var center_pixels := _icon_pixels * 0.5 + 4.0 + _count_width() * 0.5
	var right := global_basis.inverse() * camera.global_basis.x.normalized()
	var up := global_basis.inverse() * camera.global_basis.y.normalized()
	if is_instance_valid(_billboard):
		_billboard.position = (right * (_horizontal_offset() + shift.x) - up * shift.y) * pixel_world_size
	_count_label.position = (right * (_horizontal_offset() + center_pixels + shift.x) - up * shift.y) * pixel_world_size

func _count_width() -> float:
	return float(_count_label.font_size * get_count_text().length())

func _packet_size() -> Vector2:
	return Vector2(_icon_pixels + 4.0 + _count_width() + 8.0, maxf(_icon_pixels, _count_pixels * 1.4) + 8.0)

func _refresh_crowd_layout(camera: Camera3D) -> void:
	var frame := Engine.get_process_frames()
	var viewport_id := get_viewport().get_instance_id()
	if _layout_frame == frame and _layout_viewport == viewport_id:
		return
	_layout_frame = frame
	_layout_viewport = viewport_id
	var indicators := get_tree().get_nodes_in_group("enemy_weakening_indicators")
	# Gauge-attached status has a strict anchor. Only standalone labels use
	# the fallback crowd packing; never relocate an attached status packet.
	indicators = indicators.filter(func(node): return node is EnemyWeakeningIndicator and not is_instance_valid(node._health_gauge))
	for node in indicators:
		if node is EnemyWeakeningIndicator: node._sync_health_anchor(camera)
	indicators.sort_custom(func(a: Node3D, b: Node3D):
		var first := camera.unproject_position(a.global_position)
		var second := camera.unproject_position(b.global_position)
		if not is_equal_approx(first.x, second.x): return first.x < second.x
		if not is_equal_approx(first.y, second.y): return first.y < second.y
		return a.get_instance_id() < b.get_instance_id())
	var occupied: Array[Rect2] = []
	for obstacle in get_tree().get_nodes_in_group("world_label_obstacles"):
		if obstacle is Control and obstacle.is_visible_in_tree() and obstacle.get_viewport() == get_viewport():
			occupied.append(obstacle.get_global_rect().grow(4.0))
	# Keep depth testing enabled, but avoid placing another enemy's status in a
	# projected body silhouette where that body would make the count unreadable.
	for actor in get_tree().get_nodes_in_group("enemy_combatants"):
		var enemy := actor as Enemy
		if enemy == null or not is_instance_valid(enemy.combat_hurtbox) or enemy.get_viewport() != get_viewport(): continue
		var box := enemy.combat_hurtbox
		if camera.is_position_behind(box.global_position): continue
		var bounds := Rect2(camera.unproject_position(box.global_position), Vector2.ZERO)
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					var point := box.global_position + Vector3(x * box.radius, y * box.height * 0.5, z * box.radius)
					if not camera.is_position_behind(point): bounds = bounds.expand(camera.unproject_position(point))
		occupied.append(bounds.grow(4.0))
	var viewport_rect := get_viewport().get_visible_rect().grow(-8.0)
	# Static crowds do not need the packing search every rendered frame. Cache
	# only pixel-rounded inputs and numeric offsets, never enemy references.
	var signature: Array = [viewport_id, viewport_rect, camera.global_basis.y.snapped(Vector3.ONE * 0.001)]
	for rect in occupied:
		signature.append(Rect2(rect.position.round(), rect.size.round()))
	for node in indicators:
		var indicator := node as EnemyWeakeningIndicator
		if indicator == null or not indicator.is_visible_in_tree() or indicator.get_viewport() != get_viewport(): continue
		var depth := -(camera.global_transform.affine_inverse() * indicator.global_position).z
		signature.append([indicator.get_instance_id(), camera.unproject_position(indicator.global_position).round(), snappedf(depth, 0.02), indicator._packet_size().round(), indicator._horizontal_offset(), indicator.maximum_crowd_shift_px])
	if signature == _layout_signature:
		return
	_layout_signature = signature
	_layout_offsets.clear()
	for node in indicators:
		var indicator := node as EnemyWeakeningIndicator
		if indicator == null or not indicator.is_visible_in_tree() or indicator.get_viewport() != get_viewport() or camera.is_position_behind(indicator.global_position):
			continue
		var size := indicator._packet_size()
		var anchor := camera.unproject_position(indicator.global_position) + Vector2(indicator._horizontal_offset(), 0.0)
		var base := Rect2(anchor - Vector2(indicator._icon_pixels * 0.5, size.y * 0.5), size)
		var holder := indicator.get_parent()
		var owner := holder.get_parent() as Enemy if holder != null else null
		var world_per_pixel := 2.0 / (maxf(0.001, absf(camera.get_camera_projection().y.y)) * maxf(1.0, get_viewport().get_visible_rect().size.y))
		if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
			world_per_pixel *= maxf(0.05, -(camera.global_transform.affine_inverse() * indicator.global_position).z)
		var step := size + Vector2.ONE * 4.0
		var candidates: Array[Vector2] = []
		for row in range(-4, 5):
			for column in range(-2, 3):
				var candidate := Vector2(column, row) * step
				if absf(candidate.x) <= indicator.maximum_crowd_shift_px and absf(candidate.y) <= indicator.maximum_crowd_shift_px:
					candidates.append(candidate)
		# Include actual obstacle edges so a coarse grid cannot miss a free slot.
		for prior in occupied:
			for x in [0.0, prior.position.x - base.end.x - 4.0, prior.end.x - base.position.x + 4.0]:
				for y in [0.0, prior.position.y - base.end.y - 4.0, prior.end.y - base.position.y + 4.0]:
					var candidate := Vector2(x, y)
					if absf(candidate.x) <= indicator.maximum_crowd_shift_px and absf(candidate.y) <= indicator.maximum_crowd_shift_px:
						candidates.append(candidate)
		var chosen := Vector2.ZERO
		var best_distance := INF
		for candidate in candidates:
			# Attached labels keep their identity: stack upward, never below or
			# sideways away from the health meter they describe.
			if is_instance_valid(indicator._health_gauge) and (not is_zero_approx(candidate.x) or candidate.y > 0.0): continue
			var distance := candidate.length_squared()
			if distance > best_distance and not is_equal_approx(distance, best_distance): continue
			if is_equal_approx(distance, best_distance) and (candidate.y < chosen.y or (candidate.y == chosen.y and candidate.x >= chosen.x)): continue
			var rect := Rect2(base.position + candidate, size)
			if not viewport_rect.encloses(rect): continue
			if owner != null:
				var center_world := indicator.global_position + (camera.global_basis.x * (indicator._horizontal_offset() + candidate.x + size.x * 0.5 - indicator._icon_pixels * 0.5) - camera.global_basis.y * candidate.y) * world_per_pixel
				var bottom_y := center_world.y - (absf(camera.global_basis.y.y) * size.y + absf(camera.global_basis.x.y) * size.x) * world_per_pixel * 0.5
				if bottom_y < owner.global_position.y + 0.1: continue
			var blocked := false
			for prior in occupied:
				if rect.intersects(prior):
					blocked = true
					break
			if not blocked:
				chosen = candidate
				best_distance = distance
				if is_zero_approx(distance): break
		_layout_offsets[indicator.get_instance_id()] = chosen
		occupied.append(Rect2(base.position + chosen, size))
