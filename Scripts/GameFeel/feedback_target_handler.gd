class_name FeedbackTargetHandler
extends Node
## Short model-only responses. Existing reaction animations own rotation and
## gameplay owns the body; this handler adds only a small RoleVisual offset.

const FLASH := preload("res://Shaders/Presentation/hit_flash.gdshader")
var clock: Callable = Time.get_ticks_msec
var _entries: Dictionary = {}
var _reduced_motion := false
var _flash_strength := 1.0

func set_accessibility(reduced_motion: bool, flash_strength: float) -> void:
	clear_level()
	_reduced_motion = reduced_motion
	_flash_strength = clampf(flash_strength, 0.0, 1.0)

func play(feedback: FeedbackRequest) -> bool:
	if not feedback.has_live_target() or not feedback.target is Node3D:
		return false
	var target := feedback.target as Node3D
	var key := target.get_instance_id()
	# Restore before replacing, so rapid hits never capture our own overlay or offset.
	if _entries.has(key):
		_restore(_entries[key])
		_entries.erase(key)
	var visual: Node3D = target.get_node_or_null("RoleVisual")
	var materials: Array[Dictionary] = []
	if _flash_strength > 0.0:
		for mesh in target.find_children("*", "MeshInstance3D", true, false):
			# Only the model, never health bars, warnings or attached impact effects.
			if visual != null and not visual.is_ancestor_of(mesh):
				continue
			var material := ShaderMaterial.new()
			material.shader = FLASH
			material.set_shader_parameter(&"strength", _flash_strength * 0.7)
			materials.append({&"mesh": weakref(mesh), &"previous": mesh.material_overlay, &"material": material})
			mesh.material_overlay = material
	var distance: float = feedback.visual.get(&"recoil", 0.0)
	var offset := Vector3.ZERO
	if not _reduced_motion and visual != null and distance > 0.0:
		var direction: Vector3 = feedback.visual.get(&"recoil_direction", Vector3.ZERO)
		offset = target.global_basis.inverse() * direction * distance
		visual.position += offset
	var entry := {&"materials": materials, &"visual": weakref(visual) if visual != null else null, &"offset": offset, &"start": int(clock.call()), &"hold": float(feedback.visual.get(&"flash_seconds", 0.05)), &"fade": float(feedback.visual.get(&"flash_fade_seconds", 0.035)), &"recoil": float(feedback.visual.get(&"recoil_seconds", 0.12))}
	if materials.is_empty() and offset.is_zero_approx():
		return false
	_entries[key] = entry
	return true

func _process(_delta: float) -> void:
	var now: int = clock.call()
	for key in _entries.keys():
		var entry: Dictionary = _entries[key]
		var elapsed := float(now - int(entry[&"start"])) / 1000.0
		var hold: float = entry[&"hold"]
		var fade: float = entry[&"fade"]
		var strength := 1.0 - clampf((elapsed - hold) / maxf(0.001, fade), 0.0, 1.0)
		for item in entry[&"materials"]:
			(item[&"material"] as ShaderMaterial).set_shader_parameter(&"strength", strength * _flash_strength * 0.7)
		var visual: Node3D = entry[&"visual"].get_ref() if entry[&"visual"] != null else null
		if is_instance_valid(visual):
			visual.position -= entry[&"offset"]
			var progress := clampf(elapsed / maxf(0.001, entry[&"recoil"]), 0.0, 1.0)
			var next_offset: Vector3 = entry.get(&"initial_offset", entry[&"offset"]) * pow(1.0 - progress, 2.0)
			if not entry.has(&"initial_offset"):
				entry[&"initial_offset"] = entry[&"offset"]
			entry[&"offset"] = next_offset
			visual.position += next_offset
		if elapsed >= maxf(hold + fade, entry[&"recoil"]):
			_restore(entry)
			_entries.erase(key)

func clear_level() -> void:
	for entry in _entries.values():
		_restore(entry)
	_entries.clear()

func _exit_tree() -> void:
	clear_level()

func _restore(entry: Dictionary) -> void:
	for item in entry[&"materials"]:
		var mesh: MeshInstance3D = item[&"mesh"].get_ref()
		if is_instance_valid(mesh) and mesh.material_overlay == item[&"material"]:
			mesh.material_overlay = item[&"previous"]
	var visual: Node3D = entry[&"visual"].get_ref() if entry[&"visual"] != null else null
	if is_instance_valid(visual):
		visual.position -= entry[&"offset"]
