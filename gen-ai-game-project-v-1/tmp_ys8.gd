extends SceneTree
func _init():
	print("[T] before_load")
	await process_frame
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(1.0).timeout
	var cs = current_scene
	var zane = cs.get_node_or_null("Zane")
	print("[T] before_access")
	var o = zane.y_sort_origin
	print("[T] origin=", o)
	quit()
