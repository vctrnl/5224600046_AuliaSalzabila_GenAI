extends Node

var interact_pressed_last_frame: bool = false

func _process(_delta: float):
	var interact_pressed = Input.is_action_just_pressed("interact")
	
	if interact_pressed and not interact_pressed_last_frame:
		_interact_nearest()
	
	interact_pressed_last_frame = interact_pressed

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

func _get_player():
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return null
	var player = main.get_node_or_null("Zane")
	if not player:
		player = get_tree().get_first_node_in_group("player")
	return player

func _interact_nearest():
	if _is_shop_open():
		return
	var player = _get_player()
	if not player:
		return
	
	var interactables = []
	
	for group_name in ["soil_plot", "water_well", "telephone", "delivery_package", "rare_plant_display", "world_plant", "packing_station"]:
		var nodes = get_tree().get_nodes_in_group(group_name)
		for obj in nodes:
			if is_instance_valid(obj) and obj.has_method("interact"):
				interactables.append(obj)
	
	var nearest = null
	var nearest_dist = INF
	
	for obj in interactables:
		var dist = player.global_position.distance_to(obj.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = obj
	
	var in_range = nearest != null and (nearest_dist < 90 or (nearest.get("player_in_range") == true and nearest_dist < 150))
	if in_range:
		nearest.interact()
		return
	
	# No nearby interactable: if carrying, attempt placement
	var carry = _get_carry_manager()
	if carry and carry.is_carrying():
		_attempt_place_carried_plant(player, carry)

func _attempt_place_carried_plant(player, carry):
	var place_pos = player.global_position + Vector2(0, 24)
	if _is_position_on_soil_plot(place_pos):
		_show_temp_prompt("Cannot Place Here")
		return
	if _is_position_blocked(pos_to_check(place_pos)):
		_show_temp_prompt("Cannot Place Here")
		return
	# Place plant as world object
	var world_scene = load("res://scenes/plants/world_plant.tscn")
	if not world_scene:
		return
	var data = carry.get_carried_data()
	var world_plant = world_scene.instantiate()
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		main.add_child(world_plant)
	else:
		get_tree().current_scene.add_child(world_plant)
	world_plant.global_position = place_pos
	if world_plant.has_method("setup_from_data"):
		world_plant.setup_from_data(data)
	carry.clear_carried()
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func pos_to_check(pos: Vector2) -> Vector2:
	return pos

func _is_position_on_soil_plot(pos: Vector2) -> bool:
	var plots = get_tree().get_nodes_in_group("soil_plot")
	for plot in plots:
		if not is_instance_valid(plot):
			continue
		# Soil plots are 64x64, scaled ~1.8 in main scene -> ~115px. Use generous margin.
		var half = 65.0
		var ppos = plot.global_position
		if pos.x >= ppos.x - half and pos.x <= ppos.x + half and pos.y >= ppos.y - half and pos.y <= ppos.y + half:
			return true
	return false

func _is_position_blocked(pos: Vector2) -> bool:
	# Prevent accidental stacking with existing world plants
	var plants = get_tree().get_nodes_in_group("world_plant")
	for p in plants:
		if is_instance_valid(p) and p.global_position.distance_to(pos) < 28.0:
			return true
	return false

func _show_temp_prompt(text: String):
	# Show brief message via InteractionPromptUI if available
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var ui = main.get_node_or_null("CanvasLayer/InteractionPromptUI")
	if ui and ui.has_method("show_temporary_prompt"):
		ui.show_temporary_prompt(text)
