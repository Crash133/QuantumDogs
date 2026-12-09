extends ReactionArena
## Standalone F6 sandbox. No run controller, profile store, or progression save.
## Reuses the production player, enemy roles, native hits and feedback director.

@export_group("Combat testing")
@export var starting_weapon: StringName = &"mantis_blades"
@export var passive_targets: bool = true
@export_range(-35.0, 45.0, 1.0) var starting_camera_pitch: float = -25.0
@export_range(2.0, 12.0, 0.1) var testing_camera_distance: float = 6.0

var _status: Label
var _scenario_picker: OptionButton
var _weapon_picker: OptionButton
var _hud: CanvasLayer
const TEST_SCENARIOS: Array[StringName] = [&"common_chain", &"crowd_sweep", &"elite_openings"]
const SCENARIO_NAMES := ["Single target", "Crowd (8 targets)", "Armored elite"]

func _ready() -> void:
	super._ready()
	_build_testing_hud()
	_select_weapon(starting_weapon)
	camera_rig.pitch = starting_camera_pitch
	camera_rig.spring_arm.spring_length = testing_camera_distance
	camera_rig.set("_nominal_length", testing_camera_distance)
	camera_rig.get_node("PitchPivot/CameraShake/CameraWallProbe").spring_length = testing_camera_distance

func reset_scenario(name: StringName) -> void:
	if name not in SCENARIOS:
		return
	# Detach immediately, so repeated resets cannot count queued old enemies or
	# keep their native hurtboxes registered for a frame.
	for enemy in enemies_root.get_children():
		enemies_root.remove_child(enemy)
		enemy.queue_free()
	player.combat_controller.combo.cancel()
	var adapter := player.get_node_or_null("CombatHitAdapter") as CombatHitAdapter
	if adapter != null:
		adapter.clear_attacks()
	player.velocity = Vector3.ZERO
	if feedback != null:
		feedback.clear_level()
	super.reset_scenario(name)
	if feedback != null:
		feedback.bind_player(player)
	if _scenario_picker != null:
		_scenario_picker.select(maxi(0, TEST_SCENARIOS.find(name)))

func _spawn(packed: PackedScene, role: StringName, at: Vector3) -> Enemy:
	var enemy := super._spawn(packed, role, at)
	if enemy != null:
		enemy.enemy_attacks_enabled = not passive_targets
		if passive_targets:
			# Disabling damage alone still lets role AI wind up and telegraph.
			# With no pursuit target it stays idle while reactions keep running.
			var role_controller := enemy.get_node("RoleController") as EnemyRoleController
			role_controller.player_node = null
			enemy.direction = Vector3.ZERO
	return enemy

func _select_weapon(id: StringName) -> void:
	for i in player.combat_controller.weapons.size():
		var weapon := player.combat_controller.weapons[i]
		if weapon.id == id:
			player.combat_controller.combo.cancel()
			player.combat_controller.combo.set_weapon(weapon)
			if _weapon_picker != null:
				_weapon_picker.select(i)
			return

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		reset_scenario(scenario)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _status == null or player == null:
		return
	var combo := player.combat_controller.combo
	if combo.weapon == null:
		return
	var node := combo.current_node
	var text := "%s  |  %s" % [combo.weapon.display_name, node.display_name if node != null else "Ready"]
	if node != null:
		text += "  |  tick %d / %d" % [combo.node_tick, node.duration_ticks]
		var links := PackedStringArray()
		for edge in node.edges:
			links.append("%s → %s" % ["Light" if edge.input == &"light" else "Heavy", edge.target])
		if not links.is_empty():
			text += "\n" + "    ".join(links)
	_status.text = text
	for i in player.combat_controller.weapons.size():
		if player.combat_controller.weapons[i].id == combo.weapon.id and _weapon_picker.selected != i:
			_weapon_picker.select(i)

func _build_testing_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "TestingHud"
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.add_to_group("world_label_obstacles")
	panel.position = Vector2(18, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.055, 0.92)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	_hud.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "COMBAT TESTING"
	title.add_theme_font_size_override("font_size", 21)
	stack.add_child(title)
	var controls := HBoxContainer.new()
	stack.add_child(controls)
	_weapon_picker = OptionButton.new()
	for weapon in player.combat_controller.weapons:
		_weapon_picker.add_item(weapon.display_name)
	_weapon_picker.item_selected.connect(func(index: int): _select_weapon(player.combat_controller.weapons[index].id))
	controls.add_child(_weapon_picker)
	_scenario_picker = OptionButton.new()
	for label in SCENARIO_NAMES:
		_scenario_picker.add_item(label)
	_scenario_picker.item_selected.connect(func(index: int): reset_scenario(TEST_SCENARIOS[index]))
	controls.add_child(_scenario_picker)
	var reset := Button.new()
	reset.text = "Reset targets [R]"
	reset.pressed.connect(func(): reset_scenario(scenario))
	controls.add_child(reset)
	for control in controls.get_children():
		control.focus_mode = Control.FOCUS_NONE
	var instructions := Label.new()
	instructions.text = "Light: %s  •  Heavy: %s  •  Dodge: %s\n%s Mantis / %s Saber / %s Lance / %s Greatsword\nNo battery drain. Reset after a kill or to reposition."
	instructions.text = instructions.text % [_binding(&"light"), _binding(&"heavy"), _binding(&"dash"), _binding(&"switch_1"), _binding(&"switch_2"), _binding(&"switch_3"), _binding(&"switch_4")]
	instructions.add_theme_font_size_override("font_size", 16)
	stack.add_child(instructions)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 18)
	stack.add_child(_status)
	if _scenario_picker != null:
		_scenario_picker.select(maxi(0, TEST_SCENARIOS.find(scenario)))

func _binding(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return event.as_text().replace(" - Physical", "").replace(" (Physical)", "")
	return String(action)
