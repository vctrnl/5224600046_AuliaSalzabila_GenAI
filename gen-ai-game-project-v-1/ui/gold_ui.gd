extends Control

@onready var gold_label: Label = $CoinIcon/GoldLabel

func _ready():
	var gm = _get_gold_manager()
	if gm:
		gm.gold_changed.connect(_on_gold_changed)
		_on_gold_changed(gm.get_gold())

func _get_gold_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("GoldManager")
	return null

func _on_gold_changed(new_amount: int) -> void:
	if gold_label:
		gold_label.text = str(new_amount) + " G"
