extends Control

@onready var count_label: Label = $BagIcon/SeedCountLabel

func _ready():
	var inv = _get_inventory()
	if inv:
		inv.seed_count_changed.connect(_on_seed_count_changed)
		_on_seed_count_changed(inv.get_seed_count())

func _get_inventory():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("SeedInventory")
	return null

func _on_seed_count_changed(new_count: int) -> void:
	if count_label:
		count_label.text = str(new_count)
