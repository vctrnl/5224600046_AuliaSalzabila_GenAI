extends SceneTree
func _init():
	await process_frame
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(1.0).timeout
	var cs = current_scene
	var zane = cs.get_node_or_null("Zane")
	print("[T] zane_origin=", zane.y_sort_origin)
	quit()
