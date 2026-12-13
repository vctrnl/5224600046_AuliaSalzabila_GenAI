extends Area2D
class_name DeliveryPackage

var player_in_range: bool = false

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("delivery_package")

func _on_body_entered(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = true

func _on_body_exited(body: Node2D):
	if body.is_in_group("player") or body.name == "Zane":
		player_in_range = false

func interact():
	if not player_in_range:
		return
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var dm = main.get_node_or_null("DeliveryManager")
	var inv = main.get_node_or_null("SeedInventory")
	if not dm or not inv:
		return
	# Only collect incoming seed packages that have arrived and are waiting pickup.
	var waiting = false
	if dm.has_method("is_seed_package_waiting"):
		waiting = dm.is_seed_package_waiting()
	else:
		waiting = dm.state == dm.DeliveryState.ARRIVED and dm.get_delivery_type() == dm.DeliveryType.INCOMING_SEEDS
	if waiting:
		var amount = dm.collect_package()
		if amount > 0:
			inv.add_seed(amount)
			var am = get_node_or_null("/root/AudioManager")
			if am and am.has_method("play_interface_click"):
				am.play_interface_click()
		# Remove package only after successful collection handling; prevents double-collect.
		queue_free()
