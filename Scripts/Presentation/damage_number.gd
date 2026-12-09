extends Label3D
## Detached presentation snapshot: never retains the struck actor.

var side := 1.0
var base_scale := 1.0
var lifetime := 0.8
var rise := 0.65
var lateral := 0.45
var reduced_motion := false
var total_damage := 0.0
var target_id := 0
var last_hit_msec := 0
var created_msec := 0
var merge_anchor := Vector3.ZERO
var white_damage := 10.0
var orange_damage := 50.0
var maximum_scale := 1.5
var orange_color := Color(1.0, 0.42, 0.06)
var fill_opacity := 0.8
const GLASS_SHADER := preload("res://Shaders/Presentation/damage_glass.gdshader")
var _glass_material: ShaderMaterial
var _glass_mesh: MeshInstance3D
var _mask_viewport: SubViewport
var _mask_label: Label
var _mask_text := ""
var _glass_bounds := AABB()
var _target_scale := 1.0
var _target_color := Color.WHITE
var _motion_age := 0.0
var _pop_age := 0.0
var _age := 0.0
var _origin := Vector3.ZERO
var _right := Vector3.RIGHT

func configure(amount: float, at: Vector3, screen_right: Vector3, direction: float, seconds: float, upward: float, sideways: float, motion_reduced: bool, text_size: int, pixels: float) -> void:
	total_damage = amount
	_update_total()
	font_size = text_size
	pixel_size = pixels
	outline_size = 10
	outline_modulate = Color(0.035, 0.045, 0.06, 1.0)
	modulate = _target_color
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fixed_size = true
	no_depth_test = true
	shaded = false
	side = direction
	lifetime = maxf(seconds, 0.1)
	rise = upward
	lateral = sideways
	reduced_motion = motion_reduced
	base_scale = _target_scale
	_origin = at
	_right = screen_right
	global_position = _origin
	_update_visual()

func _process(delta: float) -> void:
	_age += delta
	_motion_age += delta
	_pop_age += delta
	if _age >= lifetime:
		queue_free()
		return
	base_scale = lerpf(base_scale, _target_scale, 1.0 - exp(-delta * 18.0))
	modulate = modulate.lerp(_target_color, 1.0 - exp(-delta * 18.0))
	_update_visual()

func merge_damage(amount: float, now_msec: int) -> bool:
	var summed := total_damage + amount
	if not is_finite(summed):
		return false
	total_damage = summed
	last_hit_msec = now_msec
	_age = 0.0
	_pop_age = 0.0
	_update_total()
	_update_visual()
	return true

func merge_number(other: Label3D) -> bool:
	# An incoming hit is new, but an existing label has already spent some life.
	var youngest_age := _age
	var youngest_lifetime := lifetime
	if float(other.get("_age")) < youngest_age:
		youngest_age = float(other.get("_age"))
		youngest_lifetime = float(other.get("lifetime"))
	if not merge_damage(float(other.get("total_damage")), maxi(last_hit_msec, int(other.get("last_hit_msec")))):
		return false
	_age = youngest_age
	lifetime = youngest_lifetime
	_update_visual()
	return true

func _update_total() -> void:
	text = "%.0f" % roundf(total_damage)
	var weight := smoothstep(white_damage, maxf(orange_damage, white_damage + 0.01), total_damage)
	_target_color = Color.WHITE.lerp(orange_color, weight)
	_target_scale = lerpf(1.0, maximum_scale, weight)

func _update_visual() -> void:
	var progress := clampf(_age / lifetime, 0.0, 1.0)
	var alpha := 1.0 - smoothstep(0.55, 1.0, progress)
	# Label3D draws only the opaque contour; the separate masked surface gives
	# the interior a uniform translucent white-to-orange tint.
	modulate.a = 0.0
	outline_modulate.a = 1.0
	# Travel is bounded independently of refreshed readability time.
	var travel := clampf(_motion_age / lifetime, 0.0, 1.0)
	global_position = _origin + Vector3.UP * rise * travel
	var size := base_scale
	if not reduced_motion:
		global_position += _right * side * lateral * sin(travel * PI * 0.5)
		# Brief overshoot settles before the readable hold, then shrinks away.
		var pop := sin(clampf(_pop_age / 0.16, 0.0, 1.0) * PI) * 0.14
		size *= (1.0 + pop) * lerpf(1.0, 0.75, smoothstep(0.65, 1.0, progress))
	scale = Vector3.ONE * size
	_sync_glass(fill_opacity * alpha)

func glass_fill_alpha() -> float:
	return float(_glass_material.get_shader_parameter(&"fill_opacity")) if _glass_material != null else 0.0

func _sync_glass(alpha: float) -> void:
	var bounds := get_aabb()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	if _glass_mesh == null:
		_mask_viewport = SubViewport.new()
		_mask_viewport.name = "GlassGlyphMask"
		_mask_viewport.disable_3d = true
		_mask_viewport.transparent_bg = true
		add_child(_mask_viewport)
		_mask_label = Label.new()
		_mask_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mask_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_mask_label.add_theme_color_override(&"font_color", Color.WHITE)
		_mask_label.add_theme_constant_override(&"outline_size", 0)
		_mask_label.add_theme_font_override(&"font", font if font != null else ThemeDB.fallback_font)
		_mask_label.add_theme_font_size_override(&"font_size", font_size)
		_mask_viewport.add_child(_mask_label)
		_glass_material = ShaderMaterial.new()
		_glass_material.shader = GLASS_SHADER
		_glass_material.render_priority = 1
		_glass_material.set_shader_parameter(&"glyph_mask", _mask_viewport.get_texture())
		_glass_mesh = MeshInstance3D.new()
		_glass_mesh.name = "ClearGlassFill"
		_glass_mesh.material_override = _glass_material
		_glass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glass_mesh)
		_glass_mesh.top_level = true
	if _mask_text != text or not _glass_bounds.is_equal_approx(bounds):
		_mask_text = text
		_glass_bounds = bounds
		_mask_viewport.size = Vector2i(clampi(ceili(bounds.size.x / pixel_size), 2, 1024), clampi(ceili(bounds.size.y / pixel_size), 2, 256))
		_mask_label.size = Vector2(_mask_viewport.size)
		_mask_label.text = text
		# Cache the static mask until this number's total changes.
		_mask_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		var quad := QuadMesh.new()
		quad.size = Vector2(bounds.size.x, bounds.size.y)
		_glass_mesh.mesh = quad
	_glass_material.set_shader_parameter(&"fill_opacity", alpha)
	_glass_material.set_shader_parameter(&"tint_color", Color(modulate.r, modulate.g, modulate.b, 1.0))
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_glass_mesh.hide()
		return
	var depth := -camera.to_local(global_position).z
	_glass_mesh.visible = depth > camera.near and visible
	var projection_scale := 1.0
	if fixed_size:
		projection_scale = 1.0 / camera.get_camera_projection().y.y if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else depth
	var glass_basis := camera.global_basis.orthonormalized().scaled(scale * projection_scale)
	_glass_mesh.global_transform = Transform3D(glass_basis, global_position + glass_basis * bounds.get_center())
