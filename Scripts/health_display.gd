extends Node

const WEAKENING_INDICATOR_SCENE := preload("res://Scenes/Presentation/EnemyWeakeningIndicator.tscn")

@onready var gauge := $MeshInstance3D
var material: ShaderMaterial

const FILL_DURATION := 0.15
const DAMAGE_HOLD := 0.35
const DAMAGE_DRAIN := 0.30
const IDLE_HIDE := 10.0

var idle_time := INF
var _alpha := -1.0
var _fill := 1.0
var _target_fill := 1.0
var _fill_from := 1.0
var _fill_elapsed := FILL_DURATION
var _damage_fill := 1.0
var _damage_from := 1.0
var _damage_elapsed := DAMAGE_HOLD + DAMAGE_DRAIN
var _has_damage := false
var _healing := false
var weakening_indicator: Node3D

func _ready() -> void:
	var base_mat = gauge.get_active_material(0)
	if base_mat is ShaderMaterial:
		material = base_mat.duplicate() as ShaderMaterial
		gauge.set_surface_override_material(0, material)
	var health := get_parent().get_node_or_null("HealthComponent") as HealthComponent
	if health != null and not health.died.is_connected(_on_health_component_died):
		health.died.connect(_on_health_component_died)
	var owner := get_parent()
	if owner != null and owner.has_method("get_weakening_state"):
		weakening_indicator = WEAKENING_INDICATOR_SCENE.instantiate() as Node3D
		weakening_indicator.name = "EnemyWeakeningIndicator"
		add_child(weakening_indicator)
		weakening_indicator.call("bind", owner.call("get_weakening_state"), gauge)
		call_deferred("_apply_status_accessibility")
	_write_fill()
	_update_visibility()

func _exit_tree() -> void:
	if is_instance_valid(weakening_indicator):
		weakening_indicator.call("clear")
	weakening_indicator = null

func set_weakening_accessibility(reduced_motion: bool, flash_strength: float) -> void:
	if is_instance_valid(weakening_indicator):
		weakening_indicator.call("set_accessibility", reduced_motion, flash_strength)

func _apply_status_accessibility() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	for director in tree.get_nodes_in_group("feedback_directors"):
		if is_instance_valid(director) and director.has_method("apply_status_accessibility"):
			director.call("apply_status_accessibility", get_parent())
			return


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var _probe := ScriptCostProbe.start()
	_process_body(delta)
	ScriptCostProbe.stop(&"enemy.health_display", _probe)

func _process_body(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		return
	idle_time += delta
	if _fill_elapsed < FILL_DURATION or (not _healing and _damage_elapsed < DAMAGE_HOLD + DAMAGE_DRAIN):
		_fill_elapsed = minf(_fill_elapsed + delta, FILL_DURATION)
		_fill = lerpf(_fill_from, _target_fill, _fill_elapsed / FILL_DURATION)
		if _healing:
			_damage_fill = _fill
		else:
			_damage_elapsed = minf(_damage_elapsed + delta, DAMAGE_HOLD + DAMAGE_DRAIN)
			var drain := clampf((_damage_elapsed - DAMAGE_HOLD) / DAMAGE_DRAIN, 0.0, 1.0)
			_damage_fill = maxf(_fill, lerpf(_damage_from, _target_fill, drain))
		_write_fill()
	_update_visibility()

func _write_fill() -> void:
	if material == null:
		return
	material.set_shader_parameter("height", _fill)
	material.set_shader_parameter("damage_height", _damage_fill)

func _update_visibility() -> void:
	var target := 0.0 if idle_time > IDLE_HIDE else 1.0
	# Hide only the mesh: the sibling weakening indicator remains independent.
	if is_instance_valid(gauge):
		gauge.visible = target > 0.0
	set_process(target > 0.0 or _fill_elapsed < FILL_DURATION or (not _healing and _damage_elapsed < DAMAGE_HOLD + DAMAGE_DRAIN))
	if material != null and target != _alpha:
		_alpha = target
		material.set_shader_parameter("alp", target)
	

func _on_health_component_health_changed(amount: float, _curr_health: float, percentage: float) -> void:
	if not is_finite(percentage):
		return
	var next_fill := clampf(percentage, 0.0, 1.0)
	# Enemy.setup can heal by a negative amount when lowering max health.
	# A full-health setup signal must still leave the new bar hidden.
	if not _has_damage and (amount >= 0.0 or next_fill >= _target_fill):
		_fill = next_fill
		_fill_from = next_fill
		_target_fill = next_fill
		_damage_fill = next_fill
		_damage_from = next_fill
		_write_fill()
		return
	_fill_from = _fill
	_fill_elapsed = 0.0
	_target_fill = next_fill
	_healing = amount > 0.0
	if _healing:
		_damage_fill = _fill
		_damage_from = _fill
	elif amount < 0.0:
		_has_damage = true
		idle_time = 0.0
		_damage_from = maxf(_damage_fill, _fill)
		_damage_elapsed = 0.0
	_write_fill()
	_update_visibility()

func _on_health_component_died(amount: float) -> void:
	_on_health_component_health_changed(-absf(amount), 0.0, 0.0)
