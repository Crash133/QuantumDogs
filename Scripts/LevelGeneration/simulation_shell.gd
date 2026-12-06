class_name SimulationShell
extends Node3D

## Profundidade em que o mundo está totalmente "despedaçado".
const FINAL_DEPTH := 8

@export var void_shader: Shader
@export var matrix_shader: Shader
## Tamanho interno do cubo preto, em metros. Precisa envolver a arena e a câmera.
@export var arena_size: Vector3 = Vector3(120, 60, 120)
## O preto nunca some por completo, nem na profundidade final.
@export_range(0.0, 1.0, 0.01) var max_dissolve: float = 0.4
@export var transition_seconds: float = 2.0

var _void_mat: ShaderMaterial
var _matrix_mat: ShaderMaterial
var _tween: Tween

func _ready() -> void:
	#if void_shader == null or matrix_shader == null:
	#	push_error("SimulationShell precisa dos dois shaders")
	#	return
	# Cubo de código atrás, ligeiramente maior; o preto fica na frente.
	_matrix_mat = _make_shell("MatrixShell", matrix_shader, arena_size * 1.05)
	_void_mat = _make_shell("VoidShell", void_shader, arena_size)
	set_depth(0, true)

func _make_shell(shell_name: String, shader: Shader, size: Vector3) -> ShaderMaterial:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var inst := MeshInstance3D.new()
	inst.name = shell_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = 16384.0 # Evita sumir por culling.
	add_child(inst)
	return mat

## Chame a cada estágio novo (e com 0 ao reiniciar a run).
func set_depth(depth: int, instant: bool = false) -> void:
	if _void_mat == null:
		return
	var progress := clampf(float(depth) / float(FINAL_DEPTH), 0.0, 1.0)
	var target := pow(progress, 0.75) * max_dissolve
	var matrix_intensity := lerpf(0.3, 1.0, progress)
	if _tween != null:
		_tween.kill()
	if instant or depth <= 0:
		_void_mat.set_shader_parameter("dissolve", target)
		_matrix_mat.set_shader_parameter("intensity", matrix_intensity)
		return
	var current: float = _void_mat.get_shader_parameter("dissolve")
	# Glitch: o mundo "falha" um pouco além e assenta no valor novo.
	var overshoot := minf(target + 0.12, 1.0)
	_tween = create_tween()
	_tween.tween_method(_set_dissolve, current, overshoot, 0.15)
	_tween.tween_method(_set_dissolve, overshoot, target, transition_seconds) \
		.set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_matrix_mat, "shader_parameter/intensity", matrix_intensity, transition_seconds)

func _set_dissolve(value: float) -> void:
	_void_mat.set_shader_parameter("dissolve", value)
