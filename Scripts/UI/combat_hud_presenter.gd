class_name CombatHudPresenter
extends Node

var hud: Control
var player: Player
var style_system: Node
var run_controller: RunController
var device_tracker: DeviceTracker
var _style_hud: StyleHud
var _tutorial_rows_ready := false
const TUTORIAL_INSTRUCTION := preload("res://Scripts/UI/tutorial_instruction.gd")
var _tutorial_instruction: PanelContainer
## Blinking warning glyph appears at or below this Battery ratio.
var low_battery_ratio: float = 0.25
var reduce_motion: bool = false
var hits: int = 0
var kills: int = 0
var _dash_icon_count: int = -1
var _dash_current: int = -1
var _dash_filled_style: StyleBoxFlat
var _dash_empty_style: StyleBoxFlat
## Weapon id -> icon node on the bottom-left d-pad. The equipped weapon is lit.
const WEAPON_ICONS := {&"mantis_blades": "Mantis", &"rocket_lance": "Lance", &"saber": "Saber", &"greatsword": "Sword"}
const WEAPON_SWITCH_HINTS := {"Mantis": &"switch_1", "Saber": &"switch_2", "Lance": &"switch_3", "Sword": &"switch_4"}
const WEAPON_KEY_POSITIONS := {"Mantis": Vector2(0.5, 1.0 / 6.0), "Saber": Vector2(0.5, 5.0 / 6.0), "Lance": Vector2(1.0 / 6.0, 0.5), "Sword": Vector2(5.0 / 6.0, 0.5)}
const WEAPON_KEY_SCALE := 1.0
const ICON_ACTIVE := Color(0.25, 0.9, 1.0, 1.0)
const ICON_OWNED := Color(0.6, 0.68, 0.78, 0.85)
## Not in the loadout: blacked out like a locked roster slot.
const ICON_LOCKED := Color(0.0, 0.0, 0.0, 1.0)
const OUTLINE_LOCKED := Color(0.4, 0.5, 0.65, 0.9)

func attach_hud(root: Control) -> void:
	hud = root
	_dash_icon_count = -1
	_dash_current = -1
	# The HUD scene already holds the Style feedback; never stack a second copy.
	_style_hud = hud.find_child("StyleRank", true, false) as StyleHud
	_ensure_tutorial_rows()
	_tutorial_instruction = hud.get_node_or_null("TutorialInstruction") as PanelContainer
	if _tutorial_instruction == null:
		_tutorial_instruction = PanelContainer.new()
		_tutorial_instruction.set_script(TUTORIAL_INSTRUCTION)
		hud.add_child(_tutorial_instruction)
	_refresh_weapon_key_hints(DeviceTracker.Device.KEYBOARD_MOUSE)

func bind(player_node: Player, style: Node, run: RunController, tracker: DeviceTracker) -> void:
	unbind()
	player = player_node
	style_system = style
	run_controller = run
	device_tracker = tracker
	if hud == null or player == null or player.combat_controller == null: return
	var combat := player.combat_controller
	combat.battery.value_changed.connect(_on_battery_changed)
	combat.heat.value_changed.connect(_on_heat_changed)
	combat.revolver.ammo_changed.connect(_on_ammo_changed)
	combat.loadout_changed.connect(_on_loadout_changed)
	if _style_hud != null and style_system != null:
		_style_hud.attach_style_system(style_system, _label("RatingLabel"), _label("ActionList"), _label("PayoutLabel"), _style_hud.get_node("../../../AnimationPlayer"))
	var events := get_node_or_null("/root/CombatEvents")
	if events != null and events.has_signal("weapon_switched"):
		if not events.weapon_switched.is_connected(_on_weapon_switched): events.weapon_switched.connect(_on_weapon_switched)
	if events != null:
		if not events.hit_landed.is_connected(_on_hit_landed): events.hit_landed.connect(_on_hit_landed)
		if not events.enemy_killed.is_connected(_on_enemy_killed): events.enemy_killed.connect(_on_enemy_killed)
	if run_controller != null and not run_controller.level_started.is_connected(_on_level_started):
		run_controller.level_started.connect(_on_level_started)
	_connect_tutorial_updates(run_controller)
	reset_combat_log()
	if device_tracker != null:
		device_tracker.device_changed.connect(_on_device_changed)
	update_all()
	_refresh_tutorial_hud()

func unbind() -> void:
	if is_instance_valid(_tutorial_instruction):
		_tutorial_instruction.hide()
	if is_instance_valid(style_system) and is_instance_valid(_style_hud):
		for signal_name in [&"style_changed", &"action_tally_changed", &"style_points_awarded", &"damage_penalty_applied"]:
			var callback := Callable(_style_hud, "_on_" + String(signal_name))
			if style_system.is_connected(signal_name, callback): style_system.disconnect(signal_name, callback)
	if is_instance_valid(player) and is_instance_valid(player.combat_controller):
		var combat := player.combat_controller
		if combat.battery.value_changed.is_connected(_on_battery_changed): combat.battery.value_changed.disconnect(_on_battery_changed)
		if combat.heat.value_changed.is_connected(_on_heat_changed): combat.heat.value_changed.disconnect(_on_heat_changed)
		if combat.revolver.ammo_changed.is_connected(_on_ammo_changed): combat.revolver.ammo_changed.disconnect(_on_ammo_changed)
		if combat.loadout_changed.is_connected(_on_loadout_changed): combat.loadout_changed.disconnect(_on_loadout_changed)
	var events := get_node_or_null("/root/CombatEvents") if is_inside_tree() else null
	if events != null and events.has_signal("weapon_switched") and events.weapon_switched.is_connected(_on_weapon_switched):
		events.weapon_switched.disconnect(_on_weapon_switched)
	if events != null:
		if events.hit_landed.is_connected(_on_hit_landed): events.hit_landed.disconnect(_on_hit_landed)
		if events.enemy_killed.is_connected(_on_enemy_killed): events.enemy_killed.disconnect(_on_enemy_killed)
	if is_instance_valid(run_controller):
		if run_controller.level_started.is_connected(_on_level_started):
			run_controller.level_started.disconnect(_on_level_started)
		_disconnect_tutorial_updates(run_controller)
	if is_instance_valid(device_tracker) and device_tracker.device_changed.is_connected(_on_device_changed):
		device_tracker.device_changed.disconnect(_on_device_changed)
	player = null
	style_system = null
	run_controller = null
	device_tracker = null

func _process(_delta: float) -> void:
	var _probe := ScriptCostProbe.start()
	_process_body(_delta)
	ScriptCostProbe.stop(&"ui.hud", _probe)

func _process_body(_delta: float) -> void:
	if player == null or player.combat_controller == null: return
	var combat := player.combat_controller
	_set_text("DashLabel", "DASH  %d / %d" % [combat.dash.current, combat.dash.capacity])
	_update_dash_icons(combat.dash.current, combat.dash.capacity)
	_update_low_battery(combat.battery.value, combat.battery.maximum, combat.state == CombatController.State.DEAD)
	_update_weapon_slots()
	_update_target()
	_update_encounter()

func update_all() -> void:
	if player == null or player.combat_controller == null: return
	var combat := player.combat_controller
	_on_battery_changed(combat.battery.value, combat.battery.maximum)
	_on_heat_changed(combat.heat.value, combat.heat.maximum)
	_on_ammo_changed(combat.revolver.current, combat.revolver.capacity)
	_update_weapon_slots()
	_update_target()
	_update_encounter()
	_refresh_tutorial_hud()
	_on_device_changed(device_tracker.current_device if device_tracker != null else DeviceTracker.Device.KEYBOARD_MOUSE)

func _on_battery_changed(value: float, maximum: float) -> void:
	_set_meter("BatteryLabel", "BATTERY", value, maximum)
	_set_text("BatteryLabel", "BATTERY") # The percentage readout carries the value.
	_set_text("BatteryPercent", "%d%%" % roundi(100.0 * value / maxf(1.0, maximum)))
func _on_heat_changed(value: float, maximum: float) -> void:
	_set_meter("HeatLabel", "HEAT", value, maximum)
func _on_ammo_changed(current: int, capacity: int) -> void:
	_set_text("AmmoLabel", "REVOLVER  %d / %d" % [current, capacity])
	var chamber := hud.find_child("RevolverChamber", true, false) as RevolverChamber
	if chamber != null: chamber.set_ammo(current, capacity)
func _on_weapon_switched(_previous: StringName, _current: StringName) -> void:
	_update_weapon_slots()

func _on_loadout_changed() -> void:
	_update_weapon_slots()

func _on_hit_landed(hit: HitData, _target: Object) -> void:
	if hit != null and player != null and hit.source == player:
		hits += 1
		_refresh_combat_log()

func _on_enemy_killed(_target: Object, hit: HitData) -> void:
	if hit != null and player != null and hit.source == player:
		kills += 1
		_refresh_combat_log()

func _on_level_started(_depth: int, _context: StageContext) -> void:
	reset_combat_log()
	_refresh_tutorial_hud()

func reset_combat_log() -> void:
	hits = 0
	kills = 0
	_refresh_combat_log()

func _refresh_combat_log() -> void:
	if hud == null: return
	_set_text("HitsValue", str(hits))
	_set_text("KillsValue", str(kills))
	# Rows appear once they count something; the divider separates the ranking from them.
	var rows := {"HitsRow": hits, "KillsRow": kills}
	var any_shown := false
	for row_name in rows:
		var row := hud.find_child(row_name, true, false) as Control
		if row == null: continue
		row.visible = rows[row_name] != 0
		any_shown = any_shown or row.visible
	var divider := hud.find_child("LogDivider", true, false) as Control
	if divider != null: divider.visible = any_shown

## One small icon per dash charge: filled when available, dim when recharging.
func _update_dash_icons(current: int, capacity: int) -> void:
	if _dash_icon_count == capacity and _dash_current == current:
		return
	var row := hud.find_child("DashIcons", true, false) as HBoxContainer
	if row == null: return
	if _dash_filled_style == null:
		_dash_filled_style = StyleBoxFlat.new()
		_dash_filled_style.set_corner_radius_all(3)
		_dash_filled_style.bg_color = Color(0.25, 0.9, 1.0)
		_dash_empty_style = StyleBoxFlat.new()
		_dash_empty_style.set_corner_radius_all(3)
		_dash_empty_style.bg_color = Color(0.12, 0.14, 0.2, 0.7)
	if _dash_icon_count != capacity:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
		for _i in range(capacity):
			var icon := Panel.new()
			icon.custom_minimum_size = Vector2(14, 24)
			row.add_child(icon)
		_dash_icon_count = capacity
	_dash_current = current
	for index in range(row.get_child_count()):
		var style := _dash_filled_style if index < current else _dash_empty_style
		(row.get_child(index) as Panel).add_theme_stylebox_override(&"panel", style)

func _update_low_battery(value: float, maximum: float, dead: bool) -> void:
	var icon := hud.find_child("LowBatteryIcon", true, false) as Control
	if icon == null: return
	var low := not dead and maximum > 0.0 and value / maximum <= low_battery_ratio
	icon.visible = low
	if low:
		icon.modulate.a = 0.85 if reduce_motion else 0.25 + 0.6 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5))

func _set_meter(node_name: String, caption: String, value: float, maximum: float) -> void:
	_set_text(node_name, "%s  %d / %d" % [caption, roundi(value), roundi(maximum)])
	var bar := hud.find_child(node_name.replace("Label", "Bar"), true, false) as ProgressBar
	if bar != null:
		bar.max_value = maximum
		bar.value = value

func _update_weapon_icons(combat: CombatController) -> void:
	var owned: Array[StringName] = []
	for weapon in combat.weapons:
		owned.append(weapon.id)
	var active: StringName = combat.combo.weapon.id if combat.combo.weapon != null else &""
	for weapon_id: StringName in WEAPON_ICONS:
		var icon := hud.find_child(WEAPON_ICONS[weapon_id], true, false) as TextureRect
		if icon == null: continue
		if not icon.material is ShaderMaterial:
			var material := ShaderMaterial.new()
			material.shader = load("res://Shaders/WeaponIcon.gdshader")
			icon.material = material
		var tint := ICON_ACTIVE if weapon_id == active else (ICON_OWNED if owned.has(weapon_id) else ICON_LOCKED)
		(icon.material as ShaderMaterial).set_shader_parameter(&"tint", tint)
		(icon.material as ShaderMaterial).set_shader_parameter(&"outline", OUTLINE_LOCKED if tint == ICON_LOCKED else Color(0, 0, 0, 0))

func _update_weapon_slots() -> void:
	if player == null or player.combat_controller == null: return
	var combat := player.combat_controller
	_update_weapon_icons(combat)
	for index in range(4):
		var label := hud.find_child("WeaponSlot%d" % (index + 1), true, false) as Label
		if label == null: continue
		if index < combat.weapons.size():
			var weapon: WeaponData = combat.weapons[index]
			label.text = "%s  %s" % ["[%d]" % (index + 1), String(weapon.display_name if weapon.display_name != &"" else weapon.id).to_upper()]
			label.modulate = Color(0.35, 1.0, 0.9) if combat.active_weapon_index == index else Color.WHITE
			label.show()
		else:
			label.hide()
	var ammo_label := hud.find_child("AmmoLabel", true, false) as Control
	if ammo_label != null: ammo_label.visible = combat.revolver_available
	var chamber := hud.find_child("RevolverChamber", true, false) as Control
	if chamber != null: chamber.visible = combat.revolver_available
	if combat.revolver_available:
		_set_text("AmmoLabel", "REVOLVER  %d / %d" % [combat.revolver.current, combat.revolver.capacity])

func _update_target() -> void:
	var panel := hud.find_child("TargetPanel", true, false) as Control
	if panel == null or player == null or player.combat_controller == null: return
	var combat := player.combat_controller
	var target: Node3D = combat.get_execution_target()
	if not is_instance_valid(target) and combat.targeting_service != null:
		target = combat.targeting_service.locked_target
	if not is_instance_valid(target) or not bool(target.get("elite")):
		panel.hide()
		return
	var name_label := panel.find_child("TargetNameLabel", true, false) as Label
	var detail := panel.find_child("TargetDetailLabel", true, false) as Label
	if name_label != null: name_label.text = "ELITE  " + String(target.name).to_upper()
	if detail != null:
		var meter: HeatMeter = target.get_heat_meter() if target.has_method("get_heat_meter") else null
		var shockwave_locked := target.has_method("is_execution_shockwave_locked") and bool(target.call("is_execution_shockwave_locked"))
		var readiness := "SHOCKWAVE STUNNED" if shockwave_locked else "EXECUTION READY" if target.is_staggered() else "BUILD HEAT"
		if meter != null:
			detail.text = "HEAT %d / %d  •  %s" % [roundi(meter.value), roundi(meter.maximum), readiness]
		else: detail.text = "ELITE TARGET LOCKED"
	panel.show()

func _update_encounter() -> void:
	if run_controller == null or run_controller.director == null: return
	if run_controller.service != null and run_controller.service.profile != null:
		_set_text("CurrencyLabel", "STYLE POINTS  %d" % floori(run_controller.service.profile.style_points))
	var stage: StageContext = run_controller.context
	var level := str(stage.ascent_depth) if stage != null else "--"
	var difficulty := String(stage.mode).to_upper() if stage != null else "--"
	var encounter_label := hud.find_child("EncounterLabel", true, false) as Label
	if encounter_label != null:
		if _tutorial_phase() == RunProgressionState.Phase.ARCADE:
			encounter_label.text = "LEVEL %s  |  DIFFICULTY %s  |  ENCOUNTER %d / %d" % [level, difficulty, run_controller.director.alive_count, run_controller.director.manifest_total]
		else:
			encounter_label.text = "FIRST ENCOUNTER  |  LESSON %d" % (1 if _tutorial_phase() == RunProgressionState.Phase.TUTORIAL_1 else 2)

func _on_device_changed(device: int) -> void:
	if hud == null: return
	_refresh_weapon_key_hints(device)
	var controls := hud.get_node_or_null("RightColumn/WeaponStatus/WeaponColumn")
	if controls != null:
		for row in controls.get_children():
			if row.has_method("refresh"):
				row.refresh(device)
	_refresh_tutorial_hud()

func _refresh_weapon_key_hints(device: DeviceTracker.Device) -> void:
	var grid := hud.get_node_or_null("WeaponPanel/GridContainer")
	if grid == null:
		return
	var desktop := device == DeviceTracker.Device.KEYBOARD_MOUSE
	var dpad := grid.get_node_or_null("DPad") as TextureRect
	if dpad == null:
		return
	# The key cross replaces the D-pad inside its existing center cell.
	dpad.self_modulate.a = 0.0 if desktop else 1.0
	for icon_name: String in WEAPON_SWITCH_HINTS:
		var keycap := dpad.get_node_or_null(icon_name + "Key") as TextureRect
		if keycap == null:
			keycap = TextureRect.new()
			keycap.name = icon_name + "Key"
			keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			keycap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			keycap.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dpad.add_child(keycap)
			var center: Vector2 = Vector2(0.5, 0.5) + (WEAPON_KEY_POSITIONS[icon_name] - Vector2(0.5, 0.5)) * WEAPON_KEY_SCALE
			var half_size := WEAPON_KEY_SCALE / 6.0
			keycap.anchor_left = center.x - half_size
			keycap.anchor_right = center.x + half_size
			keycap.anchor_top = center.y - half_size
			keycap.anchor_bottom = center.y + half_size
		keycap.visible = desktop
		if desktop:
			var action: StringName = WEAPON_SWITCH_HINTS[icon_name]
			var icons := PromptGlyphs.get_icon_names(action, device)
			if not icons.is_empty():
				var texture := load("res://Assets/UI/InputPrompts/" + icons.back() + ".png") as Texture2D
				var cropped := AtlasTexture.new()
				cropped.atlas = texture
				cropped.region = Rect2(texture.get_image().get_used_rect())
				keycap.texture = cropped
			keycap.tooltip_text = PromptGlyphs.get_glyph(action, device)

func refresh_binding_prompts() -> void:
	_on_device_changed(device_tracker.current_device if is_instance_valid(device_tracker) else DeviceTracker.Device.KEYBOARD_MOUSE)

func _on_tutorial_objectives_changed(_mask: int) -> void:
	_refresh_tutorial_hud()

func _connect_tutorial_updates(run: RunController) -> void:
	if run != null and run.has_signal("tutorial_objectives_changed") and not run.tutorial_objectives_changed.is_connected(_on_tutorial_objectives_changed):
		run.tutorial_objectives_changed.connect(_on_tutorial_objectives_changed)

func _disconnect_tutorial_updates(run: RunController) -> void:
	if run != null and run.has_signal("tutorial_objectives_changed") and run.tutorial_objectives_changed.is_connected(_on_tutorial_objectives_changed):
		run.tutorial_objectives_changed.disconnect(_on_tutorial_objectives_changed)

func _tutorial_phase() -> int:
	if not is_instance_valid(run_controller):
		return RunProgressionState.Phase.ARCADE
	if run_controller.service != null and run_controller.service.run != null:
		return run_controller.service.run.phase
	if run_controller.context != null:
		return run_controller.context.phase
	return RunProgressionState.Phase.ARCADE

func _ensure_tutorial_rows() -> void:
	if _tutorial_rows_ready or hud == null:
		return
	var controls := hud.get_node_or_null("RightColumn/WeaponStatus/WeaponColumn") as VBoxContainer
	var template := hud.find_child("DashPrompt", true, false) as Control
	if controls == null or template == null:
		return
	for row_info: Dictionary in [{"name": "ShootPrompt", "action": &"shoot", "caption": "Revolver"}, {"name": "ExecutePrompt", "action": &"execute", "caption": "Execution"}]:
		var row := controls.get_node_or_null(row_info.name) as HBoxContainer
		if row == null:
			row = template.duplicate() as HBoxContainer
			row.name = row_info.name
			controls.add_child(row)
		row.set("action", row_info.action)
		(row.get_node("Action") as Label).text = row_info.caption
		row.call("refresh", device_tracker.current_device if is_instance_valid(device_tracker) else DeviceTracker.Device.KEYBOARD_MOUSE)
	_tutorial_rows_ready = true

func _refresh_tutorial_hud() -> void:
	if hud == null:
		return
	_ensure_tutorial_rows()
	if not _tutorial_rows_ready:
		return
	var objectives := _tutorial_objective_map(_tutorial_phase())
	var mask := run_controller.get_tutorial_objectives() if run_controller != null else 0
	var device := device_tracker.current_device if is_instance_valid(device_tracker) else DeviceTracker.Device.KEYBOARD_MOUSE
	if is_instance_valid(_tutorial_instruction):
		_tutorial_instruction.call("present", _tutorial_phase(), mask, device)
	var tutorial_active := _tutorial_phase() in [RunProgressionState.Phase.TUTORIAL_1, RunProgressionState.Phase.TUTORIAL_2]
	for row_name in ["DashPrompt", "LightPrompt", "HeavyPrompt", "ShootPrompt", "ExecutePrompt"]:
		var row := hud.find_child(row_name, true, false) as HBoxContainer
		if row == null:
			continue
		row.visible = not tutorial_active
		var action: StringName = row.get("action")
		var objective: Dictionary = objectives.get(action, {})
		var action_label := row.get_node("Action") as Label
		if objective.is_empty():
			action_label.text = {&"dash": "Dodge", &"light": "Light", &"heavy": "Heavy", &"shoot": "Revolver", &"execute": "Execution"}.get(action, String(action))
			row.modulate = Color.WHITE
			row.tooltip_text = PromptGlyphs.get_glyph(action, device) + " - " + action_label.text
			continue
		var complete := (mask & int(objective.bit)) != 0
		var caption: String = objective.name
		action_label.text = ("[x] " if complete else "") + caption
		row.modulate = Color(0.45, 1.0, 0.65) if complete else Color.WHITE
		row.tooltip_text = PromptGlyphs.get_glyph(action, device) + " - " + caption + (" - complete" if complete else " - " + String(objective.condition))

static func _tutorial_objective_map(phase: int) -> Dictionary:
	if phase == RunProgressionState.Phase.TUTORIAL_1:
		return {
			&"light": {"bit": RunProgressionState.Objective.LIGHT, "name": "Light", "condition": "land a light hit"},
			&"heavy": {"bit": RunProgressionState.Objective.HEAVY, "name": "Heavy", "condition": "land a heavy hit"},
			&"dash": {"bit": RunProgressionState.Objective.DODGE, "name": "Dodge", "condition": "dodge during an enemy wind-up"}
		}
	if phase == RunProgressionState.Phase.TUTORIAL_2:
		return {
			&"shoot": {"bit": RunProgressionState.Objective.REVOLVER, "name": "Revolver", "condition": "hit an enemy"},
			&"execute": {"bit": RunProgressionState.Objective.EXECUTION, "name": "Execution", "condition": "approach a knocked-down enemy and execute"}
		}
	return {}
static func format_tutorial_objectives(phase: int, mask: int, device: DeviceTracker.Device) -> Array[String]:
	var rows: Array[String] = []
	var objectives: Array[Dictionary]
	if phase == RunProgressionState.Phase.TUTORIAL_1:
		objectives = [
			{"bit": RunProgressionState.Objective.LIGHT, "action": &"light", "name": "LIGHT ATTACK", "condition": "land a light hit"},
			{"bit": RunProgressionState.Objective.HEAVY, "action": &"heavy", "name": "HEAVY ATTACK", "condition": "land a heavy hit"},
			{"bit": RunProgressionState.Objective.DODGE, "action": &"dash", "name": "DODGE", "condition": "dodge during an enemy wind-up"}
		]
	elif phase == RunProgressionState.Phase.TUTORIAL_2:
		objectives = [
			{"bit": RunProgressionState.Objective.REVOLVER, "action": &"shoot", "name": "SHOOT REVOLVER", "condition": "hit an enemy"},
			{"bit": RunProgressionState.Objective.EXECUTION, "action": &"execute", "name": "EXECUTE", "condition": "approach a knocked-down enemy and execute"}
		]
	else:
		return rows
	for objective: Dictionary in objectives:
		if (mask & int(objective.bit)) != 0:
			rows.append("✓ %s — complete" % objective.name)
		else:
			var glyph := PromptGlyphs.get_glyph(objective.action, device)
			rows.append("%s  %s — %s" % [glyph, objective.name, objective.condition])
	return rows

func _label(path: String) -> Label:
	return hud.get_node_or_null(path) as Label

func _set_text(node_name: String, value: String) -> void:
	var label := hud.find_child(node_name, true, false) as Label
	if label != null: label.text = value

static func format_meter(value: float, maximum: float) -> String:
	return "%d / %d" % [roundi(value), roundi(maximum)]
