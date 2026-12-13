extends CharacterBody2D

@export var move_speed: float = 200.0

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D

var _facing: String = "down" # down, up, side
var _last_move_x: float = 0.0

func _ready() -> void:
	_setup_animations()
	_play_idle()

func _physics_process(_delta: float) -> void:
	var input_vector := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	
	if input_vector != Vector2.ZERO:
		input_vector = input_vector.normalized()
	
	velocity = input_vector * move_speed
	move_and_slide()
	_update_animation(input_vector)

func _setup_animations() -> void:
	if not _anim:
		return
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	_add_sheet_animation(frames, "idle", "res://assets/sprites/character/idle_sheet.png", 8.0, true)
	_add_sheet_animation(frames, "walk_down", "res://assets/sprites/character/walk_front_sheet.png", 10.0, true)
	_add_sheet_animation(frames, "walk_up", "res://assets/sprites/character/walk_back_sheet.png", 10.0, true)
	_add_sheet_animation(frames, "walk_side", "res://assets/sprites/character/walk_side_sheet.png", 10.0, true)

	_anim.sprite_frames = frames
	_anim.play("idle")

func _add_sheet_animation(frames: SpriteFrames, anim_name: String, path: String, fps: float, loop: bool) -> void:
	var tex = load(path)
	if not tex or not (tex is Texture2D):
		return
	if not frames.has_animation(anim_name):
		frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	while frames.get_frame_count(anim_name) > 0:
		frames.remove_frame(anim_name, 0)

	var img: Image = tex.get_image()
	if img == null:
		return
	var frame_rects := _detect_frame_rects(img)
	if frame_rects.is_empty():
		return

	# Build consistent-size frames (bottom-aligned) to avoid animation jitter/cropping
	var max_w := 0
	var max_h := 0
	var tight_rects: Array[Rect2i] = []
	for r in frame_rects:
		var t := _tight_bounds(img, r)
		if t.size.x <= 0 or t.size.y <= 0:
			continue
		tight_rects.append(t)
		max_w = maxi(max_w, t.size.x)
		max_h = maxi(max_h, t.size.y)
	if tight_rects.is_empty():
		return

	for t in tight_rects:
		var frame_img := Image.create(max_w, max_h, false, Image.FORMAT_RGBA8)
		frame_img.fill(Color(0, 0, 0, 0))
		var src := img.get_region(t)
		# Bottom-center align to keep feet grounded across frames
		var dst_x := int((max_w - t.size.x) / 2)
		var dst_y := max_h - t.size.y
		frame_img.blit_rect(src, Rect2i(Vector2i.ZERO, t.size), Vector2i(dst_x, dst_y))
		var frame_tex := ImageTexture.create_from_image(frame_img)
		frames.add_frame(anim_name, frame_tex)

func _detect_frame_rects(img: Image) -> Array[Rect2i]:
	var w := img.get_width()
	var h := img.get_height()
	var row_empty: Array[bool] = []
	row_empty.resize(h)
	for y in range(h):
		var empty := true
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.01:
				empty = false
				break
		row_empty[y] = empty
	var col_empty: Array[bool] = []
	col_empty.resize(w)
	for x in range(w):
		var empty := true
		for y in range(0, h, 2):
			if img.get_pixel(x, y).a > 0.01:
				empty = false
				break
		col_empty[x] = empty

	var row_bands := _content_bands(row_empty)
	var col_bands := _content_bands(col_empty)
	var rects: Array[Rect2i] = []
	for rb in row_bands:
		for cb in col_bands:
			var r := Rect2i(cb[0], rb[0], cb[1] - cb[0] + 1, rb[1] - rb[0] + 1)
			var t := _tight_bounds(img, r)
			if t.size.x > 0 and t.size.y > 0:
				rects.append(r)
	return rects

func _content_bands(empty_arr: Array[bool]) -> Array:
	var bands: Array = []
	var in_band := false
	var start := 0
	for i in range(empty_arr.size()):
		var e: bool = empty_arr[i]
		if not e and not in_band:
			in_band = true
			start = i
		elif e and in_band:
			in_band = false
			bands.append([start, i - 1])
	if in_band:
		bands.append([start, empty_arr.size() - 1])
	return bands

func _tight_bounds(img: Image, r: Rect2i) -> Rect2i:
	var minx := r.position.x + r.size.x
	var miny := r.position.y + r.size.y
	var maxx := r.position.x - 1
	var maxy := r.position.y - 1
	var y := r.position.y
	while y < r.position.y + r.size.y:
		var x := r.position.x
		while x < r.position.x + r.size.x:
			if img.get_pixel(x, y).a > 0.01:
				if x < minx: minx = x
				if x > maxx: maxx = x
				if y < miny: miny = y
				if y > maxy: maxy = y
			x += 1
		y += 1
	if maxx < minx or maxy < miny:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)

func _update_animation(input_vector: Vector2) -> void:
	if not _anim or not _anim.sprite_frames:
		return
	if input_vector == Vector2.ZERO:
		_play_idle()
		return

	# Determine facing (no diagonal animations)
	if abs(input_vector.x) > abs(input_vector.y):
		_facing = "side"
		_last_move_x = input_vector.x
	elif abs(input_vector.y) > 0.0:
		_facing = "up" if input_vector.y < 0.0 else "down"
		if input_vector.x != 0.0:
			_last_move_x = input_vector.x
	else:
		_facing = "side"
		_last_move_x = input_vector.x

	match _facing:
		"up":
			_anim.flip_h = false
			if _anim.animation != "walk_up":
				_anim.play("walk_up")
		"down":
			_anim.flip_h = false
			if _anim.animation != "walk_down":
				_anim.play("walk_down")
		"side":
			_anim.flip_h = _last_move_x < 0.0
			if _anim.animation != "walk_side":
				_anim.play("walk_side")
		_:
			_play_idle()

func _play_idle() -> void:
	if not _anim or not _anim.sprite_frames:
		return
	if _facing == "side":
		_anim.flip_h = _last_move_x < 0.0
	else:
		_anim.flip_h = false
	if _anim.animation != "idle":
		_anim.play("idle")
