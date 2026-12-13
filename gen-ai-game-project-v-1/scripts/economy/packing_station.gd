extends Area2D
class_name PackingStation

const CAPACITY: int = 3

var player_in_range: bool = false
var packed_plants: Array = []

@onready var slot_container: Node2D = $SlotContainer
@onready var package_label: Label = $PackageLabel

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("packing_station")
	_update_visuals()

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func is_full() -> bool:
	return packed_plants.size() >= CAPACITY

func get_count() -> int:
	return packed_plants.size()

func get_capacity() -> int:
	return CAPACITY

func get_package_data() -> Array:
	return packed_plants.duplicate(true)

func clear_package():
	packed_plants.clear()
	_update_visuals()

func interact():
	if not player_in_range:
		return
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var carry = main.get_node_or_null("PlantCarryManager")
	if not carry or not carry.is_carrying():
		return
	if is_full():
		return
	var data = carry.get_carried_data()
	var category = int(data.get("plant_category", -1))
	# Accept Ordinary (0) and Rare/Mutated (1)
	if category != 0 and category != 1:
		return
	if packed_plants.size() >= CAPACITY:
		return
	# Pack plant: store full plant data, clear carry only after success
	packed_plants.append(data.duplicate(true))
	carry.clear_carried()
	_update_visuals()
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func _update_visuals():
	if package_label:
		package_label.text = "PACKAGE: %d / %d" % [packed_plants.size(), CAPACITY]
	if not slot_container:
		return
	for i in range(CAPACITY):
		var slot = slot_container.get_node_or_null("Slot%d" % i)
		if not slot:
			continue
		var fill = slot.get_node_or_null("Fill")
		if i < packed_plants.size():
			if fill:
				fill.visible = true
				var d = packed_plants[i]
				var cat = int(d.get("plant_category", 0))
				var stage = int(d.get("growth_stage", 3))
				var pid = str(d.get("plant_id", ""))
				var tex = Plant.get_cached_texture(Plant.get_pot_texture_path(pid, cat))
				if tex:
					fill.texture = tex
					fill.modulate = Color(1, 1, 1, 1)
					fill.scale = Plant.get_visual_scale_for_texture(tex, stage, true) * 0.55
				else:
					fill.modulate = Plant.get_species_color(pid, cat, stage)
		else:
			if fill:
				fill.visible = false
