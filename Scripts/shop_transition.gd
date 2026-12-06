class_name ShopTransition
extends MeshInstance3D

@export var shader: Shader
@export var cover_seconds: float = 0.9
@export var reveal_seconds: float = 0.7

var _mat: ShaderMaterial
var _tween: Tween
var _progress := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("shop_transition")
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.render_priority = 100 # Desenha por cima do efeito de overheat.
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	_set_progress(0.0)

## Cobre a tela (entrada da loja).
func cover() -> void:
	print(get_tree().paused)
	_mat.set_shader_parameter("reveal", false)
	_animate(1.0, cover_seconds)

## Descobre a tela (saída da loja / nível novo).
func reveal(instant: bool = false) -> void:
	_mat.set_shader_parameter("reveal", true)
	if instant:
		_animate(0.0, 0.0)
	else:
		_animate(0.0, reveal_seconds)

func _animate(target: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	if seconds <= 0.0:
		_set_progress(target)
		return
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_method(_set_progress, _progress, target, seconds * absf(target - _progress))

func _set_progress(value: float) -> void:
	_progress = value
	visible = value > 0.0 # Não renderiza nada quando fora da transição.
	_mat.set_shader_parameter("progress", value)
