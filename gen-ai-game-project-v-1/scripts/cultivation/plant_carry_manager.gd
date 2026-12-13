extends Node
class_name PlantCarryManager

signal carried_changed(is_carrying: bool)

var carried_plant_data: Dictionary = {}
var is_carrying_plant: bool = false

var carried_visual: Node2D = null
var carried_sprite: Sprite2D = null

func _ready():
	_create_carried_visual()

func _process(_delta: float):
	_update_carried_visual_position()

func _create_carried_visual():
	carried_visual = Node2D.new()
	carried_visual.name = "CarriedPlantVisual"
	carried_visual.visible = false
	carried_visual.z_index = 20
	add_child(carried_visual)

	carried_sprite = Sprite2D.new()
	carried_sprite.name = "Sprite2D"
	var tex = PlaceholderTexture2D.new()
	tex.size = Vector2(16, 16)
	carried_sprite.texture = tex
	carried_visual.add_child(carried_sprite)

func _update_carried_visual_position():
	if not is_carrying_plant or not carried_visual:
		if carried_visual:
			carried_visual.visible = false
		return
	var player = _get_player()
	if not player:
		carried_visual.visible = false
		return
	carried_visual.visible = true

	var facing = str(player.get("_facing")) if player.get("_facing") != null else "down"
	var last_x = float(player.get("_last_move_x")) if player.get("_last_move_x") != null else 1.0
	var flip_left = last_x < 0.0
	var anim = player.get_node_or_null("AnimatedSprite2D")
	if anim and anim is AnimatedSprite2D:
		flip_left = anim.flip_h and facing == "side"

	var offset = Vector2(18, -74)
	match facing:
		"up":
			offset = Vector2(12 if not flip_left else -4, -82)
			carried_visual.z_index = 0
		"down":
			offset = Vector2(16, -74)
			carried_visual.z_index = 20
		"side":
			offset = Vector2(-14 if flip_left else 22, -74)
			carried_visual.z_index = 20
		_:
			offset = Vector2(18, -74)
			carried_visual.z_index = 20

	carried_visual.global_position = player.global_position + offset

func _get_player():
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return null
	var player = main.get_node_or_null("Zane")
	if not player:
		player = get_tree().get_first_node_in_group("player")
	return player

func can_pickup() -> bool:
	return not is_carrying_plant

func is_carrying() -> bool:
	return is_carrying_plant

func get_carried_data() -> Dictionary:
	return carried_plant_data.duplicate(true)

func get_carried_category() -> int:
	return int(carried_plant_data.get("plant_category", 0))

func get_carried_id() -> String:
	return str(carried_plant_data.get("plant_id", ""))

func pickup_plant(data: Dictionary) -> bool:
	if is_carrying_plant:
		return false
	carried_plant_data = data.duplicate(true)
	is_carrying_plant = true
	_apply_visual_from_data(carried_plant_data)
	emit_signal("carried_changed", true)
	return true

func clear_carried() -> Dictionary:
	var data = carried_plant_data.duplicate(true)
	carried_plant_data = {}
	is_carrying_plant = false
	if carried_visual:
		carried_visual.visible = false
	emit_signal("carried_changed", false)
	return data

func _apply_visual_from_data(data: Dictionary):
	if not carried_sprite:
		return
	var category = int(data.get("plant_category", 0))
	var stage = int(data.get("growth_stage", 3))
	var plant_id = str(data.get("plant_id", ""))
	# Harvested/carried plants use potted artwork
	var tex = Plant.get_cached_texture(Plant.get_pot_texture_path(plant_id, category))
	if tex:
		carried_sprite.texture = tex
		carried_sprite.modulate = Color(1, 1, 1, 1)
		carried_sprite.scale = Plant.get_visual_scale_for_texture(tex, stage, true)
		return
	# Fallback
	var col = Plant.get_species_color(plant_id, category, stage)
	carried_sprite.modulate = col
	match stage:
		0:
			carried_sprite.scale = Vector2(0.3, 0.3)
		1:
			carried_sprite.scale = Vector2(0.5, 0.5)
		2:
			carried_sprite.scale = Vector2(0.7, 0.7)
		3:
			carried_sprite.scale = Vector2(1.0, 1.0)
		_:
			carried_sprite.scale = Vector2(1.0, 1.0)
