@tool
class_name MantisRam
extends CommittedAttackMovement
## A short, collision-resolved commitment; never target-homing or a teleport.

func _init() -> void:
	node_id = &"Ram"
	travel_distance = 0.8
	start_tick = 2
	end_tick = 8

func validate(weapon: WeaponData) -> Array[String]:
	var errors := super.validate(weapon)
	if travel_distance > 2.0:
		errors.append("Mantis Ram travel must be between 0 and 2 metres")
	return errors

func create_runtime(runtime_context: WeaponAbilityContext) -> WeaponAbilityRuntime:
	var runtime := MantisRamRuntime.new()
	runtime.configure(self, runtime_context)
	return runtime
