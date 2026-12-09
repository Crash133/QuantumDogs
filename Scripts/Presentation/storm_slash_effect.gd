extends PresentationEffect
## Crossing spatial cuts distributed through a sphere, followed by a closing burst.

var _starts: Array[float] = []

func configure_from_request(request: FeedbackRequest) -> void:
	super.configure_from_request(request)
	lifetime = float(request.visual.get(&"lifetime", 0.6))

func _build() -> void:
	_built = true
	_starts.clear()
	for i in 50:
		var closing := i >= 42
		var latitude := lerpf(-0.85, 0.85, float((i * 11) % 49) / 48.0)
		var azimuth := float(i) * 2.399963
		var normal := Vector3(sqrt(1.0 - latitude * latitude) * cos(azimuth), latitude, sqrt(1.0 - latitude * latitude) * sin(azimuth))
		var tangent := normal.cross(Vector3.UP).normalized()
		var plane := Basis(tangent, normal, tangent.cross(normal)).orthonormalized()
		plane = plane * Basis(Vector3.UP, float(i) * 1.7)
		var radius_fraction := 0.92 if closing else lerpf(0.42, 0.93, float((i * 7) % 13) / 12.0)
		var arc_radius := size * radius_fraction
		var offset := normal * size * sqrt(1.0 - radius_fraction * radius_fraction) * sin(float(i) * 1.31) * 0.75
		var material := _slash(1.0 if closing else 0.9, 2.4)
		material.set_shader_parameter(&"symmetric", true)
		material.set_shader_parameter(&"flow_speed", 0.0)
		var cut_width := width * (1.25 if closing else 1.0)
		var mesh := _arc_mesh(arc_radius, cut_width, 150.0) if i % 3 == 0 else _strip(Vector3(-arc_radius, 0, 0), Vector3(arc_radius, 0, 0), cut_width)
		_add(mesh, material, plane, offset)
		_starts.append(lifetime * (0.75 if closing else float(i) / 56.0))

func _process(delta: float) -> void:
	if _done:
		return
	_time += delta
	if _time >= lifetime:
		release()
		return
	for i in _materials.size():
		var material := _materials[i]
		if reduced_motion:
			# A steady handful of cuts communicates the extent without flickering.
			material.set_shader_parameter(&"reveal", 1.0 if i % 4 == 0 else 0.0)
			material.set_shader_parameter(&"fade", smoothstep(lifetime * 0.55, lifetime, _time))
		else:
			var age := _time - _starts[i]
			var cut_life := lifetime * 0.33
			material.set_shader_parameter(&"reveal", clampf(age / (cut_life * 0.25), 0.0, 1.0))
			material.set_shader_parameter(&"fade", smoothstep(cut_life * 0.3, cut_life, age))
