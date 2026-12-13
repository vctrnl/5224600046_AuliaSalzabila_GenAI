extends Area2D
class_name WorldPlant

var plant_data: Dictionary = {}
var player_in_range: bool = false

@onready var sprite: Sprite2D = $Sprite2D

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("world_plant")
	update_visual()

func setup_from_data(data: Dictionary) -> void:
	plant_data = data.duplicate(true)
	update_visual()

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func get_plant_category() -> int:
	return int(plant_data.get("plant_category", 0))

func get_plant_id() -> String:
	return str(plant_data.get("plant_id", ""))

func interact():
	if not player_in_range:
		return
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var carry = main.get_node_or_null("PlantCarryManager")
	if not carry:
		return
	if carry.is_carrying():
		return
	if carry.pickup_plant(plant_data):
		var am = get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_interface_click"):
			am.play_interface_click()
		queue_free()

func get_display_name() -> String:
	return Plant.get_species_name(str(plant_data.get("plant_id", "")))

func update_visual():
	if not sprite:
		sprite = get_node_or_null("Sprite2D")
	if not sprite:
		return
	var category = int(plant_data.get("plant_category", 0))
	var stage = int(plant_data.get("growth_stage", 3))
	var plant_id = str(plant_data.get("plant_id", ""))
	# Placed world plants are harvested potted plants
	var tex = Plant.get_cached_texture(Plant.get_pot_texture_path(plant_id, category))
	if tex:
		sprite.texture = tex
		sprite.modulate = Color(1, 1, 1, 1)
		sprite.scale = Plant.get_visual_scale_for_texture(tex, stage, true)
		return
	# Fallback
	var col = Plant.get_species_color(plant_id, category, stage)
	sprite.modulate = col
	match stage:
		0:
			sprite.scale = Vector2(0.3, 0.3)
		1:
			sprite.scale = Vector2(0.5, 0.5)
		2:
			sprite.scale = Vector2(0.7, 0.7)
		3:
			sprite.scale = Vector2(1.0, 1.0)
		_:
			sprite.scale = Vector2(1.0, 1.0)
