extends SceneTree
func _init():
	await process_frame
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(1.0).timeout
	var cs = current_scene
	var zane = cs.get_node_or_null("Zane")
	print("[T] zane_origin=", zane.y_sort_origin)
	for c in cs.get_children():
		if c.is_in_group("soil_plot"):
			print("[T] ", c.name, " origin=", c.y_sort_origin, " gy=", c.global_position.y, " gsy=", c.global_scale.y)
	quit()
