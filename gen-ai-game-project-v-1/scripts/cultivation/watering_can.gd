extends Node
class_name WateringCan

signal water_changed(current: int, max_amount: int)

@export var max_water: int = 10
var current_water: int = 10

func _ready():
	emit_signal("water_changed", current_water, max_water)

func has_water() -> bool:
	return current_water > 0

func use_water() -> bool:
	if not has_water():
		return false
	current_water -= 1
	if current_water < 0:
		current_water = 0
	emit_signal("water_changed", current_water, max_water)
	return true

func refill():
	current_water = max_water
	emit_signal("water_changed", current_water, max_water)

func is_full() -> bool:
	return current_water >= max_water
