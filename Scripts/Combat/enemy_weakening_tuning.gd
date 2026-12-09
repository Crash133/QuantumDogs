class_name EnemyWeakeningTuning
extends Resource

@export_range(0.0, 1.0, 0.005) var damage_bonus_per_hit: float = 0.05
@export_range(0.0, 1.0, 0.01) var maximum_damage_bonus: float = 0.25
@export_range(0.0, 30.0, 0.1, "suffix:s") var expiry_seconds: float = 2.0

func validate() -> Array[String]:
	var errors: Array[String] = []
	if not is_finite(damage_bonus_per_hit) or damage_bonus_per_hit <= 0.0:
		errors.append("damage_bonus_per_hit must be finite and positive")
	if not is_finite(maximum_damage_bonus) or maximum_damage_bonus <= 0.0:
		errors.append("maximum_damage_bonus must be finite and positive")
	if not is_finite(expiry_seconds) or expiry_seconds <= 0.0:
		errors.append("expiry_seconds must be finite and positive")
	return errors
