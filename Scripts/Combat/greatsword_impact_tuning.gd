class_name GreatswordImpactTuning
extends Resource

## Starting values for the Greatsword-specific captured reaction policy.
## Damage and heat remain authored on each HitSpec.
@export_range(0.0, 8.0, 0.1, "suffix:m/s") var starter_forward_speed: float = 4.0
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var finisher_radial_speed: float = 11.5
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var fissure_forward_speed: float = 11.5
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var fissure_upward_speed: float = 6.0
@export_range(0.0, 12.0, 0.1, "suffix:m/s") var maximum_horizontal_speed: float = 11.5
