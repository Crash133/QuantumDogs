extends MeshInstance3D

## Nome do parâmetro no VisualShader (Float Parameter).
const INTENSITY_PARAM := &"intensity"

@export var fade_in: float = 0.15
@export var fade_out: float = 0.4
## Intensidade do aviso enquanto o Heat enche. 0 = efeito só durante o overheat.
@export_range(0.0, 1.0, 0.01) var warning_strength: float = 0.0

var player: Player
var _intensity := 0.0
var _mat: ShaderMaterial

func _ready() -> void:
	_mat = material_override as ShaderMaterial
	if _mat == null:
		_mat = get_active_material(0) as ShaderMaterial
	if _mat == null:
		push_error("%s precisa de um ShaderMaterial" % name)
		set_process(false)
		return
	# Cópia própria, para não gravar o valor no recurso compartilhado.
	_mat = _mat.duplicate() as ShaderMaterial
	material_override = _mat
	_mat.set_shader_parameter(INTENSITY_PARAM, 0.0)
	visible = false

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
		if player == null:
			return
	var heat := player.get_heat_meter()
	var target := 0.0
	if heat != null:
		if heat.is_staggered():
			target = 1.0
		else:
			target = warning_strength * heat.value / maxf(1.0, heat.maximum)
	var time := fade_in if target > _intensity else fade_out
	_intensity = move_toward(_intensity, target, delta / maxf(0.001, time))
	visible = _intensity > 0.001
	_mat.set_shader_parameter(INTENSITY_PARAM, _intensity)
