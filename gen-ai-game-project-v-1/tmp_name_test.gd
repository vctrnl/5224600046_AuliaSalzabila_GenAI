extends SceneTree

func _init():
	await process_frame
	var root = Node2D.new()
	root.name = "Root"
	get_root().add_child(root)
	for i in range(3):
		var n = Node2D.new()
		n.name = "Slot_%d" % i
		root.add_child(n)
	print("before:", root.get_children().map(func(c): return String(c.name)))
	for c in root.get_children():
		c.queue_free()
	for i in range(3):
		var n = Node2D.new()
		n.name = "Slot_%d" % i
		root.add_child(n)
	print("after_add:", root.get_children().map(func(c): return String(c.name)))
	var f = root.get_node_or_null("Slot_0")
	print("find_0:", f.name if f else "null")
	await process_frame
	await process_frame
	print("after_frames:", root.get_children().map(func(c): return String(c.name)))
	f = root.get_node_or_null("Slot_0")
	print("find_0_after:", f.name if f else "null")
	quit()
