extends Area2D
class_name Telephone

var player_in_range: bool = false

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("telephone")

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func interact():
	if not player_in_range:
		return
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var shop_ui = main.get_node_or_null("CanvasLayer/TelephoneShopUI")
	if shop_ui and shop_ui.has_method("open_shop"):
		shop_ui.open_shop()
		var am = get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_interface_click"):
			am.play_interface_click()
