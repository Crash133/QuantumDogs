class_name EliteEnemyController
extends EnemyRoleController

## Relative to Lace's default ~1.4 m height. Set this on EliteEnemy's
## RoleController in the Inspector before running; 3.0 gives a ~4.2 m elite.
## Sizes the model, collision, combat hurtbox and attack reach together.
@export_range(0.5, 6.0, 0.1) var size_in_player_heights: float = 3.0

const PLAYER_REFERENCE_HEIGHT := 1.4
const MODEL_REFERENCE_HEIGHT := 1.9156481
const COMBAT_REFERENCE_HEIGHT := 1.8

var _source_definition: EnemyDefinition
var _sized_definition: EnemyDefinition

func _ready() -> void:
	_apply_size()
	super._ready()

func setup(new_enemy: Enemy, new_definition: EnemyDefinition, new_player: Node3D) -> void:
	# Definitions are shared by spawned enemies. Scale a private copy, and do
	# not multiply again when the parent's definition is reapplied.
	if new_definition != _sized_definition:
		_source_definition = new_definition
	if _source_definition == null:
		super.setup(new_enemy, null, new_player)
		return
	_sized_definition = _source_definition.duplicate() as EnemyDefinition
	var factor := _height() / COMBAT_REFERENCE_HEIGHT
	_sized_definition.engagement_range *= factor
	if _source_definition.attack != null:
		_sized_definition.attack = _source_definition.attack.duplicate() as EnemyAttackDefinition
		_sized_definition.attack.range_meters *= factor
		_sized_definition.attack.shape_size *= factor
	new_enemy.definition = _sized_definition
	super.setup(new_enemy, _sized_definition, new_player)

func _height() -> float:
	return clampf(size_in_player_heights, 0.5, 6.0) * PLAYER_REFERENCE_HEIGHT

func _apply_size() -> void:
	var body := get_parent() as Enemy
	if body == null:
		return
	var height := _height()
	var factor := height / COMBAT_REFERENCE_HEIGHT
	var visual := body.get_node_or_null("RoleVisual") as Node3D
	if visual != null:
		# Preserve the model's authored 180-degree facing correction. This runs
		# before AnimationBridge captures the visual's resting basis.
		visual.scale = Vector3.ONE * (height / MODEL_REFERENCE_HEIGHT)
	body.combat_hurtbox_radius *= factor
	body.combat_hurtbox_height = height
	body.combat_hurtbox_center_height = height * 0.5
	var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_resize_capsule(collision, body.combat_hurtbox_radius, height)
	if collision != null:
		collision.position = Vector3.UP * height * 0.5
	var legacy := body.get_node_or_null("Hurtbox") as Area3D
	if legacy != null:
		legacy.position = Vector3.UP * height * 0.5
		var legacy_shape := legacy.get_node_or_null("CollisionShape3D2") as CollisionShape3D
		_resize_capsule(legacy_shape, body.combat_hurtbox_radius, height)
		if legacy_shape != null:
			legacy_shape.position = Vector3.ZERO
	var execution_center := body.get_node_or_null("ExecutionCenter") as Node3D
	if execution_center != null:
		execution_center.position.y = height * 0.5
	var health_display := body.get_node_or_null("HealthDisplay") as Node3D
	if health_display != null:
		health_display.position.y += height - COMBAT_REFERENCE_HEIGHT

func _resize_capsule(collision: CollisionShape3D, radius: float, height: float) -> void:
	if collision == null or not collision.shape is CapsuleShape3D:
		return
	var capsule := collision.shape.duplicate() as CapsuleShape3D
	# Each instance owns its shape; keep CharacterBody3D at unit scale.
	capsule.radius = radius
	capsule.height = height
	collision.shape = capsule
