class_name EnemyWeakeningState
extends RefCounted

signal changed(stack_count: int, damage_bonus: float)

var _stack_count := 0
var _seconds_left := 0.0
var _damage_bonus_per_hit := 0.0
var _maximum_damage_bonus := 0.0
var _expiry_seconds := 0.0

func apply_hit(tuning: EnemyWeakeningTuning) -> void:
	if tuning == null or not tuning.validate().is_empty():
		return
	_damage_bonus_per_hit = tuning.damage_bonus_per_hit
	_maximum_damage_bonus = tuning.maximum_damage_bonus
	_expiry_seconds = tuning.expiry_seconds
	_seconds_left = _expiry_seconds
	var previous := _stack_count
	var ratio := _maximum_damage_bonus / _damage_bonus_per_hit
	# Exact decimal caps can divide slightly above an integer (0.14 / 0.02).
	var stack_cap := maxi(1, int(ceil(ratio - maxf(1.0, absf(ratio)) * 0.00000001)))
	_stack_count = mini(_stack_count + 1, stack_cap)
	if _stack_count != previous:
		changed.emit(_stack_count, get_damage_multiplier() - 1.0)

func advance(delta: float) -> void:
	if _stack_count <= 0 or not is_finite(delta) or delta <= 0.0:
		return
	_seconds_left = maxf(0.0, _seconds_left - delta)
	if _seconds_left <= 0.0:
		clear()

func clear() -> void:
	if _stack_count == 0:
		return
	_stack_count = 0
	_seconds_left = 0.0
	changed.emit(0, 0.0)

func get_stack_count() -> int:
	return _stack_count

func get_damage_multiplier() -> float:
	if _stack_count <= 0:
		return 1.0
	return 1.0 + minf(_stack_count * _damage_bonus_per_hit, _maximum_damage_bonus)
