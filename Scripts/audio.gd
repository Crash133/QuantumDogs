extends Node

const SFX_DIR := "res://Assets/Audio/SFX/"
const MUSIC_DIR := "res://Assets/Audio/Music/"
const POOL_2D := 12
const POOL_3D := 16
const AUDIO_EXTENSIONS := ["ogg", "wav", "mp3"]

## Ajustes por som. Tudo opcional: db, pitch (variação ±), cooldown_ms, bus.
const CUES := {
	&"routine_hit": {"db": -4.0, "pitch": 0.06, "cooldown_ms": 35},
	&"heavy_hit": {"db": 0.0, "pitch": 0.04, "cooldown_ms": 60},
	&"execute": {"db": 2.0, "pitch": 0.02, "cooldown_ms": 100},
	&"player_hurt": {"db": 0.0, "pitch": 0.05, "cooldown_ms": 120},
	&"enemy_die": {"db": -3.0, "pitch": 0.08, "cooldown_ms": 50},
	&"enemy_stagger": {"db": -2.0, "cooldown_ms": 150},
	&"overheat_player": {"db": 0.0, "cooldown_ms": 300},
	&"ui_hover": {"db": -12.0, "pitch": 0.03, "cooldown_ms": 30, "bus": &"UI"},
	&"ui_click": {"db": -8.0, "pitch": 0.02, "cooldown_ms": 30, "bus": &"UI"},
	&"weapon_switch": {"db": -4.0, "pitch": 0.03, "cooldown_ms": 100},
	&"dash": {"db": -3.0, "pitch": 0.05, "cooldown_ms": 80},
}

var _sfx: Dictionary = {}    # StringName -> Array[AudioStream]
var _music: Dictionary = {}  # StringName -> AudioStream
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _last_play: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_active := 0
var _music_name: StringName = &""
var _music_tween: Tween
var _variant_suffix := RegEx.create_from_string("_\\d+$")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # Continua tocando com a árvore pausada (loja).
	_ensure_buses()
	_scan(SFX_DIR, _sfx)
	_scan_music()
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool_2d.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = &"SFX"
		p3.unit_size = 8.0
		p3.max_distance = 60.0
		add_child(p3)
		_pool_3d.append(p3)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		m.volume_db = -80.0
		add_child(m)
		_music_players.append(m)
	get_tree().node_added.connect(_on_node_added)
	_wire_existing.call_deferred()
	_connect_combat.call_deferred() # CombatEvents pode carregar depois deste autoload.

# ---------- SFX ----------

## position: Vector3 para som posicional, ou null para som "na cabeça" do jogador.
func play(cue: StringName, position: Variant = null) -> void:
	var streams: Array = _sfx.get(cue, [])
	if streams.is_empty():
		return
	var cfg: Dictionary = CUES.get(cue, {})
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(cue, -100000)) < int(cfg.get("cooldown_ms", 40)):
		return
	_last_play[cue] = now
	var spread: float = cfg.get("pitch", 0.05)
	var pitch := randf_range(1.0 - spread, 1.0 + spread)
	var stream: AudioStream = streams.pick_random()
	var bus: StringName = cfg.get("bus", &"SFX")
	if position is Vector3:
		var p3 := _free_3d()
		p3.stream = stream
		p3.volume_db = cfg.get("db", 0.0)
		p3.pitch_scale = pitch
		p3.bus = bus
		p3.global_position = position
		p3.play()
	else:
		var p := _free_2d()
		p.stream = stream
		p.volume_db = cfg.get("db", 0.0)
		p.pitch_scale = pitch
		p.bus = bus
		p.play()

func _free_2d() -> AudioStreamPlayer:
	for p in _pool_2d:
		if not p.playing:
			return p
	return _pool_2d[0] # Tudo ocupado: rouba o primeiro.

func _free_3d() -> AudioStreamPlayer3D:
	for p in _pool_3d:
		if not p.playing:
			return p
	return _pool_3d[0]

# ---------- Música ----------

func music_for_depth(depth: int) -> StringName:
	for d in range(depth, -1, -1):
		var name := StringName("depth_%d" % d)
		if _music.has(name):
			return name
	return &"run"

func play_music(track: StringName, fade: float = 1.2) -> void:
	if track == _music_name or not _music.has(track):
		return
	_music_name = track
	var incoming := _music_players[1 - _music_active]
	var outgoing := _music_players[_music_active]
	_music_active = 1 - _music_active
	incoming.stream = _music[track]
	incoming.volume_db = -80.0
	incoming.play()
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", 0.0, fade)
	_music_tween.tween_property(outgoing, "volume_db", -80.0, fade)
	_music_tween.chain().tween_callback(outgoing.stop)

func stop_music(fade: float = 1.0) -> void:
	_music_name = &""
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_players[_music_active], "volume_db", -80.0, fade)

## Abafa a música (filtro passa-baixa) na loja e desfaz depois.
func set_music_muffled(on: bool) -> void:
	var idx := AudioServer.get_bus_index(&"Music")
	if idx >= 0 and AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.set_bus_effect_enabled(idx, 0, on)

## Para um menu de opções futuro. bus: &"Master", &"Music", &"SFX" ou &"UI"; value de 0 a 1.
func set_volume(bus: StringName, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		AudioServer.set_bus_volume_linear(idx, clampf(value, 0.0, 1.0))

# ---------- Setup ----------

func _ensure_buses() -> void:
	for bus_name in [&"Music", &"SFX", &"UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	var music_idx := AudioServer.get_bus_index(&"Music")
	if AudioServer.get_bus_effect_count(music_idx) == 0:
		var lowpass := AudioEffectLowPassFilter.new()
		lowpass.cutoff_hz = 900.0
		AudioServer.add_bus_effect(music_idx, lowpass)
		AudioServer.set_bus_effect_enabled(music_idx, 0, false)

func _scan(dir: String, into: Dictionary) -> void:
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/") or not file.get_extension() in AUDIO_EXTENSIONS:
			continue
		var stream := load(dir + file) as AudioStream
		if stream == null:
			continue
		var id := StringName(_variant_suffix.sub(file.get_basename(), ""))
		if not into.has(id):
			into[id] = []
		into[id].append(stream)

func _scan_music() -> void:
	var found: Dictionary = {}
	for file in ResourceLoader.list_directory(MUSIC_DIR):
		if file.ends_with("/") or not file.get_extension() in AUDIO_EXTENSIONS:
			continue
		var stream := load(MUSIC_DIR + file) as AudioStream
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		elif stream is AudioStreamMP3:
			stream.loop = true
		if stream != null:
			_music[StringName(file.get_basename())] = stream

# ---------- Combate ----------

func _connect_combat() -> void:
	var events := get_node_or_null("/root/CombatEvents")
	if events == null:
		return
	if events.has_signal(&"hit_landed"):
		events.connect(&"hit_landed", _on_hit_landed)
	if events.has_signal(&"staggered"):
		events.connect(&"staggered", _on_staggered)
	if events.has_signal(&"player_died"):
		events.connect(&"player_died", func() -> void: play(&"player_died"))

func _on_hit_landed(hit: Variant, target: Variant) -> void:
	if hit == null:
		return
	if target is Player:
		play(&"player_hurt")
		return
	var cue = hit.get("feedback_cue_id")
	if cue == null or cue == &"":
		cue = &"routine_hit"
	var pos: Variant = target.global_position if target is Node3D else null
	play(StringName(cue), pos)

func _on_staggered(who: Variant, _duration: Variant) -> void:
	if who is Player:
		play(&"overheat_player")
	elif who is Node3D:
		play(&"enemy_stagger", who.global_position)

# ---------- UI automática ----------

func _on_node_added(node: Node) -> void:
	if not node is BaseButton:
		return
	var button := node as BaseButton
	if not button.mouse_entered.is_connected(_ui_hover):
		button.mouse_entered.connect(_ui_hover)
	if not button.pressed.is_connected(_ui_click):
		button.pressed.connect(_ui_click)
	if not button.focus_entered.is_connected(_ui_hover):
		button.focus_entered.connect(_ui_hover)

func _ui_hover() -> void:
	play(&"ui_hover")

func _ui_click() -> void:
	play(&"ui_click")
	
func _wire_existing() -> void:
	for node in get_tree().root.find_children("*", "BaseButton", true, false):
		_on_node_added(node)
