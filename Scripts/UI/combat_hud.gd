@tool
extends Control

const BASE_WEAPON_UI_SCALE := 0.62

@export_group("Weapon UI")
## Multiplier relative to the original weapon HUD size. 1.2 is 20% larger.
@export_range(0.5, 2.5, 0.01, "or_greater") var weapon_ui_scale: float = 1.2:
	set(value):
		weapon_ui_scale = value
		_apply_weapon_ui_scale()

func _ready() -> void:
	_apply_weapon_ui_scale()

func _apply_weapon_ui_scale() -> void:
	var panel := get_node_or_null("WeaponPanel") as Control
	if panel != null:
		panel.scale = Vector2.ONE * BASE_WEAPON_UI_SCALE * weapon_ui_scale
