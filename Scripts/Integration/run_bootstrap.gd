class_name RunBootstrap
extends Node3D

## Playable integrated run: HitManager, Player + camera, StyleSystem (no HUD),
## RunController. Open Scenes/Integration/RunBootstrap.tscn and press F6.
## FrontEndRoot owns menus; this scene owns the reusable gameplay composition.

@export_group("Run Startup")
@export var mode: StringName = &"Normal"
@export var run_seed: int = 0 ## 0 picks a random seed.
@export var continue_saved_run: bool = false
@export var autostart: bool = true
## Optional authored Resource for permanent stat and weapon-card build mappings.
## Leave unset until production values/cards are approved.
@export var combat_build_policy: CombatBuildPolicy

@export_group("Scene References")
## Native contact service; ready before Player registers combat shapes.
@export var hit_manager: HitManagerNode
@export var player: Player
@export var style_system: StyleSystem
@export var run: RunController
## Game Feel: authored child; bound to this run's real player, camera, Style and encounter.
@export var feedback: FeedbackDirector
@export var camera_rig: CameraRig
var simulation_shell: SimulationShell

func _ready() -> void:
	if hit_manager == null or player == null or style_system == null or run == null:
		push_error("RunBootstrap: assign the scene references in the Inspector.")
		return
	if hit_manager.native_manager == null or not hit_manager.native_manager.is_ready():
		return
	if combat_build_policy != null:
		run.build_policy = combat_build_policy
	var startup_catalog := run.catalog if run.catalog != null else IntegrationContent.make_catalog()
	run.setup(self, player, style_system, startup_catalog)
	_create_simulation_shell(run, self)
	_connect_shop_transition(run)
	_connect_audio(run)
	_bind_feedback()
	if autostart:
		if not continue_saved_run or not run.continue_run():
			run.start_new_run(mode, run_seed if run_seed != 0 else randi())

func _bind_feedback() -> void:
	if feedback == null:
		return
	feedback.bind_world(self)
	feedback.bind_camera(camera_rig)
	feedback.bind_combat(get_node_or_null("/root/CombatEvents"))
	feedback.bind_style(style_system)
	feedback.bind_encounter(run.director)
	feedback.bind_hit_adapter(player.get_node_or_null("CombatHitAdapter"))
	feedback.bind_player(player)
	feedback.bind_run(run)
	
func _create_simulation_shell(run_controller: RunController, world: Node3D) -> void:
	simulation_shell = SimulationShell.new()
	simulation_shell.name = "SimulationShell"
	simulation_shell.void_shader = preload("res://Shaders/void_shell.gdshader")
	simulation_shell.matrix_shader = preload("res://Shaders/matrix_shell.gdshader")
	world.add_child(simulation_shell)
	run_controller.level_started.connect(_on_level_started.bind(run_controller))
	run_controller.run_ended.connect(_on_run_ended_shell)

func _on_level_started(depth: int, _context: StageContext, run_controller: RunController) -> void:
	# Centraliza o cubo na arena nova; depth - 1 assume que o primeiro nível é 1.
	if is_instance_valid(run_controller.arena):
		simulation_shell.global_position = run_controller.arena.global_position
	simulation_shell.set_depth(depth - 1)

func _on_run_ended_shell(_summary: Dictionary) -> void:
	simulation_shell.set_depth(0, true)
	
func _connect_shop_transition(run_controller: RunController) -> void:
	run.director.stage_cleared.connect(func() -> void:
		var t := _shop_transition()
		if t != null: t.cover())
	run_controller.level_started.connect(func(_depth: int, _ctx: StageContext) -> void:
		var t := _shop_transition()
		if t != null: t.reveal())
	run_controller.run_ended.connect(func(_summary: Dictionary) -> void:
		var t := _shop_transition()
		if t != null: t.reveal(true))

func _shop_transition() -> ShopTransition:
	return get_tree().get_first_node_in_group("shop_transition") as ShopTransition
	
func _connect_audio(run_controller: RunController) -> void:
	run_controller.director.stage_cleared.connect(func() -> void:
		Audio.play(&"stage_clear")
		Audio.set_music_muffled(true))
	run_controller.reward_offered.connect(func(_offer: Dictionary) -> void:
		Audio.play(&"shop_open"))
	run_controller.level_started.connect(func(depth: int, _ctx: StageContext) -> void:
		Audio.set_music_muffled(false)
		Audio.play(&"level_start")
		Audio.play_music(Audio.music_for_depth(depth)))
	run_controller.run_ended.connect(func(_summary: Dictionary) -> void:
		Audio.set_music_muffled(false)
		Audio.stop_music(1.5))
