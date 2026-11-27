class_name SeededRng
extends RefCounted

const MODULUS: int = 2147483647
const MULTIPLIER: int = 16807

var state: int = 193901


func _init(initial_seed: int = 193901) -> void:
	set_seed(initial_seed)


func set_seed(value: int) -> void:
	var normalized: int = absi(value) % MODULUS
	if normalized == 0:
		normalized = 1
	state = normalized


func next_int() -> int:
	state = (state * MULTIPLIER) % MODULUS
	if state <= 0:
		state += MODULUS - 1
	return state


func next_float() -> float:
	return float(next_int()) / float(MODULUS)


func next_range_int(min_value: int, max_value: int) -> int:
	if max_value <= min_value:
		return min_value
	var span: int = max_value - min_value + 1
	return min_value + (next_int() % span)


func chance(probability_0_to_1: float) -> bool:
	var clamped: float = clampf(probability_0_to_1, 0.0, 1.0)
	if clamped <= 0.0:
		return false
	if clamped >= 1.0:
		return true
	return next_float() < clamped
