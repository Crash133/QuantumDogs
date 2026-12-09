@tool
class_name CommittedAttackMovement
extends WeaponAbility
## A bounded actor-relative burst. It never homes, teleports or owns collision.

@export var node_id: StringName = &"Lunge"
@export_range(0.1, 4.0, 0.05, "suffix:m") var travel_distance: float = 2.0
@export_range(0, 3600, 1, "suffix:ticks @60Hz") var start_tick: int = 4
@export_range(1, 3600, 1, "suffix:ticks @60Hz") var end_tick: int = 12

func validate(weapon: WeaponData) -> Array[String]:
	var errors: Array[String] = []
	var node := weapon.graph.get_node(node_id) if weapon != null and weapon.graph != null else null
	if node == null or start_tick < 0 or end_tick <= start_tick or end_tick >= node.duration_ticks:
		errors.append("Committed movement needs a bounded window inside '%s'" % node_id)
	if not is_finite(travel_distance) or travel_distance <= 0.0 or travel_distance > 4.0:
		errors.append("Committed movement travel must be between 0 and 4 metres")
	return errors

func create_runtime(runtime_context: WeaponAbilityContext) -> WeaponAbilityRuntime:
	var runtime := CommittedAttackMovementRuntime.new()
	runtime.configure(self, runtime_context)
	return runtime
