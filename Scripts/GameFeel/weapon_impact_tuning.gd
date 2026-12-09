class_name WeaponImpactTuning
extends Resource
## Presentation only. Move names come from the captured contact, never from a
## controller which may already have advanced to its next attack.

@export_group("Target response")
@export var flash_seconds: float = 0.05
@export var flash_fade_seconds: float = 0.035
@export var recoil_seconds: float = 0.12
@export var mantis_recoil: float = 0.025
@export var saber_recoil: float = 0.035
@export var lance_recoil: float = 0.045
@export var sword_recoil: float = 0.06
@export_group("Contact size")
@export var mantis_size: float = 0.32
@export var saber_size: float = 0.48
@export var lance_size: float = 0.55
@export var sword_size: float = 0.8

func supports(hit: HitData) -> bool:
	return hit != null and hit.contact_context != null and hit.contact_context.melee and hit.weapon_id in [&"mantis_blades", &"saber", &"rocket_lance", &"greatsword"]

func configure(feedback: FeedbackRequest, hit: HitData) -> void:
	var contact := hit.contact_context
	var move := contact.move_id
	feedback.cue_id = &"weapon_impact"
	feedback.variant_id = hit.weapon_id
	if hit.weapon_id == &"greatsword" and move == &"Slam Ground":
		feedback.variant_id = &"greatsword/slam_ground"
	if contact.has_world_point and contact.world_point.is_finite():
		feedback.set_world_position(contact.world_point)
	elif feedback.target is Node3D and feedback.target.has_method("get_combat_center"):
		feedback.set_world_position(feedback.target.call("get_combat_center"))
	var facing := Vector3.FORWARD
	if feedback.source is Node3D and feedback.target is Node3D:
		var offset: Vector3 = feedback.target.global_position - feedback.source.global_position
		if offset.length_squared() > 0.0001:
			facing = offset.normalized()
	feedback.direction = facing
	# Sweeping sparks follow the actual captured weapon motion when available.
	if contact.has_previous_hitbox_transform and contact.has_hitbox_transform:
		var sweep := contact.hitbox_transform.origin - contact.hitbox_previous_transform.origin
		if sweep.is_finite() and sweep.length_squared() > 0.0001:
			feedback.direction = sweep.normalized()
	var visual := {&"motif": &"cut", &"count": 6, &"width": 0.025, &"lifetime": 0.15, &"flash_seconds": flash_seconds, &"flash_fade_seconds": flash_fade_seconds, &"recoil_seconds": recoil_seconds, &"recoil_direction": facing}
	match hit.weapon_id:
		&"mantis_blades":
			visual.merge({&"size": mantis_size, &"core_color": Color(0.8, 1.0, 0.95), &"edge_color": Color(0.1, 0.9, 0.65), &"recoil": mantis_recoil})
			if move in [&"Lunge", &"Left Stab", &"Right Stab", &"Ram"]:
				visual[&"motif"] = &"thrust"
			elif move == &"Uppercut":
				visual[&"motif"] = &"rise"
			elif move == &"Overhead Throw" and hit.reaction_outcome == &"overhead_throw":
				visual[&"motif"] = &"rise"
		&"saber":
			visual.merge({&"size": saber_size, &"core_color": Color(0.9, 0.95, 1.0), &"edge_color": Color(0.25, 0.6, 1.0), &"recoil": saber_recoil})
			if move == &"Up Slash":
				visual[&"motif"] = &"fall"
			elif move == &"Swipe Rise":
				visual[&"motif"] = &"rise"
			elif move == &"Storm@Pass":
				visual[&"motif"] = &"circle"
			elif move == &"Storm@L-Sweep":
				visual[&"motif"] = &"slam"
		&"rocket_lance":
			visual.merge({&"size": lance_size, &"core_color": Color(1.0, 0.95, 0.75), &"edge_color": Color(1.0, 0.4, 0.12), &"recoil": lance_recoil})
			match move:
				&"Lunge", &"Behind Stab": visual[&"motif"] = &"thrust"
				&"Fire": visual[&"motif"] = &"burst"
				&"Stoke": visual[&"motif"] = &"drill"
				&"Circle@Sweep", &"Circle@Stoke": visual[&"motif"] = &"circle"
				&"High Throw": visual[&"motif"] = &"rise"
		&"greatsword":
			visual.merge({&"size": sword_size, &"core_color": Color(1.0, 0.95, 0.85), &"edge_color": Color(1.0, 0.58, 0.1), &"recoil": sword_recoil})
			visual[&"width"] = 0.05
			visual[&"count"] = 9
			visual[&"lifetime"] = 0.22
			visual[&"motif"] = &"rise" if move == &"Fissure" else (&"circle" if move == &"Circle" else &"slam")
	# Never add a second recoil to a launch, knockdown, corpse or armor response.
	if hit.reaction_outcome not in [&"flinch", &"pushback"]:
		visual[&"recoil"] = 0.0
	feedback.visual = visual
