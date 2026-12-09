class_name CombatGatherReaction
extends RefCounted

# Movement-only lease. Damage/Heat/events still belong to HitResolver.
var provider: Node
var speed: float = 0.0

func begin(owner_node: Node, units_per_second: float) -> void:
	provider = owner_node
	speed = maxf(0.0, units_per_second)

func active() -> bool:
	return is_instance_valid(provider) and provider.is_gathering()

func velocity_at(position: Vector3, delta: float, flying: bool = false) -> Vector3:
	if not active() or delta <= 0.0:
		return Vector3.ZERO
	var offset: Vector3 = provider.gather_position() - position
	if not flying or not provider.has_method("gather_pulls_flying") or not provider.gather_pulls_flying():
		offset.y = 0.0
	var pull_speed := float(provider.gather_speed_at(position)) if provider.has_method("gather_speed_at") else speed
	return offset.limit_length(maxf(0.0, pull_speed) * delta) / delta

func release(owner_node: Node) -> bool:
	if provider != owner_node:
		return false
	provider = null
	return true
