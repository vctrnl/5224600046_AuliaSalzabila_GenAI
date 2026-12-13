extends SceneTree
func _init():
	await process_frame
	await process_frame
	var err = change_scene_to_file("res://scenes/main.tscn")
	print("[T] err=", err)
	await create_timer(1.0).timeout
	var cs = current_scene
	print("[T] main_y_sort=", cs.y_sort_enabled)
	var zane = cs.get_node_or_null("Zane")
	print("[T] zane_ysort_origin=", zane.y_sort_origin if zane else null)
	print("[T] zane_y_sort_enabled=", zane.y_sort_enabled if zane else null)
	var plots = []
	for c in cs.get_children():
		if c.is_in_group("soil_plot"):
			plots.append(c)
	print("[T] soil_count=", plots.size())
	for p in plots:
		print("[T] plot=", p.name, " ysort_origin=", p.y_sort_origin, " parent_is_main=", p.get_parent()==cs)
	# compute effective sort y
	var zane_sort_y = zane.global_position.y + zane.y_sort_origin * zane.global_scale.y
	print("[T] zane_sort_y=", zane_sort_y, " zane_gpos_y=", zane.global_position.y, " zane_scale_y=", zane.global_scale.y)
	for p in plots:
		var py = p.global_position.y + p.y_sort_origin * p.global_scale.y
		print("[T] ", p.name, " sort_y=", py, " gpos_y=", p.global_position.y)
	# simulate cases by moving zane
	var p0 = plots[0]
	var p0_sort = p0.global_position.y + p0.y_sort_origin * p0.global_scale.y
	# case 1: Zane above plot -> zane sort y smaller? above on screen means smaller Y
	zane.global_position.y = p0.global_position.y - 50
	var z1 = zane.global_position.y + zane.y_sort_origin * zane.global_scale.y
	print("[T] case1 zane_above sort_y=", z1, " plot_sort_y=", p0_sort, " zane_behind=", z1 < p0_sort)
	# case 2: Zane below plot
	zane.global_position.y = p0.global_position.y + 50
	var z2 = zane.global_position.y + zane.y_sort_origin * zane.global_scale.y
	print("[T] case2 zane_below sort_y=", z2, " plot_sort_y=", p0_sort, " zane_front=", z2 > p0_sort)
	# case 3: pass through - just show crossing
	zane.global_position.y = p0.global_position.y - 5
	var z3a = zane.global_position.y + zane.y_sort_origin * zane.global_scale.y
	zane.global_position.y = p0.global_position.y + 5
	var z3b = zane.global_position.y + zane.y_sort_origin * zane.global_scale.y
	print("[T] case3 above_near=", z3a < p0_sort, " below_near=", z3b > p0_sort)
	quit()
