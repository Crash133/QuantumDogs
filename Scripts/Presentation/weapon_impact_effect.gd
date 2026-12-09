class_name WeaponImpactEffect
extends PresentationEffect
## Compact contact accents; the existing observer still owns full swing trails.
var motif: StringName = &"cut"

func configure_from_request(request: FeedbackRequest) -> void:
	super.configure_from_request(request)
	motif = request.visual.get(&"motif", &"cut")
	count = request.visual.get(&"count", 6)
	lifetime = request.visual.get(&"lifetime", 0.15)
	reveal_fraction = 0.12

func _build() -> void:
	_built = true
	var plane := Basis.IDENTITY
	if motif == &"rise":
		plane = Basis(Vector3.RIGHT, PI * 0.5)
	elif motif == &"fall":
		plane = Basis(Vector3.RIGHT, -PI * 0.5)
	var fan := 95.0 if motif in [&"cut", &"rise", &"fall"] else 320.0
	if motif == &"thrust":
		fan = 30.0
	for i in count:
		var fraction := float(i) / float(maxi(1, count - 1))
		var angle := deg_to_rad(lerpf(-fan * 0.5, fan * 0.5, fraction))
		var direction := Vector3(sin(angle), 0, -cos(angle))
		var length := size * (0.55 + 0.45 * float((i * 7) % 5) / 4.0)
		_add(_strip(direction * size * 0.06, direction * length, width), _ribbon(), plane)
	if motif in [&"circle", &"drill"]:
		_add(_arc_mesh(size * 0.55, width * 0.8, 240.0), _ribbon())
	if motif == &"slam":
		# A short vertical shard gives the otherwise ground-plane burst a downward accent.
		_add(_strip(Vector3(0, size * 0.45, 0), Vector3.ZERO, width * 1.5), _ribbon())

func _process(delta: float) -> void:
	super._process(delta)
	if _done or reduced_motion:
		return
	var progress := clampf(_time / maxf(0.001, lifetime), 0.0, 1.0)
	for child in get_children():
		if child is MeshInstance3D:
			child.scale = Vector3.ONE * lerpf(0.8, 1.12, progress)
	if motif == &"drill":
		rotate_y(delta * 6.0)
