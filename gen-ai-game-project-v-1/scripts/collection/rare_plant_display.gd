extends Area2D
class_name RarePlantDisplay

signal collection_completed

const SLOT_COUNT: int = 15

@export var label_gap: float = 2.0
@export var label_width: float = 40.0

var player_in_range: bool = false
var slots: Array = []
var collection_count: int = 0
var collected_species: Dictionary = {} # plant_id -> true
var ending_triggered: bool = false

@onready var slots_container: Node2D = $SlotsContainer
@onready var counter_label: Label = $CounterLabel

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("rare_plant_display")
	_init_slots()
	_update_counter()

func _get_species_order() -> Array:
	# Use Plant.RARE_SPECIES order as required
	return Plant.RARE_SPECIES

func _init_slots():
	# Bind permanent scene slots; do not create/reposition/delete slot nodes.
	slots.clear()
	collected_species.clear()
	collection_count = 0
	ending_triggered = false

	var species_order = _get_species_order()
	for i in range(SLOT_COUNT):
		var spec = species_order[i] if i < species_order.size() else {"id": "unknown_%d" % i, "name": "Unknown", "color": Color(1,1,1)}
		var slot_node = _get_slot_node(i)
		var slot = {
			"index": i,
			"occupied": false,
			"plant_data": {},
			"plant_id": str(spec.get("id", "")),
			"species_name": str(spec.get("name", "")),
			"species_color": spec.get("color", Color(1,1,1)),
			"node": slot_node
		}
		slots.append(slot)
		_configure_slot_node(slot_node, slot)
		_update_slot_visual(i)

func _get_slot_node(index: int) -> Node2D:
	if not slots_container:
		return null
	var node = slots_container.get_node_or_null("Slot_%02d" % index)
	if node == null:
		node = slots_container.get_node_or_null("Slot_%d" % index)
	return node as Node2D

func _configure_slot_node(slot_node: Node2D, slot: Dictionary) -> void:
	if not slot_node or not is_instance_valid(slot_node):
		return
	# Only configure content/visibility; do not touch slot node position/scale.
	var name_label = slot_node.get_node_or_null("NameLabel")
	if name_label and name_label is Label:
		name_label.text = str(slot.get("species_name", ""))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		name_label.add_theme_font_size_override("font_size", 7)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.clip_text = false
		name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		name_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		name_label.modulate = Color(0.75, 0.75, 0.75, 0.8)
	var silhouette = slot_node.get_node_or_null("Silhouette")
	if silhouette and silhouette is Sprite2D:
		silhouette.visible = false
	var plant_vis = _get_plant_sprite(slot_node)
	if plant_vis and plant_vis is Sprite2D:
		plant_vis.visible = false
		# Do not overwrite PlantSprite position/scale; user can adjust in editor.

func _get_plant_sprite(slot_node: Node) -> Sprite2D:
	if not slot_node:
		return null
	var n = slot_node.get_node_or_null("PlantSprite")
	if n == null:
		n = slot_node.get_node_or_null("PlantVisual")
	return n as Sprite2D

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true
		_update_all_label_visibility()

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false
		_update_all_label_visibility()

func is_full() -> bool:
	return collection_count >= SLOT_COUNT

func is_species_collected(plant_id: String) -> bool:
	return collected_species.has(plant_id)

func can_accept_carried(carry) -> bool:
	if not carry or not carry.is_carrying():
		return false
	var cat = int(carry.get_carried_category())
	if cat != 1: # MUTATED/RARE
		return false
	var pid = str(carry.get_carried_id())
	if pid == "" or not _is_known_rare_species(pid):
		return false
	if is_species_collected(pid):
		return false
	if is_full():
		return false
	return true

func _is_known_rare_species(plant_id: String) -> bool:
	for s in Plant.RARE_SPECIES:
		if str(s.get("id", "")) == plant_id:
			return true
	return false

func get_prompt_for_carry(carry) -> String:
	if not carry or not carry.is_carrying():
		return ""
	var cat = int(carry.get_carried_category())
	if cat != 1:
		return "Rare Plants Only"
	var pid = str(carry.get_carried_id())
	if pid == "" or not _is_known_rare_species(pid):
		return "Rare Plants Only"
	if is_species_collected(pid):
		return "Already Collected"
	if is_full():
		return "Collection Complete"
	var spec = Plant.get_species_by_id(pid)
	var sname = str(spec.get("name", ""))
	if sname != "":
		return "E - Place (" + sname + ")"
	return "E - Place"

func interact():
	if not player_in_range:
		return
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var carry = main.get_node_or_null("PlantCarryManager")
	if not carry or not carry.is_carrying():
		return
	var cat = int(carry.get_carried_category())
	if cat != 1:
		return
	var pid = str(carry.get_carried_id())
	if pid == "" or not _is_known_rare_species(pid):
		return
	if is_species_collected(pid):
		return # Keep plant in hands
	if is_full():
		return
	_place_species(carry, pid)

func _place_species(carry, plant_id: String):
	for i in range(slots.size()):
		var slot = slots[i]
		if str(slot.get("plant_id", "")) != plant_id:
			continue
		if slot["occupied"]:
			return
		var data = carry.get_carried_data()
		# Validate data matches
		if str(data.get("plant_id", "")) != plant_id:
			return
		slot["occupied"] = true
		slot["plant_data"] = data.duplicate(true)
		collected_species[plant_id] = true
		collection_count += 1
		carry.clear_carried()
		_update_slot_visual(i)
		_update_counter()
		var am = get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_interface_click"):
			am.play_interface_click()
		_check_completion()
		return

func is_collection_complete() -> bool:
	return collection_count >= SLOT_COUNT

func _check_completion():
	if ending_triggered:
		return
	if not is_collection_complete():
		return
	ending_triggered = true
	print("[RarePlantDisplay] Collection complete: %d/%d" % [collection_count, SLOT_COUNT])
	emit_signal("collection_completed")
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("trigger_true_ending"):
		sm.call_deferred("trigger_true_ending")

func _update_all_label_visibility() -> void:
	for i in range(slots.size()):
		_update_label_for_slot(i)

func _get_slot_anchor(slot_node: Node2D) -> Vector2:
	var silhouette = slot_node.get_node_or_null("Silhouette")
	if silhouette and silhouette is Node2D:
		return silhouette.position
	return Vector2.ZERO

func _update_label_for_slot(index: int) -> void:
	if index < 0 or index >= slots.size():
		return
	var slot = slots[index]
	var slot_node = slot.get("node", null)
	if not slot_node or not is_instance_valid(slot_node):
		return
	var name_label = slot_node.get_node_or_null("NameLabel")
	if not name_label or not (name_label is Label):
		return
	var occupied = bool(slot.get("occupied", false))
	# Uncollected labels always hidden; collected labels visible only when player is in range.
	name_label.visible = occupied and player_in_range
	if not occupied:
		return

	var silhouette = slot_node.get_node_or_null("Silhouette")
	var plant_vis = _get_plant_sprite(slot_node)
	var anchor = _get_slot_anchor(slot_node)
	var half_h := 11.0
	if plant_vis and plant_vis is Sprite2D and plant_vis.texture:
		half_h = plant_vis.texture.get_height() * abs(plant_vis.scale.y) * 0.5
	elif silhouette and silhouette is Sprite2D and silhouette.texture:
		half_h = silhouette.texture.get_height() * abs(silhouette.scale.y) * 0.5

	var label_w = max(20.0, label_width)
	var label_h = 20.0
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.clip_text = false
	name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	name_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.size = Vector2(label_w, label_h)
	name_label.position = Vector2(round(anchor.x - label_w * 0.5), round(anchor.y + half_h + label_gap))
	name_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _update_slot_visual(index: int):
	if index < 0 or index >= slots.size():
		return
	var slot = slots[index]
	var slot_node = slot.get("node", null)
	if not slot_node or not is_instance_valid(slot_node):
		slot_node = _get_slot_node(index)
		slot["node"] = slot_node
	if not slot_node or not is_instance_valid(slot_node):
		return
	var silhouette = slot_node.get_node_or_null("Silhouette")
	var plant_vis = _get_plant_sprite(slot_node)
	var name_label = slot_node.get_node_or_null("NameLabel")
	if slot["occupied"]:
		if silhouette:
			silhouette.visible = false
		if plant_vis:
			# Silhouette is the manual placement anchor for occupied slot visuals.
			if silhouette:
				plant_vis.position = silhouette.position
			plant_vis.visible = true
			_apply_plant_visual(plant_vis, slot["plant_data"])
		if name_label:
			name_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_update_label_for_slot(index)
	else:
		if silhouette:
			silhouette.visible = false
		if plant_vis:
			plant_vis.visible = false
		if name_label:
			name_label.visible = false
			name_label.modulate = Color(0.75, 0.75, 0.75, 0.8)

func _apply_plant_visual(sprite: Sprite2D, data: Dictionary):
	var category = int(data.get("plant_category", 0))
	var stage = int(data.get("growth_stage", 3))
	var plant_id = str(data.get("plant_id", ""))
	# Collected rare plants display as potted artwork
	var tex = Plant.get_cached_texture(Plant.get_pot_texture_path(plant_id, category))
	if tex:
		sprite.texture = tex
		sprite.modulate = Color(1, 1, 1, 1)
		sprite.scale = Plant.get_visual_scale_for_texture(tex, stage, true) * 0.72
		# Do not overwrite sprite position; manual editor control is preserved.
		return
	var col = Plant.get_species_color(plant_id, category, stage)
	sprite.modulate = col
	# Do not overwrite sprite scale/position for fallback either.

func _update_counter():
	if counter_label:
		counter_label.text = "RARE PLANTS: %d / %d" % [collection_count, SLOT_COUNT]

func get_collection_count() -> int:
	return collection_count
