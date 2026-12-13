extends Node
class_name DeliveryManager

signal state_changed(new_state: int)
signal delivery_progress(progress: float)
signal package_arrived
signal outgoing_delivery_completed(reward_gold: int)

enum DeliveryState { IDLE, DELIVERING, ARRIVED }
enum DeliveryType { NONE, INCOMING_SEEDS, OUTGOING_PLANTS }

@export var delivery_duration: float = 25.0

var state: DeliveryState = DeliveryState.IDLE
var delivery_type: DeliveryType = DeliveryType.NONE

# Incoming seed order payload (delivering) / waiting pickup payload (arrived)
var pending_seed_amount: int = 0
# Outgoing plant shipment payload while delivering
var pending_outgoing_plants: Array = []
var outgoing_reward_gold: int = 0

var timer: Timer = null

func _ready():
	timer = Timer.new()
	timer.one_shot = true
	timer.timeout.connect(_on_delivery_timer_timeout)
	add_child(timer)

func _process(_delta: float):
	if state == DeliveryState.DELIVERING and timer and not timer.is_stopped():
		var elapsed = delivery_duration - timer.time_left
		var progress = clamp(elapsed / delivery_duration, 0.0, 1.0)
		emit_signal("delivery_progress", progress)

func can_place_order() -> bool:
	# Backward-compatible: true only when no delivery is active and no package waiting
	return can_start_delivery()

func can_start_delivery() -> bool:
	# New delivery can start only when idle and there is no waiting seed package.
	return state == DeliveryState.IDLE and delivery_type == DeliveryType.NONE

func is_delivery_active() -> bool:
	return state == DeliveryState.DELIVERING

func is_seed_package_waiting() -> bool:
	return state == DeliveryState.ARRIVED and delivery_type == DeliveryType.INCOMING_SEEDS

func is_busy() -> bool:
	# Busy means either a delivery is in transit, or a seed package is waiting pickup.
	return is_delivery_active() or is_seed_package_waiting() or delivery_type != DeliveryType.NONE

func get_delivery_type() -> int:
	return delivery_type

func start_delivery(seed_amount: int) -> bool:
	# Backward-compatible seed delivery start
	return start_seed_delivery(seed_amount)

func start_seed_delivery(seed_amount: int) -> bool:
	if not can_start_delivery():
		return false
	if seed_amount <= 0:
		return false
	delivery_type = DeliveryType.INCOMING_SEEDS
	pending_seed_amount = seed_amount
	pending_outgoing_plants.clear()
	state = DeliveryState.DELIVERING
	timer.wait_time = delivery_duration
	timer.start()
	emit_signal("state_changed", state)
	emit_signal("delivery_progress", 0.0)
	return true

func calculate_outgoing_reward(plants_data: Array) -> int:
	var total = 0
	for p in plants_data:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		var cat = int(p.get("plant_category", -1))
		if cat == 0:
			total += 65
		elif cat == 1:
			total += 130
	return total

func start_outgoing_delivery(plants_data: Array) -> bool:
	if not can_start_delivery():
		return false
	# Extra guard: never start outgoing shipment while a seed package is waiting pickup.
	if is_seed_package_waiting():
		return false
	if plants_data == null or plants_data.size() != 3:
		return false
	# Validate payload: only Ordinary(0) or Rare/Mutated(1), data must be dict
	for p in plants_data:
		if typeof(p) != TYPE_DICTIONARY:
			return false
		var cat = int(p.get("plant_category", -1))
		if cat != 0 and cat != 1:
			return false
		# plant_id must exist
		if not p.has("plant_id"):
			return false
	delivery_type = DeliveryType.OUTGOING_PLANTS
	pending_outgoing_plants = plants_data.duplicate(true)
	# Calculate reward from actual payload
	outgoing_reward_gold = calculate_outgoing_reward(pending_outgoing_plants)
	state = DeliveryState.DELIVERING
	timer.wait_time = delivery_duration
	timer.start()
	emit_signal("state_changed", state)
	emit_signal("delivery_progress", 0.0)
	return true

func _on_delivery_timer_timeout():
	if state != DeliveryState.DELIVERING:
		return
	emit_signal("delivery_progress", 1.0)
	if delivery_type == DeliveryType.INCOMING_SEEDS:
		state = DeliveryState.ARRIVED
		emit_signal("state_changed", state)
		emit_signal("package_arrived")
		var am = get_node_or_null("/root/AudioManager")
		if am and am.has_method("play_bell_notification"):
			am.play_bell_notification()
	elif delivery_type == DeliveryType.OUTGOING_PLANTS:
		var reward = outgoing_reward_gold
		# Grant gold only on outgoing delivery completion
		var gold_awarded := false
		if reward > 0:
			var main = get_tree().root.get_node_or_null("Main")
			if main:
				var gm = main.get_node_or_null("GoldManager")
				if gm and gm.has_method("add_gold"):
					gm.add_gold(reward)
					gold_awarded = true
		if gold_awarded:
			var am = get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_gold_awarded"):
				am.play_gold_awarded()
		pending_outgoing_plants.clear()
		outgoing_reward_gold = 0
		# Outgoing completion must not spawn/affect seed packages
		state = DeliveryState.IDLE
		delivery_type = DeliveryType.NONE
		emit_signal("outgoing_delivery_completed", reward)
		emit_signal("state_changed", state)
	else:
		# Fallback safety
		state = DeliveryState.IDLE
		delivery_type = DeliveryType.NONE
		emit_signal("state_changed", state)

func collect_package() -> int:
	# Only for incoming seed packages
	if state != DeliveryState.ARRIVED:
		return 0
	if delivery_type != DeliveryType.INCOMING_SEEDS:
		return 0
	var amount = pending_seed_amount
	pending_seed_amount = 0
	state = DeliveryState.IDLE
	delivery_type = DeliveryType.NONE
	emit_signal("state_changed", state)
	return amount

func get_pending_amount() -> int:
	return pending_seed_amount

func get_outgoing_count() -> int:
	return pending_outgoing_plants.size()
