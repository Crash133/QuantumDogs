extends Node
## Positive player damage only; consumes resolved hit_landed values, no gameplay.

const EFFECT := preload("res://Scripts/Presentation/damage_number.gd")

@export_range(1, 64, 1) var max_live_numbers := 32
@export_range(0.3, 2.0, 0.05, "suffix:s") var lifetime := 0.8
@export_range(0.0, 2.0, 0.05) var rise := 0.65
@export_range(0.0, 1.0, 0.05) var lateral_arc := 0.45
@export_range(0.0, 1.0, 0.05) var center_offset := 0.25
@export_range(32, 96, 1) var text_font_size := 48
@export_range(0.0005, 0.006, 0.0001) var text_pixel_size := 0.0018
@export_range(0.0, 1.0, 0.01, "suffix:s") var merge_window := 0.25
@export_range(0.0, 3.0, 0.1) var merge_distance := 1.0
## A continuous stream starts a fresh label periodically instead of pinning one forever.
@export_range(0.5, 5.0, 0.1, "suffix:s") var max_group_seconds := 1.6
@export var white_damage := 10.0
@export var orange_damage := 50.0
@export_range(1.0, 2.0, 0.05) var maximum_scale := 1.5
@export var orange_color := Color(1.0, 0.42, 0.06)
@export_range(0.0, 1.0, 0.05) var fill_opacity := 0.8
var clock: Callable = Time.get_ticks_msec

const TARGET_HISTORY_LIMIT := 128
var _world: Node3D
var _numbers: Array[Node3D] = []
var _target_counts: Dictionary = {}
var _reduced_motion := false

func bind(world: Node3D) -> void:
	clear_level()
	_world = world

func set_accessibility(reduced_motion: bool, _flash_strength: float) -> void:
	_reduced_motion = reduced_motion
	for number in effect_nodes():
		number.reduced_motion = reduced_motion

func play(hit: HitData, target: Variant) -> bool:
	if hit == null or not is_finite(hit.damage) or hit.damage <= 0.0:
		return false
	if not is_instance_valid(hit.source) or not hit.source is Player or not (hit.source as Player).is_inside_tree():
		return false
	if not is_instance_valid(target) or not target is Node3D or target is Player or not target.is_inside_tree():
		return false
	if not is_instance_valid(_world) or not _world.is_inside_tree():
		return false
	var center: Vector3 = target.get_combat_center() if target.has_method(&"get_combat_center") else target.global_position + Vector3.UP
	if hit.contact_context != null and hit.contact_context.has_world_point and hit.contact_context.world_point.is_finite():
		center = hit.contact_context.world_point
	if not center.is_finite():
		return false
	var key: int = target.get_instance_id()
	var now: int = clock.call()
	_numbers = effect_nodes()
	for index in range(_numbers.size() - 1, -1, -1):
		var existing: Node3D = _numbers[index]
		if existing.target_id == key and now - existing.last_hit_msec <= merge_window * 1000.0 and now - existing.created_msec <= max_group_seconds * 1000.0 and existing.merge_anchor.distance_to(center) <= merge_distance:
			if existing.merge_damage(hit.damage, now):
				return true
			break
	var count: int = _target_counts.get(key, 0)
	if not _target_counts.has(key) and _target_counts.size() >= TARGET_HISTORY_LIMIT:
		_target_counts.erase(_target_counts.keys()[0])
	_target_counts[key] = (count + 1) % 2
	var side := 1.0 if count == 0 else -1.0
	var right := Vector3.RIGHT
	var camera := _world.get_viewport().get_camera_3d()
	if camera != null:
		right = camera.global_basis.x.normalized()
	_numbers = effect_nodes()
	while _numbers.size() >= maxi(1, max_live_numbers):
		var oldest: Node3D = _numbers.pop_front()
		oldest.queue_free()
	var number := EFFECT.new()
	number.white_damage = white_damage
	number.orange_damage = orange_damage
	number.maximum_scale = maximum_scale
	number.orange_color = orange_color
	number.fill_opacity = fill_opacity
	number.target_id = key
	number.last_hit_msec = now
	number.created_msec = now
	number.merge_anchor = center
	_world.add_child(number)
	number.configure(hit.damage, center + Vector3.UP * center_offset, right, side, lifetime, rise, lateral_arc, _reduced_motion, text_font_size, text_pixel_size)
	_numbers.append(number)
	_merge_screen_overlaps()
	return true

func _process(_delta: float) -> void:
	_merge_screen_overlaps()

func _merge_screen_overlaps() -> void:
	if not is_instance_valid(_world):
		return
	var camera := _world.get_viewport().get_camera_3d()
	if camera == null:
		return
	_numbers = effect_nodes()
	var screen_rects: Dictionary = {}
	# Oldest label keeps its world anchor; consumed labels never reappear.
	# Restart after every merge because a larger total can overlap another label.
	var changed := true
	while changed:
		changed = false
		for i in _numbers.size():
			var first: Label3D = _numbers[i]
			var first_id: int = first.get_instance_id()
			if not screen_rects.has(first_id):
				screen_rects[first_id] = _screen_rect(first, camera)
			var first_rect: Rect2 = screen_rects[first_id]
			if not first_rect.has_area():
				continue
			for j in range(i + 1, _numbers.size()):
				var other: Label3D = _numbers[j]
				var other_id: int = other.get_instance_id()
				if not screen_rects.has(other_id):
					screen_rects[other_id] = _screen_rect(other, camera)
				var other_rect: Rect2 = screen_rects[other_id]
				if not other_rect.has_area() or not first_rect.intersects(other_rect):
					continue
				if not first.merge_number(other):
					continue
				other.hide()
				other.queue_free()
				_numbers.remove_at(j)
				screen_rects.erase(other_id)
				screen_rects.erase(first_id)
				changed = true
				break
			if changed:
				break

func _screen_rect(number: Label3D, camera: Camera3D) -> Rect2:
	if not number.visible or camera.is_position_behind(number.global_position):
		return Rect2()
	var bounds := number.get_aabb()
	var size_factor := 1.0
	if number.fixed_size:
		if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
			size_factor = 1.0 / camera.get_camera_projection().y.y
		else:
			size_factor = -camera.to_local(number.global_position).z
	var right := camera.global_basis.x * number.scale.x * size_factor
	var up := camera.global_basis.y * number.scale.y * size_factor
	var rect := Rect2()
	for i in 4:
		var x := bounds.position.x + (bounds.size.x if i % 2 else 0.0)
		var y := bounds.position.y + (bounds.size.y if i >= 2 else 0.0)
		var point := camera.unproject_position(number.global_position + right * x + up * y)
		if not point.is_finite():
			return Rect2()
		rect = Rect2(point, Vector2.ZERO) if i == 0 else rect.expand(point)
	return rect

func effect_nodes() -> Array[Node3D]:
	var live: Array[Node3D] = []
	for number in _numbers:
		if is_instance_valid(number) and not number.is_queued_for_deletion():
			live.append(number)
	return live

func clear_level() -> void:
	for number in _numbers:
		if is_instance_valid(number):
			number.queue_free()
	_numbers.clear()
	_target_counts.clear()

func _exit_tree() -> void:
	clear_level()
