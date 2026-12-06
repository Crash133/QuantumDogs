extends Node3D

## Explosion for a successful execution shockwave. Presentation only: it has no
## collision shapes, gameplay scripts, or global time effects.

## How long the effect lives before it is removed. Match it to the explosion's longest particle.
@export_range(0.05, 10.0, 0.01, "suffix:s") var lifetime_seconds: float = 1.5
## Radius, in meters, that the explosion covers at scale 1. Adjust it until it looks right.
@export_range(0.1, 20.0, 0.1, "suffix:m") var native_radius: float = 2.0

@onready var nuke: Node3D = $VFXNukeExplosion_01

var _elapsed := 0.0
var _radius := 4.0

func configure(radius: float) -> void:
	_radius = maxf(0.0, radius)
	if is_node_ready():
		_apply_scale()

func _ready() -> void:
	_apply_scale()
	# The Binbun controller exposes "emitting"; harmless if the property does not exist.
	if nuke != null and "emitting" in nuke:
		nuke.set("emitting", true)

func _process(delta: float) -> void:
	_elapsed += maxf(0.0, delta)
	if _elapsed >= lifetime_seconds:
		queue_free()

func _apply_scale() -> void:
	if nuke == null:
		return
	var factor := maxf(0.01, _radius / maxf(0.01, native_radius))
	nuke.scale = Vector3.ONE * factor
