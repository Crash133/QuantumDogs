class_name LanceAttractionPresenter
extends Node

const EFFECT_SCENE := preload("res://Scenes/Presentation/Variants/lance_attraction.tscn")
var provider: Node
var world: Node3D
var effect: LanceAttractionEffect
var controller: CombatController
var _closing_effects: Array[LanceAttractionEffect] = []
var reduced_motion := false
var flash_strength := 1.0
@export var visual_height_offset := 0.6
var _keys: Dictionary = {}
var _key_order: Array[StringName] = []

func bind(new_provider: Node, new_world: Node3D) -> void:
	if provider != new_provider or world != new_world:
		clear()
	provider = new_provider
	world = new_world
	if is_instance_valid(provider):
		var context: Variant = provider.get("context")
		controller = context.controller if context != null else null
		if provider.has_signal("gather_chain_ended") and not provider.is_connected("gather_chain_ended", _on_chain_ended):
			provider.connect("gather_chain_ended", _on_chain_ended)
		if is_instance_valid(controller) and controller.combo.has_signal("cancelled") and not controller.combo.cancelled.is_connected(_on_interrupted):
			controller.combo.cancelled.connect(_on_interrupted)
		if is_instance_valid(controller) and controller.combo.has_signal("weapon_changed") and not controller.combo.weapon_changed.is_connected(_on_interrupted):
			controller.combo.weapon_changed.connect(_on_interrupted)

func set_accessibility(is_reduced: bool, strength: float) -> void:
	reduced_motion = is_reduced
	flash_strength = clampf(strength, 0.0, 1.0)
	if is_instance_valid(effect): effect.set_accessibility(reduced_motion, flash_strength)
	for closing in _closing_effects:
		if is_instance_valid(closing): closing.set_accessibility(reduced_motion, flash_strength)

func pulse(strike_key: StringName) -> void:
	if not _provider_valid() or not _world_valid() or not _stoke_active() or strike_key.is_empty() or _keys.has(strike_key): return
	_keys[strike_key] = true
	_key_order.append(strike_key)
	if _key_order.size() > 128:
		_keys.erase(_key_order.pop_front())
	_ensure_effect()
	effect.global_position = provider.call("gather_position") + Vector3.UP * visual_height_offset
	effect.pulse()

func _process(_delta: float) -> void:
	for i in range(_closing_effects.size() - 1, -1, -1):
		if not is_instance_valid(_closing_effects[i]): _closing_effects.remove_at(i)
	if not _provider_valid() or world == null or not is_instance_valid(world) or world.is_queued_for_deletion():
		clear()
		return
	if not _lance_chain_active():
		if not is_instance_valid(controller) or controller.state == CombatController.State.DEAD:
			_clear_active()
			_clear_closing()
		return
	_ensure_effect()
	if is_instance_valid(effect): effect.global_position = provider.call("presentation_gather_position") + Vector3.UP * visual_height_offset

func _lance_chain_active() -> bool:
	return is_instance_valid(controller) and controller.state != CombatController.State.DEAD and controller.combo.current_node != null and controller.combo.weapon != null and controller.combo.weapon.id == &"rocket_lance"

func _stoke_active() -> bool:
	return _lance_chain_active() and controller.combo.current_node.id == &"Stoke" and bool(provider.call("is_gathering"))

func _ensure_effect() -> void:
	if is_instance_valid(effect) or not _world_valid(): return
	effect = EFFECT_SCENE.instantiate() as LanceAttractionEffect
	world.add_child(effect)
	effect.set_accessibility(reduced_motion, flash_strength)
	var context: Variant = provider.get("context")
	effect.simulation_actor = context.combatant if context != null else null

func _on_chain_ended(position: Vector3) -> void:
	if not is_instance_valid(effect): return
	effect.global_position = position + Vector3.UP * visual_height_offset
	effect.finish_chain()
	_closing_effects.append(effect)
	effect = null
	if _closing_effects.size() > 2:
		_closing_effects.pop_front().queue_free()
	_keys.clear()
	_key_order.clear()

func _on_interrupted(_a = null, _b = null) -> void:
	_clear_active()
	_clear_closing()

func _provider_valid() -> bool:
	return is_instance_valid(provider) and not provider.is_queued_for_deletion() and provider.has_method("is_gathering") and provider.has_method("gather_position")

func _world_valid() -> bool:
	return is_instance_valid(world) and not world.is_queued_for_deletion()

func _clear_effect() -> void:
	if is_instance_valid(effect): effect.queue_free()
	effect = null
	_keys.clear()
	_key_order.clear()

func clear() -> void:
	_clear_effect()
	_clear_closing()
	if is_instance_valid(provider) and provider.has_signal("gather_chain_ended") and provider.is_connected("gather_chain_ended", _on_chain_ended): provider.disconnect("gather_chain_ended", _on_chain_ended)
	if is_instance_valid(controller):
		if controller.combo.cancelled.is_connected(_on_interrupted): controller.combo.cancelled.disconnect(_on_interrupted)
		if controller.combo.weapon_changed.is_connected(_on_interrupted): controller.combo.weapon_changed.disconnect(_on_interrupted)
	provider = null
	world = null
	controller = null

func _clear_active() -> void:
	_clear_effect()

func _clear_closing() -> void:
	for closing in _closing_effects:
		if is_instance_valid(closing): closing.queue_free()
	_closing_effects.clear()

func _exit_tree() -> void:
	clear()
