extends Area2D
class_name SoilPlot

const WATERING_COOLDOWN: float = 1.0

enum PlotState {
	EMPTY,
	OCCUPIED
}

@export var plot_state: PlotState = PlotState.EMPTY

var current_plant = null
var player_in_range: bool = false
var watering_cooldown_active: bool = false
var cooldown_timer: Timer = null

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var old_prompt = get_node_or_null("InteractionPrompt")
	if old_prompt:
		old_prompt.visible = false
	_hide_plant_visuals()

func _hide_plant_visuals() -> void:
	var root = get_node_or_null("PlantVisualRoot")
	if root == null:
		return
	for anchor_name in ["SeedAnchor", "SproutAnchor", "YoungPlantAnchor", "MaturePlantAnchor"]:
		var anchor = root.get_node_or_null(anchor_name)
		if anchor == null:
			continue
		for child in anchor.get_children():
			if child is Sprite2D:
				child.visible = false

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func get_watering_can():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("WateringCan")
	return null

func get_seed_inventory():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("SeedInventory")
	return null

func get_carry_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("PlantCarryManager")
	return null

func start_cooldown():
	watering_cooldown_active = true
	if cooldown_timer:
		cooldown_timer.queue_free()
	cooldown_timer = Timer.new()
	add_child(cooldown_timer)
	cooldown_timer.wait_time = WATERING_COOLDOWN
	cooldown_timer.one_shot = true
	cooldown_timer.timeout.connect(_on_cooldown_complete)
	cooldown_timer.start()

func _on_cooldown_complete():
	watering_cooldown_active = false
	if cooldown_timer:
		cooldown_timer.queue_free()
		cooldown_timer = null

func interact():
	if not player_in_range:
		return
	
	if plot_state == PlotState.EMPTY:
		plant_seed()
		return
	
	if current_plant and current_plant.is_mature():
		harvest()
		return
	
	if current_plant and not current_plant.is_mature():
		if watering_cooldown_active:
			return
		if current_plant.growth_stage == current_plant.GrowthStage.YOUNG_PLANT and current_plant.is_maturing:
			return
		if current_plant.can_be_watered():
			water()
		return

func plant_seed():
	var inv = get_seed_inventory()
	if not inv or not inv.has_seed():
		return
	var plant_scene = load("res://scenes/plants/plant.tscn")
	if not plant_scene:
		return
	if not inv.remove_seed(1):
		return
	current_plant = plant_scene.instantiate()
	add_child(current_plant)
	current_plant.position = Vector2.ZERO
	if current_plant.has_method("roll_plant_type"):
		current_plant.roll_plant_type()
	plot_state = PlotState.OCCUPIED
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_planting_seed"):
		am.play_planting_seed()

func water():
	if not current_plant:
		return
	if watering_cooldown_active:
		return
	if not current_plant.can_be_watered():
		return
	var can = get_watering_can()
	if can and can.has_water():
		if can.use_water():
			if current_plant.water_plant():
				start_cooldown()
				var am = get_node_or_null("/root/AudioManager")
				if am and am.has_method("play_watering"):
					am.play_watering()

func harvest():
	if not current_plant:
		return
	if not current_plant.can_be_harvested():
		return
	var carry = get_carry_manager()
	if carry and carry.is_carrying():
		return
	var data = {}
	if current_plant.has_method("get_plant_data"):
		data = current_plant.get_plant_data()
	else:
		data = {
			"plant_category": 0,
			"plant_id": "ordinary_proto",
			"growth_stage": 3,
			"water_count": 0,
			"is_maturing": false,
			"type_rolled": true
		}
	if carry:
		if not carry.pickup_plant(data):
			return
	if current_plant.has_method("cleanup"):
		current_plant.cleanup()
	current_plant.queue_free()
	current_plant = null
	plot_state = PlotState.EMPTY
	_hide_plant_visuals()
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()
