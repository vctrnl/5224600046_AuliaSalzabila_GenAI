extends Area2D
class_name WaterWell

var player_in_range: bool = false

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("water_well")
	var old_prompt = get_node_or_null("InteractionPrompt")
	if old_prompt:
		old_prompt.visible = false

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func interact():
	if not player_in_range:
		return
	var watering_can = get_node("/root/Main/WateringCan")
	if watering_can:
		if watering_can.is_full():
			return
		watering_can.refill()
		var am = get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_interface_click"):
			am.play_interface_click()
