extends Node
class_name SeedInventory

signal seed_count_changed(new_count: int)

@export var initial_seed_count: int = 3

var seed_count: int = 0
var _initialized: bool = false

func _ready():
	if not _initialized:
		seed_count = max(0, initial_seed_count)
		_initialized = true
		emit_signal("seed_count_changed", seed_count)

func add_seed(amount: int) -> void:
	if amount <= 0:
		return
	seed_count += amount
	emit_signal("seed_count_changed", seed_count)

func remove_seed(amount: int) -> bool:
	if amount <= 0:
		return false
	if seed_count < amount:
		return false
	seed_count -= amount
	emit_signal("seed_count_changed", seed_count)
	return true

func has_seed() -> bool:
	return seed_count > 0

func get_seed_count() -> int:
	return seed_count
