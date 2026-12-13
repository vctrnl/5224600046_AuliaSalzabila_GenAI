extends SceneTree
func _init():
	await process_frame
	await process_frame
	var err = change_scene_to_file("res://scenes/main.tscn")
	print("[T] err=", err)
	await create_timer(1.0).timeout
	var cs = current_scene
	var zane = cs.get_node_or_null("Zane")
	print("[T] main_y_sort=", cs.y_sort_enabled)
	print("[T] zane=", zane != null)
	if zane:
		print("[T] zane_origin=", zane.y_sort_origin)
		print("[T] zane_scale=", zane.global_scale)
	var plots = []
	for c in cs.get_children():
		if c.is_in_group("soil_plot"):
			plots.append(c)
	print("[T] plots=", plots.size())
	for p in plots:
		print("[T] p=", p.name, " origin=", p.y_sort_origin, " gy=", p.global_position.y)
	quit()
