extends Control

const FADE_TIME := 0.35
const MESSAGE_DELAY := 1.2
const PLANTS_PER_PAGE := 5
const TOTAL_PAGES := 3

@onready var book_panel: Control = %BookPanel
@onready var page_label: Label = %PageLabel
@onready var left_hint: Label = %LeftHint
@onready var right_hint: Label = %RightHint
@onready var final_message: Label = %FinalMessage
@onready var home_button: Button = %HomeButton
@onready var home_container: Control = %HomeContainer
@onready var page1: Control = %Page1
@onready var page2: Control = %Page2
@onready var page3: Control = %Page3

var species: Array = []
var page_index: int = 0
var state: String = "book" # book, revealing, message, home
var _busy: bool = false
var _pages: Array[Control] = []

var _style_focus: StyleBoxFlat
var _style_normal: StyleBoxFlat

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	species = Plant.RARE_SPECIES.duplicate(true)
	page_index = 0
	state = "book"
	_busy = false
	_pages = [page1, page2, page3]
	_setup_home_style()
	_setup_plant_slots()
	final_message.visible = false
	final_message.modulate.a = 0.0
	home_container.visible = false
	home_container.modulate.a = 0.0
	book_panel.visible = true
	book_panel.modulate.a = 1.0
	_update_page()
	_update_home_focus()

func _setup_home_style():
	_style_normal = StyleBoxFlat.new()
	_style_normal.bg_color = Color(0.16, 0.2, 0.16, 0.95)
	_style_normal.border_color = Color(0.45, 0.55, 0.45, 1.0)
	_style_normal.set_border_width_all(2)
	_style_normal.set_corner_radius_all(6)
	_style_normal.set_content_margin_all(10)

	_style_focus = StyleBoxFlat.new()
	_style_focus.bg_color = Color(0.24, 0.34, 0.22, 1.0)
	_style_focus.border_color = Color(0.95, 0.9, 0.35, 1.0)
	_style_focus.set_border_width_all(3)
	_style_focus.set_corner_radius_all(6)
	_style_focus.set_content_margin_all(10)

func _setup_plant_slots():
	# Bind to manually placed slots in scene (Inspector-editable positions).
	for page_i in range(_pages.size()):
		var page_node = _pages[page_i]
		if not page_node:
			continue
		for slot_i in range(PLANTS_PER_PAGE):
			var global_i = page_i * PLANTS_PER_PAGE + slot_i
			var slot = page_node.get_node_or_null("PlantSlot%d" % (slot_i + 1))
			if not slot:
				push_warning("[EndingScene] Missing PlantSlot%d in %s" % [slot_i + 1, page_node.name])
				continue
			var tex_rect: TextureRect = slot.get_node_or_null("PlantTexture")
			var name_label: Label = slot.get_node_or_null("PlantName")
			if global_i < species.size():
				var spec = species[global_i]
				var plant_id = str(spec.get("id", ""))
				var sname = str(spec.get("name", "Unknown"))
				var tex = _load_mature_texture(plant_id)
				if tex_rect:
					tex_rect.texture = tex
					tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					tex_rect.visible = tex != null
				if name_label:
					name_label.text = sname
					name_label.visible = true
			else:
				if tex_rect:
					tex_rect.texture = null
					tex_rect.visible = false
				if name_label:
					name_label.text = ""
					name_label.visible = false

func _load_mature_texture(plant_id: String) -> Texture2D:
	# Use existing mature resolver/mapping (includes watcher_bloom alias).
	var path = Plant.get_mature_texture_path(plant_id, Plant.PlantCategory.MUTATED)
	var tex = Plant.get_cached_texture(path)
	if tex == null and path != "" and ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is Texture2D:
			tex = loaded
	if tex == null:
		push_warning("[EndingScene] Missing mature texture for %s: %s" % [plant_id, path])
	return tex

func _play_ui_click():
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func _unhandled_input(event):
	if not is_inside_tree():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		if event is InputEventMouseButton and event.pressed:
			var vp = get_viewport()
			if vp:
				vp.set_input_as_handled()
		return

	var vp = get_viewport()
	var handled := true
	match event.keycode:
		KEY_A, KEY_LEFT:
			if state == "book" and not _busy:
				_play_ui_click()
				_prev_page()
			else:
				handled = false
		KEY_D, KEY_RIGHT:
			if state == "book" and not _busy:
				_play_ui_click()
				_next_page_or_finish()
			else:
				handled = false
		KEY_SPACE, KEY_ENTER:
			if state == "book" and not _busy:
				_play_ui_click()
				_next_page_or_finish()
			elif state == "home" and not _busy:
				_play_ui_click()
				_go_home()
			else:
				handled = false
		_:
			handled = false

	if handled and vp:
		vp.set_input_as_handled()

func _prev_page():
	if page_index <= 0:
		return
	page_index -= 1
	_update_page()

func _next_page_or_finish():
	if _busy:
		return
	if page_index < TOTAL_PAGES - 1:
		page_index += 1
		_update_page()
		return
	# Last page: begin ending reveal sequence
	_begin_final_sequence()

func _update_page():
	var total_pages = TOTAL_PAGES
	page_index = clamp(page_index, 0, total_pages - 1)
	for i in range(_pages.size()):
		var p = _pages[i]
		if p:
			p.visible = (i == page_index)

	page_label.text = "%02d / %02d" % [page_index + 1, total_pages]
	left_hint.modulate.a = 0.35 if page_index == 0 else 1.0
	right_hint.text = "D / → / Space : Next" if page_index < total_pages - 1 else "Space / Enter : Finish"

	# Simple page transition: quick fade
	_busy = true
	book_panel.modulate.a = 0.65
	var t = create_tween()
	t.tween_property(book_panel, "modulate:a", 1.0, 0.15)
	t.finished.connect(func(): _busy = false)

func _begin_final_sequence():
	if state != "book":
		return
	state = "revealing"
	_busy = true
	left_hint.visible = false
	right_hint.visible = false
	page_label.visible = false
	var t = create_tween()
	t.tween_property(book_panel, "modulate:a", 0.0, FADE_TIME)
	t.finished.connect(_on_book_faded)

func _on_book_faded():
	book_panel.visible = false
	final_message.visible = true
	final_message.modulate.a = 0.0
	state = "message"
	var t = create_tween()
	t.tween_property(final_message, "modulate:a", 1.0, FADE_TIME)
	t.tween_interval(MESSAGE_DELAY)
	t.finished.connect(_show_home)

func _show_home():
	state = "home"
	home_container.visible = true
	home_container.modulate.a = 0.0
	_update_home_focus()
	var t = create_tween()
	t.tween_property(home_container, "modulate:a", 1.0, 0.25)
	t.finished.connect(func(): _busy = false)

func _update_home_focus():
	if not home_button:
		return
	home_button.focus_mode = Control.FOCUS_NONE
	home_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_button.add_theme_stylebox_override("normal", _style_focus)
	home_button.add_theme_stylebox_override("hover", _style_focus)
	home_button.add_theme_stylebox_override("pressed", _style_focus)
	home_button.add_theme_stylebox_override("disabled", _style_focus)
	home_button.add_theme_stylebox_override("focus", _style_focus)

func _go_home():
	if _busy:
		return
	_busy = true
	print("[EndingScene] HOME selected")
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("change_scene_to_main_menu"):
		get_tree().paused = false
		var err = sm.change_scene_to_main_menu()
		print("[EndingScene] change_scene_to_main_menu err: %s" % err)
		if err != OK:
			_busy = false
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
		_busy = false
