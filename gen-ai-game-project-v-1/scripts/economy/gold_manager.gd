extends Node
class_name GoldManager

signal gold_changed(new_amount: int)

@export var initial_gold: int = 300

var gold: int = 0
var _initialized: bool = false

func _ready():
	if not _initialized:
		gold = max(0, initial_gold)
		_initialized = true
		emit_signal("gold_changed", gold)

func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	emit_signal("gold_changed", gold)

func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return false
	if gold < amount:
		return false
	gold -= amount
	emit_signal("gold_changed", gold)
	return true

func has_enough_gold(amount: int) -> bool:
	return gold >= amount

func get_gold() -> int:
	return gold
