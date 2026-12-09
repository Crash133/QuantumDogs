extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://Scenes/Enemies/EliteEnemy.tscn") as PackedScene
	var first := packed.instantiate() as Enemy
	var role := first.get_node("RoleController")
	if role.get("size_in_player_heights") == null:
		first.free()
		push_error("Elite size must be configurable in the Inspector")
		quit(1)
		return
	var manager := HitManagerNode.new()
	root.add_child(manager)
	var catalog := EnemyCatalog.new()
	var shared := catalog.get_definition(&"elite")
	first.setup(shared, null)
	root.add_child(first)
	var second := packed.instantiate() as Enemy
	second.get_node("RoleController").set("size_in_player_heights", 1.5)
	second.setup(shared, null)
	root.add_child(second)
	var body := first.get_node("CollisionShape3D") as CollisionShape3D
	var smaller_body := second.get_node("CollisionShape3D") as CollisionShape3D
	_check(is_equal_approx(body.shape.height, 4.2), "Default elite must stand about three player heights tall")
	_check(is_equal_approx(smaller_body.shape.height, 2.1), "Inspector size must control the body height")
	_check(body.shape != smaller_body.shape, "Instances must own their collision shapes")
	_check(is_equal_approx(first.combat_hurtbox.height, body.shape.height), "Native hurtbox must match body height")
	_check(is_equal_approx(first.combat_hurtbox.global_position.y, 2.1), "Native hurtbox must remain grounded")
	_check(first.scale.is_equal_approx(Vector3.ONE), "Physics body transform must stay unscaled")
	var visual := first.get_node("RoleVisual") as Node3D
	var smaller_visual := second.get_node("RoleVisual") as Node3D
	_check(is_equal_approx(visual.scale.y, smaller_visual.scale.y * 2.0), "Model must follow Inspector size")
	_check(is_equal_approx(first.definition.attack.range_meters, second.definition.attack.range_meters * 2.0), "Attack reach must follow size")
	_check(is_equal_approx(shared.attack.range_meters, 2.0), "Scaling must not mutate the shared attack definition")
	var reach := first.definition.attack.range_meters
	first.setup(shared, null)
	_check(is_equal_approx(first.definition.attack.range_meters, reach), "Repeated setup must not compound scaling")
	first.setup(first.definition, null)
	_check(is_equal_approx(first.definition.attack.range_meters, reach), "Reapplying the private definition must not compound scaling")
	_check(is_equal_approx(role.hitbox.profile_size.x, first.definition.attack.shape_size.x), "Native attack volume must use the sized definition")
	var common := (load("res://Scenes/Enemies/CommonEnemy.tscn") as PackedScene).instantiate() as Enemy
	root.add_child(common)
	_check(is_equal_approx(common.combat_hurtbox.height, 1.8), "Elite sizing must leave common enemy hurtboxes unchanged")
	_check(is_equal_approx((common.get_node("CollisionShape3D") as CollisionShape3D).shape.height, 0.6529541), "Elite sizing must leave the shared base collider unchanged")
	var collision_height: float = body.shape.height
	var bridge := first.get_node("AnimationBridge") as EnemyAnimationBridge
	bridge.clear()
	_check(is_equal_approx(visual.scale.y, smaller_visual.scale.y * 2.0), "Animation cleanup must preserve elite scale")
	_check(is_equal_approx(body.shape.height, collision_height), "Animation presentation must not resize collision")
	first.free()
	second.free()
	common.free()
	manager.free()
	if failures.is_empty():
		print("PASS: elite sizing, collision, native hurtbox, attack reach, resource isolation and animation reset")
	quit(0 if failures.is_empty() else 1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
