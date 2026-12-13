extends Node

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 1
const GAMEPLAY_SCENE := "res://scenes/main.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const ENDING_SCENE := "res://scenes/ui/ending_scene.tscn"

var pending_action: String = "" # "", "load", "new"
var _is_changing_scene: bool = false
var _ending_triggered_runtime: bool = false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree = get_tree()
	if tree.has_signal("scene_changed") and not tree.scene_changed.is_connected(_on_scene_changed):
		tree.scene_changed.connect(_on_scene_changed)

func _on_scene_changed():
	_is_changing_scene = false
	print("[SaveManager] scene_changed: current=%s" % (get_tree().current_scene.scene_file_path if get_tree().current_scene else "null"))
	if pending_action == "":
		return
	var action = pending_action
	pending_action = ""
	# Wait for nodes to be ready
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var current = get_tree().current_scene
	if current == null:
		return
	if current.scene_file_path == GAMEPLAY_SCENE or current.name == "Main":
		if action == "load":
			_load_pending_save()
		elif action == "new":
			_prepare_new_game()

# ---------- Public API ----------

func has_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var data = _read_save_file()
	return _is_valid_save(data)

func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var abs_path = ProjectSettings.globalize_path(SAVE_PATH)
		DirAccess.remove_absolute(abs_path)

func start_play():
	if has_save():
		pending_action = "load"
	else:
		pending_action = "new"
	_change_scene(GAMEPLAY_SCENE)

func start_new_game():
	delete_save()
	pending_action = "new"
	_change_scene(GAMEPLAY_SCENE)

func go_home_from_pause() -> bool:
	# Save first, then go to menu
	print("[SaveManager] HOME selected: attempting save_game()")
	var ok = save_game()
	print("[SaveManager] save_game() result: %s" % ok)
	if not ok:
		push_warning("SaveManager: save failed before returning home")
		return false
	var scene_err = change_scene_to_main_menu()
	print("[SaveManager] change_scene_to_main_menu() result: %s" % scene_err)
	return scene_err == OK

func change_scene_to_main_menu() -> int:
	return _change_scene(MAIN_MENU_SCENE)

func restart_game():
	delete_save()
	pending_action = "new"
	_change_scene(GAMEPLAY_SCENE)

func quit_game():
	get_tree().quit()

func trigger_true_ending():
	if _ending_triggered_runtime:
		print("[SaveManager] Ending already triggered, ignoring")
		return
	if _is_changing_scene:
		print("[SaveManager] Scene change in progress, ending trigger deferred/ignored")
		return
	var cs = get_tree().current_scene
	if cs and cs.scene_file_path == ENDING_SCENE:
		return
	# Only trigger from gameplay
	if not cs or (cs.scene_file_path != GAMEPLAY_SCENE and cs.name != "Main"):
		print("[SaveManager] Ending trigger ignored: not in gameplay scene")
		return
	_ending_triggered_runtime = true
	print("[SaveManager] Triggering True Ending")
	# Save progress before ending so collection/progress is preserved
	var saved = save_game()
	print("[SaveManager] save_game() before ending: %s" % saved)
	# Ensure gameplay is not paused during ending
	get_tree().paused = false
	var err = _change_scene(ENDING_SCENE)
	print("[SaveManager] ending scene change err: %s" % err)
	if err != OK:
		_ending_triggered_runtime = false

func _change_scene(path: String) -> int:
	if _is_changing_scene:
		print("[SaveManager] Scene change already in progress, ignoring: %s" % path)
		return ERR_BUSY
	_is_changing_scene = true
	print("[SaveManager] change_scene_to_file request: %s (paused=%s)" % [path, get_tree().paused])
	var err = get_tree().change_scene_to_file(path)
	print("[SaveManager] change_scene_to_file error code: %s" % err)
	if err != OK:
		_is_changing_scene = false
		push_error("SaveManager: failed to change scene to %s (err %s)" % [path, err])
	return err

# ---------- Save / Load ----------

func save_game() -> bool:
	var main = _get_main()
	if not main:
		return false
	var data = collect_game_state(main)
	if not _is_valid_save_data_for_write(data):
		return false
	return _write_save_file(data)

func _read_save_file() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return {}
	var text = f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func _write_save_file(data: Dictionary) -> bool:
	# Write to temp then replace to avoid corrupting existing save
	var tmp_path = SAVE_PATH + ".tmp"
	var f = FileAccess.open(tmp_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	# Verify temp can be read
	var verify = FileAccess.open(tmp_path, FileAccess.READ)
	if not verify:
		return false
	var txt = verify.get_as_text()
	verify.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return false
	var abs_tmp = ProjectSettings.globalize_path(tmp_path)
	var abs_save = ProjectSettings.globalize_path(SAVE_PATH)
	# Remove existing then rename/copy
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(abs_save)
	var err = DirAccess.rename_absolute(abs_tmp, abs_save)
	if err != OK:
		# fallback copy
		var src = FileAccess.open(tmp_path, FileAccess.READ)
		var dst = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if not src or not dst:
			if src: src.close()
			if dst: dst.close()
			return false
		dst.store_buffer(src.get_buffer(src.get_length()))
		src.close(); dst.close()
		DirAccess.remove_absolute(abs_tmp)
	return FileAccess.file_exists(SAVE_PATH)

func _is_valid_save(data) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	if not data.has("player") or not data.has("gold"):
		return false
	return true

func _is_valid_save_data_for_write(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	return true

func _load_pending_save():
	var data = _read_save_file()
	if not _is_valid_save(data):
		_prepare_new_game()
		return
	var main = _get_main()
	if not main:
		return
	apply_game_state(main, data)

func _prepare_new_game():
	var main = _get_main()
	if not main:
		return
	reset_game_state(main)

# ---------- State collection ----------

func collect_game_state(main: Node) -> Dictionary:
	var data := {
		"version": SAVE_VERSION,
		"player": {},
		"gold": 300,
		"seeds": 3,
		"water": {"current": 10, "max": 10},
		"soil_plots": [],
		"carried_plant": null,
		"world_plants": [],
		"rare_collection": {"collected_species": {}, "count": 0},
		"packing_station": [],
		"delivery": {},
		"ending_unlocked": false,
	}

	var player = main.get_node_or_null("Zane")
	if player:
		data["player"] = {"x": player.global_position.x, "y": player.global_position.y}

	var gm = main.get_node_or_null("GoldManager")
	if gm and gm.has_method("get_gold"):
		data["gold"] = int(gm.get_gold())

	var inv = main.get_node_or_null("SeedInventory")
	if inv and inv.has_method("get_seed_count"):
		data["seeds"] = int(inv.get_seed_count())

	var wc = main.get_node_or_null("WateringCan")
	if wc:
		data["water"] = {"current": int(wc.current_water), "max": int(wc.max_water)}

	# Soil plots
	var plots = []
	var plot_nodes = main.get_tree().get_nodes_in_group("soil_plot")
	# Stable order by name
	plot_nodes.sort_custom(func(a, b): return str(a.name) < str(b.name))
	for p in plot_nodes:
		if not is_instance_valid(p):
			continue
		var pd = {
			"name": str(p.name),
			"plot_state": int(p.plot_state),
			"watering_cooldown_active": bool(p.watering_cooldown_active),
			"watering_cooldown_left": 0.0,
			"plant": null,
		}
		if p.cooldown_timer and is_instance_valid(p.cooldown_timer):
			pd["watering_cooldown_left"] = float(p.cooldown_timer.time_left)
		if p.current_plant and is_instance_valid(p.current_plant) and p.current_plant.has_method("get_plant_data"):
			pd["plant"] = p.current_plant.get_plant_data()
		plots.append(pd)
	data["soil_plots"] = plots

	# Carry
	var carry = main.get_node_or_null("PlantCarryManager")
	if carry and carry.is_carrying():
		data["carried_plant"] = carry.get_carried_data()
	else:
		data["carried_plant"] = null

	# World plants
	var world_plants = []
	for wp in main.get_tree().get_nodes_in_group("world_plant"):
		if not is_instance_valid(wp):
			continue
		if not wp.has_method("get_plant_data") and not ("plant_data" in wp):
			continue
		var wpd = wp.plant_data.duplicate(true) if "plant_data" in wp else {}
		world_plants.append({
			"x": wp.global_position.x,
			"y": wp.global_position.y,
			"plant_data": wpd
		})
	data["world_plants"] = world_plants

	# Rare collection
	var rpd = main.get_node_or_null("RarePlantDisplay")
	if rpd:
		var collected := {}
		# Save collected slot data by species id
		for slot in rpd.slots:
			if typeof(slot) != TYPE_DICTIONARY:
				continue
			if bool(slot.get("occupied", false)):
				var pid = str(slot.get("plant_id", ""))
				if pid != "":
					collected[pid] = slot.get("plant_data", {}).duplicate(true)
		data["rare_collection"] = {
			"collected_species": collected,
			"count": int(rpd.collection_count)
		}
		data["ending_unlocked"] = bool(int(rpd.collection_count) >= 15) or _ending_triggered_runtime

	# Packing station
	var ps = main.get_node_or_null("PackingStation")
	if ps and ps.has_method("get_package_data"):
		data["packing_station"] = ps.get_package_data()

	# Delivery
	var dm = main.get_node_or_null("DeliveryManager")
	if dm:
		var time_left = 0.0
		if dm.timer and is_instance_valid(dm.timer):
			time_left = float(dm.timer.time_left)
		data["delivery"] = {
			"state": int(dm.state),
			"delivery_type": int(dm.delivery_type),
			"pending_seed_amount": int(dm.pending_seed_amount),
			"pending_outgoing_plants": dm.pending_outgoing_plants.duplicate(true),
			"outgoing_reward_gold": int(dm.outgoing_reward_gold),
			"time_left": time_left,
			"delivery_duration": float(dm.delivery_duration),
		}

	data["ending_unlocked"] = bool(data.get("ending_unlocked", false)) or _ending_triggered_runtime
	return data

# ---------- Apply / Reset ----------

func apply_game_state(main: Node, data: Dictionary) -> void:
	# Reset transient runtime objects first
	_clear_runtime_objects(main)

	# Gold
	var gm = main.get_node_or_null("GoldManager")
	if gm:
		gm.gold = int(data.get("gold", 300))
		gm._initialized = true
		gm.emit_signal("gold_changed", gm.gold)

	# Seeds
	var inv = main.get_node_or_null("SeedInventory")
	if inv:
		inv.seed_count = max(0, int(data.get("seeds", 3)))
		inv._initialized = true
		inv.emit_signal("seed_count_changed", inv.seed_count)

	# Water
	var wc = main.get_node_or_null("WateringCan")
	if wc:
		var w = data.get("water", {})
		wc.max_water = int(w.get("max", wc.max_water))
		wc.current_water = clamp(int(w.get("current", wc.max_water)), 0, wc.max_water)
		wc.emit_signal("water_changed", wc.current_water, wc.max_water)

	# Player
	var player = main.get_node_or_null("Zane")
	if player and typeof(data.get("player")) == TYPE_DICTIONARY:
		var p = data["player"]
		player.global_position = Vector2(float(p.get("x", player.global_position.x)), float(p.get("y", player.global_position.y)))
		player.velocity = Vector2.ZERO

	# Soil plots
	_apply_soil_plots(main, data.get("soil_plots", []))

	# Carried plant
	var carry = main.get_node_or_null("PlantCarryManager")
	if carry:
		carry.clear_carried()
		var cp = data.get("carried_plant", null)
		if typeof(cp) == TYPE_DICTIONARY and not cp.is_empty():
			carry.pickup_plant(cp)

	# World plants
	_apply_world_plants(main, data.get("world_plants", []))

	# Rare collection
	_apply_rare_collection(main, data.get("rare_collection", {}))

	# Packing station
	var ps = main.get_node_or_null("PackingStation")
	if ps:
		ps.packed_plants = []
		var arr = data.get("packing_station", [])
		if typeof(arr) == TYPE_ARRAY:
			for item in arr:
				if typeof(item) == TYPE_DICTIONARY:
					ps.packed_plants.append(item.duplicate(true))
		if ps.has_method("_update_visuals"):
			ps._update_visuals()

	# Delivery
	_apply_delivery(main, data.get("delivery", {}))

	# Ending state - recognize unlocked ending without forcing re-collection
	var ending_unlocked = bool(data.get("ending_unlocked", false))
	var rpd2 = main.get_node_or_null("RarePlantDisplay")
	var collection_complete = false
	if rpd2 and rpd2.has_method("is_collection_complete"):
		collection_complete = rpd2.is_collection_complete()
	if ending_unlocked or collection_complete:
		_ending_triggered_runtime = true
		if rpd2:
			rpd2.ending_triggered = true
		print("[SaveManager] Ending recognized as unlocked/complete on load")

func reset_game_state(main: Node) -> void:
	# Fresh game - reset all managers to defaults
	_ending_triggered_runtime = false
	_clear_runtime_objects(main)

	var gm = main.get_node_or_null("GoldManager")
	if gm:
		gm.gold = max(0, int(gm.initial_gold))
		gm._initialized = true
		gm.emit_signal("gold_changed", gm.gold)

	var inv = main.get_node_or_null("SeedInventory")
	if inv:
		inv.seed_count = max(0, int(inv.initial_seed_count))
		inv._initialized = true
		inv.emit_signal("seed_count_changed", inv.seed_count)

	var wc = main.get_node_or_null("WateringCan")
	if wc:
		wc.current_water = int(wc.max_water)
		wc.emit_signal("water_changed", wc.current_water, wc.max_water)

	var player = main.get_node_or_null("Zane")
	if player:
		# Keep scene default; store current scene position as default by reloading? Better hardcode default start if known.
		# Zane start in main.tscn
		player.global_position = Vector2(343, 188)
		player.velocity = Vector2.ZERO

	# Soil plots reset
	for p in main.get_tree().get_nodes_in_group("soil_plot"):
		if not is_instance_valid(p):
			continue
		_reset_soil_plot(p)

	var carry = main.get_node_or_null("PlantCarryManager")
	if carry:
		carry.clear_carried()

	# Rare display reset
	var rpd = main.get_node_or_null("RarePlantDisplay")
	if rpd and rpd.has_method("_init_slots"):
		rpd._init_slots()
		rpd._update_counter()

	var ps = main.get_node_or_null("PackingStation")
	if ps:
		ps.packed_plants.clear()
		if ps.has_method("_update_visuals"):
			ps._update_visuals()

	var dm = main.get_node_or_null("DeliveryManager")
	if dm:
		_reset_delivery(dm)

func _clear_runtime_objects(main: Node):
	# Remove world plants
	for wp in main.get_tree().get_nodes_in_group("world_plant"):
		if is_instance_valid(wp):
			if wp.is_in_group("world_plant"):
				wp.remove_from_group("world_plant")
			wp.queue_free()
	# Remove delivery packages
	for pkg in main.get_tree().get_nodes_in_group("delivery_package"):
		if is_instance_valid(pkg):
			if pkg.is_in_group("delivery_package"):
				pkg.remove_from_group("delivery_package")
			pkg.queue_free()
	# Reset spawner ref
	var spawner = main.get_node_or_null("DeliverySpawner")
	if spawner:
		spawner.current_package = null

func _reset_soil_plot(p):
	if p.cooldown_timer and is_instance_valid(p.cooldown_timer):
		p.cooldown_timer.stop()
		p.cooldown_timer.queue_free()
	p.cooldown_timer = null
	p.watering_cooldown_active = false
	if p.current_plant and is_instance_valid(p.current_plant):
		if p.current_plant.has_method("cleanup"):
			p.current_plant.cleanup()
		p.current_plant.queue_free()
	p.current_plant = null
	p.plot_state = 0 # EMPTY
	if p.has_method("_hide_plant_visuals"):
		p._hide_plant_visuals()

func _apply_soil_plots(main: Node, plots_data: Array):
	var by_name := {}
	for p in main.get_tree().get_nodes_in_group("soil_plot"):
		if is_instance_valid(p):
			by_name[str(p.name)] = p
			_reset_soil_plot(p)
	if typeof(plots_data) != TYPE_ARRAY:
		return
	for pd in plots_data:
		if typeof(pd) != TYPE_DICTIONARY:
			continue
		var pname = str(pd.get("name", ""))
		if not by_name.has(pname):
			continue
		var plot = by_name[pname]
		var state = int(pd.get("plot_state", 0))
		var plant_data = pd.get("plant", null)
		if state == 1 and typeof(plant_data) == TYPE_DICTIONARY:
			var plant_scene = load("res://scenes/plants/plant.tscn")
			if plant_scene:
				var plant = plant_scene.instantiate()
				plot.add_child(plant)
				plot.current_plant = plant
				plot.plot_state = 1
				if plant.has_method("apply_plant_data"):
					plant.apply_plant_data(plant_data)
				else:
					# minimal fallback
					plant.plant_id = str(plant_data.get("plant_id", "ordinary_proto"))
					plant.plant_category = int(plant_data.get("plant_category", 0))
					plant.growth_stage = int(plant_data.get("growth_stage", 0))
					plant.type_rolled = true
					plant.update_visual()
		else:
			plot.plot_state = 0
			plot.current_plant = null
		# watering cooldown
		var cd_left = float(pd.get("watering_cooldown_left", 0.0))
		if bool(pd.get("watering_cooldown_active", false)) and cd_left > 0.0:
			plot.watering_cooldown_active = true
			plot.cooldown_timer = Timer.new()
			plot.add_child(plot.cooldown_timer)
			plot.cooldown_timer.wait_time = cd_left
			plot.cooldown_timer.one_shot = true
			plot.cooldown_timer.timeout.connect(plot._on_cooldown_complete)
			plot.cooldown_timer.start()
		else:
			plot.watering_cooldown_active = false

func _apply_world_plants(main: Node, arr: Array):
	if typeof(arr) != TYPE_ARRAY:
		return
	var scene = load("res://scenes/plants/world_plant.tscn")
	if not scene:
		return
	for item in arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var pd = item.get("plant_data", {})
		if typeof(pd) != TYPE_DICTIONARY:
			continue
		var wp = scene.instantiate()
		main.add_child(wp)
		wp.global_position = Vector2(float(item.get("x", 0)), float(item.get("y", 0)))
		if wp.has_method("setup_from_data"):
			wp.setup_from_data(pd)

func _apply_rare_collection(main: Node, rc: Dictionary):
	var rpd = main.get_node_or_null("RarePlantDisplay")
	if not rpd:
		return
	if rpd.has_method("_init_slots"):
		rpd._init_slots()
	var collected = rc.get("collected_species", {})
	if typeof(collected) != TYPE_DICTIONARY:
		collected = {}
	for i in range(rpd.slots.size()):
		var slot = rpd.slots[i]
		var pid = str(slot.get("plant_id", ""))
		if collected.has(pid):
			var pd = collected[pid]
			if typeof(pd) != TYPE_DICTIONARY:
				pd = {"plant_id": pid, "plant_category": 1, "growth_stage": 3, "type_rolled": true}
			slot["occupied"] = true
			slot["plant_data"] = pd.duplicate(true)
			rpd.collected_species[pid] = true
	if rpd.has_method("_update_counter"):
		# recompute count
		var count = 0
		for s in rpd.slots:
			if bool(s.get("occupied", false)):
				count += 1
		rpd.collection_count = count
		# update visuals
		for i in range(rpd.slots.size()):
			if rpd.has_method("_update_slot_visual"):
				rpd._update_slot_visual(i)
		rpd._update_counter()

func _reset_delivery(dm):
	if dm.timer and is_instance_valid(dm.timer):
		dm.timer.stop()
	dm.state = dm.DeliveryState.IDLE
	dm.delivery_type = dm.DeliveryType.NONE
	dm.pending_seed_amount = 0
	dm.pending_outgoing_plants.clear()
	dm.outgoing_reward_gold = 0
	dm.emit_signal("state_changed", dm.state)

func _apply_delivery(main: Node, dd: Dictionary):
	var dm = main.get_node_or_null("DeliveryManager")
	if not dm:
		return
	# Reset delivery runtime
	if dm.timer and is_instance_valid(dm.timer):
		dm.timer.stop()
	dm.pending_seed_amount = 0
	dm.pending_outgoing_plants.clear()
	dm.outgoing_reward_gold = 0
	dm.state = dm.DeliveryState.IDLE
	dm.delivery_type = dm.DeliveryType.NONE

	if typeof(dd) != TYPE_DICTIONARY or dd.is_empty():
		dm.emit_signal("state_changed", dm.state)
		return

	var state = int(dd.get("state", int(dm.DeliveryState.IDLE)))
	var dtype = int(dd.get("delivery_type", int(dm.DeliveryType.NONE)))
	var time_left = float(dd.get("time_left", 0.0))

	# Restore by case
	if state == int(dm.DeliveryState.DELIVERING) and time_left > 0.0:
		dm.state = dm.DeliveryState.DELIVERING
		dm.delivery_type = dtype
		dm.pending_seed_amount = int(dd.get("pending_seed_amount", 0))
		var pop = dd.get("pending_outgoing_plants", [])
		dm.pending_outgoing_plants = pop.duplicate(true) if typeof(pop) == TYPE_ARRAY else []
		dm.outgoing_reward_gold = int(dd.get("outgoing_reward_gold", 0))
		dm.timer.wait_time = time_left
		dm.timer.start()
		dm.emit_signal("state_changed", dm.state)
		dm.emit_signal("delivery_progress", 0.0)
	elif state == int(dm.DeliveryState.ARRIVED) and dtype == int(dm.DeliveryType.INCOMING_SEEDS):
		dm.state = dm.DeliveryState.ARRIVED
		dm.delivery_type = dm.DeliveryType.INCOMING_SEEDS
		dm.pending_seed_amount = int(dd.get("pending_seed_amount", 0))
		dm.pending_outgoing_plants.clear()
		dm.outgoing_reward_gold = 0
		dm.emit_signal("state_changed", dm.state)
		# Ensure physical package exists
		_ensure_seed_package(main)
	else:
		dm.state = dm.DeliveryState.IDLE
		dm.delivery_type = dm.DeliveryType.NONE
		dm.emit_signal("state_changed", dm.state)

func _ensure_seed_package(main: Node):
	# If package already exists, keep it
	for pkg in main.get_tree().get_nodes_in_group("delivery_package"):
		if is_instance_valid(pkg):
			return
	var spawner = main.get_node_or_null("DeliverySpawner")
	if spawner and spawner.has_method("_on_package_arrived"):
		# Spawn directly using spawner logic
		spawner._on_package_arrived()
		return
	# Fallback direct spawn
	var scene = load("res://scenes/greenhouse/delivery_package.tscn")
	if not scene:
		return
	var pkg = scene.instantiate()
	pkg.global_position = Vector2(580, 560)
	main.add_child(pkg)

func _get_main() -> Node:
	var cs = get_tree().current_scene
	if cs and (cs.name == "Main" or cs.scene_file_path == GAMEPLAY_SCENE):
		return cs
	return get_tree().root.get_node_or_null("Main")
