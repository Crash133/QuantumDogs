extends SceneTree

var failures := PackedStringArray()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var events := preload("res://Scripts/Combat/combat_events.gd").new()
	root.add_child(events)
	var style := StyleSystem.new()
	style.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(style)
	var actions: Array[StyleActionDefinition] = []
	for action in ["hit", "kill", "combo_advance", "parry", "execution", "weapon_switch"]:
		actions.append(load("res://Resources/Style/action_%s.tres" % action))
	var tuning := load("res://Resources/Style/style_tuning.tres").duplicate() as StyleTuning
	tuning.rating_decay_per_tick = 0.0
	style.configure(events, actions, tuning)
	var player := Player.new()
	var enemy := Node3D.new()
	var hit := HitData.new()
	hit.source = player
	hit.damage = 5.0
	var awards: Array[StyleAward] = []
	style.style_points_awarded.connect(func(award: StyleAward) -> void: awards.append(award))
	events.combo_advanced.emit(&"mantis_blades", &"Lunge", 1)
	events.weapon_switched.emit(&"saber", &"mantis_blades")
	events.parried.emit(player, enemy)
	events.executed.emit(enemy)
	events.enemy_killed.emit(enemy, hit)
	_check(is_zero_approx(style.get_normalized_rating()), "Actions without hit contact must not increase style")
	events.hit_landed.emit(hit, enemy)
	_check(is_equal_approx(style.get_normalized_rating(), 0.05), "One confirmed player hit must increase style once")
	var incoming := HitData.new()
	incoming.source = enemy
	events.hit_landed.emit(incoming, player)
	_check(is_equal_approx(style.get_normalized_rating(), 0.05), "Enemy hits must not award player style")
	events.hit_landed.emit(null, enemy)
	_check(is_equal_approx(style.get_normalized_rating(), 0.05), "Missing hit provenance must not award style")
	for i in tuning.idle_payout_ticks:
		style._physics_process_body(1.0 / 60.0)
	_check(awards.size() == 1 and is_equal_approx(awards[0].amount, 1.0), "Only the landed hit may contribute payout points")
	events.damage_taken.emit(1.0, enemy)
	_check(is_equal_approx(style.get_normalized_rating(), 0.025), "Damage must still reduce style")
	var authored := load("res://Resources/Style/style_tuning.tres") as StyleTuning
	var decay_state := StyleState.new()
	decay_state.rating = 50.0
	for tick in 60:
		decay_state.advance_tick(authored)
	_check(is_equal_approx(decay_state.rating, 41.0), "One second of authored style decay loses nine rating, three times the previous three")
	_check(decay_state.idle_ticks == 60, "Faster rating decay preserves the independent idle payout clock")
	style.free()
	events.free()
	player.free()
	enemy.free()
	if failures.is_empty():
		print("PASS: only confirmed player hits increase style and payout; incoming damage still penalizes it")
	else:
		push_error("; ".join(failures))
	quit(0 if failures.is_empty() else 1)
