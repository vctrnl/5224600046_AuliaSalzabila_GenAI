extends Control

var prompt_label: Label
var current_target = null
var temp_prompt_text: String = ""
var temp_prompt_time_left: float = 0.0

func _ready():
	prompt_label = get_node_or_null("PromptLabel")
	if prompt_label:
		prompt_label.visible = false

func _is_shop_open() -> bool:
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return false
	var shop = main.get_node_or_null("CanvasLayer/TelephoneShopUI")
	return shop != null and shop.visible and shop.get("is_open") == true

func _get_carry_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("PlantCarryManager")
	return null

func _show_carry_place_prompt_if_needed(player):
	var carry = _get_carry_manager()
	if carry and carry.is_carrying() and prompt_label and player:
		current_target = null
		var pname = Plant.get_species_name(carry.get_carried_id())
		if pname != "":
			prompt_label.text = "E - Place Plant (" + pname + ")"
		else:
			prompt_label.text = "E - Place Plant"
		prompt_label.visible = true
		var screen_pos = get_viewport().get_canvas_transform() * player.global_position
		prompt_label.position = screen_pos - Vector2(prompt_label.size.x / 2, 48)
		return
	if prompt_label:
		prompt_label.visible = false
	current_target = null

func show_temporary_prompt(text: String, duration: float = 1.2):
	temp_prompt_text = text
	temp_prompt_time_left = duration
	if prompt_label:
		prompt_label.text = text
		prompt_label.visible = true
		var player = get_tree().root.find_child("Zane", true, false)
		if player:
			var screen_pos = get_viewport().get_canvas_transform() * player.global_position
			prompt_label.position = screen_pos - Vector2(prompt_label.size.x / 2, 48)

func _process(delta: float):
	if temp_prompt_time_left > 0.0:
		temp_prompt_time_left -= delta
		if temp_prompt_time_left <= 0.0:
			temp_prompt_time_left = 0.0
			temp_prompt_text = ""
		else:
			if prompt_label:
				prompt_label.text = temp_prompt_text
				prompt_label.visible = true
				var zane_node = get_tree().root.find_child("Zane", true, false)
				if zane_node:
					var screen_pos = get_viewport().get_canvas_transform() * zane_node.global_position
					prompt_label.position = screen_pos - Vector2(prompt_label.size.x / 2, 48)
			return

	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		if prompt_label:
			prompt_label.visible = false
		return
	
	if _is_shop_open():
		if prompt_label:
			prompt_label.visible = false
		current_target = null
		return
	
	var player = get_tree().get_first_node_in_group("player")
	if not player:
		player = get_tree().root.find_child("Zane", true, false)
	if not player:
		if prompt_label:
			prompt_label.visible = false
		return
	
	var interactables = []
	for group_name in ["soil_plot", "water_well", "telephone", "delivery_package", "rare_plant_display", "world_plant", "packing_station"]:
		var nodes = get_tree().get_nodes_in_group(group_name)
		for obj in nodes:
			if is_instance_valid(obj) and obj.has_method("interact") and obj.get("player_in_range") == true:
				interactables.append(obj)
	
	if interactables.is_empty():
		_show_carry_place_prompt_if_needed(player)
		return
	
	var nearest = null
	var nearest_dist = 1000000.0
	for obj in interactables:
		var dist = player.global_position.distance_to(obj.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = obj
	
	var in_range = nearest != null and (nearest_dist < 90 or (nearest.get("player_in_range") == true and nearest_dist < 150))
	if in_range and prompt_label:
		var text = _get_prompt_text(nearest)
		# If carrying a plant and near a soil plot, prefer plant placement context only for special cases;
		# but soil plot/water well/telephone/package interactions take priority when in range.
		if text != "":
			current_target = nearest
			prompt_label.text = text
			prompt_label.visible = true
			var screen_pos = get_viewport().get_canvas_transform() * nearest.global_position
			prompt_label.position = screen_pos - Vector2(prompt_label.size.x / 2, 40)
		else:
			_show_carry_place_prompt_if_needed(player)
	else:
		_show_carry_place_prompt_if_needed(player)

func _get_prompt_text(obj) -> String:
	if obj.is_in_group("soil_plot"):
		if obj.plot_state == 0: # EMPTY
			var inv = null
			var main = get_tree().root.get_node_or_null("Main")
			if main:
				inv = main.get_node_or_null("SeedInventory")
			if inv and inv.has_seed():
				return "E - Plant Seed"
			else:
				return "No Seeds"
		if obj.current_plant and obj.current_plant.is_mature():
			var carry = _get_carry_manager()
			if carry and carry.is_carrying():
				return "Hands Full"
			return "E - Harvest"
		if obj.current_plant and not obj.current_plant.is_mature():
			if obj.watering_cooldown_active:
				return "Watering Cooldown"
			if obj.current_plant.growth_stage == obj.current_plant.GrowthStage.YOUNG_PLANT and obj.current_plant.is_maturing:
				if obj.current_plant.has_method("get_growth_percentage"):
					var pct = int(obj.current_plant.get_growth_percentage())
					pct = clamp(pct, 0, 100)
					return "Growing: " + str(pct) + "%"
				# Fallback from actual timer
				if obj.current_plant.maturation_timer:
					var elapsed = obj.current_plant.MATURATION_DURATION - obj.current_plant.maturation_timer.time_left
					var pct2 = int(clamp((elapsed / obj.current_plant.MATURATION_DURATION) * 100.0, 0.0, 100.0))
					return "Growing: " + str(pct2) + "%"
				return "Growing: 0%"
			var can = null
			var main2 = get_tree().root.get_node_or_null("Main")
			if main2:
				can = main2.get_node_or_null("WateringCan")
			if can and can.has_water():
				return "E - Water Plant"
			else:
				return "Watering Can Empty - Visit Well"
	elif obj.is_in_group("water_well"):
		var can = null
		var main = get_tree().root.get_node_or_null("Main")
		if main:
			can = main.get_node_or_null("WateringCan")
		if can and can.is_full():
			return "Watering Can Full"
		else:
			return "E - Refill Water"
	elif obj.is_in_group("telephone"):
		return "E - Use Phone"
	elif obj.is_in_group("delivery_package"):
		return "E - Collect Package"
	elif obj.is_in_group("world_plant"):
		var carry = _get_carry_manager()
		if carry and carry.is_carrying():
			return "Hands Full"
		var pname = ""
		if obj.has_method("get_display_name"):
			pname = obj.get_display_name()
		elif obj.has_method("get_plant_id"):
			pname = Plant.get_species_name(obj.get_plant_id())
		if pname != "" and pname != "Ordinary Plant":
			return "E - Pick Up (" + pname + ")"
		return "E - Pick Up"
	elif obj.is_in_group("rare_plant_display"):
		var carry = _get_carry_manager()
		if carry and carry.is_carrying():
			if obj.has_method("get_prompt_for_carry"):
				return obj.get_prompt_for_carry(carry)
			var cat = carry.get_carried_category()
			if cat != 1:
				return "Rare Plants Only"
			if obj.has_method("is_species_collected") and obj.is_species_collected(carry.get_carried_id()):
				return "Already Collected"
			if obj.has_method("is_full") and obj.is_full():
				return "Collection Complete"
			return "E - Place"
		return ""
	elif obj.is_in_group("packing_station"):
		var carry = _get_carry_manager()
		if not carry or not carry.is_carrying():
			return ""
		var cat = carry.get_carried_category()
		if cat != 0 and cat != 1:
			return ""
		if obj.has_method("is_full") and obj.is_full():
			return "Package Full"
		return "E - Pack Plant"
	return ""
