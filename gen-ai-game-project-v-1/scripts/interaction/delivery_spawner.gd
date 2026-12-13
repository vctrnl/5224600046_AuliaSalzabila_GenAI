extends Node

@export var package_scene: PackedScene = preload("res://scenes/greenhouse/delivery_package.tscn")
@export var spawn_position: Vector2 = Vector2(580, 560)

var current_package: Node2D = null

func _ready():
	var dm = _get_delivery_manager()
	if dm and not dm.package_arrived.is_connected(_on_package_arrived):
		dm.package_arrived.connect(_on_package_arrived)

func _on_package_arrived():
	if current_package and is_instance_valid(current_package):
		return
	if not package_scene:
		return
	var pkg = package_scene.instantiate()
	pkg.global_position = spawn_position
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		main.add_child(pkg)
	else:
		get_tree().current_scene.add_child(pkg)
	current_package = pkg
	if not pkg.tree_exited.is_connected(_on_package_removed):
		pkg.tree_exited.connect(_on_package_removed)

func _on_package_removed():
	current_package = null

func _get_delivery_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("DeliveryManager")
	return null
