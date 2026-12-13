extends Control

@onready var home_btn: BaseButton = %HomeButton
@onready var music_btn: BaseButton = %MusicButton
@onready var music_volume_label: Label = %MusicVolumeLabel
@onready var continue_btn: BaseButton = %ContinueButton

var buttons: Array[BaseButton] = []
var focus_index: int = 0
var is_paused: bool = false
var _home_in_progress: bool = false
const MUSIC_VOLUME_LEVELS: Array[float] = [0.0, 0.25, 0.5, 0.7, 1.0]

var _style_normal: StyleBoxFlat
var _style_focus: StyleBoxFlat
var _feedback_label: Label = null

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	is_paused = false
	_home_in_progress = false
	_setup_styles()
	buttons = [continue_btn, music_btn, home_btn]
	for b in buttons:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.pressed.connect(_on_button_pressed.bind(b))
	_ensure_feedback_label()
	_refresh_music_volume_label()
	_update_focus()

func _setup_styles():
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

func _ensure_feedback_label():
	if _feedback_label and is_instance_valid(_feedback_label):
		return
	var vbox = get_node_or_null("CenterContainer/VBox")
	if not vbox:
		return
	_feedback_label = Label.new()
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.visible = false
	_feedback_label.text = ""
	vbox.add_child(_feedback_label)

func _show_feedback(msg: String, is_error: bool = true):
	if not _feedback_label:
		_ensure_feedback_label()
	if _feedback_label:
		_feedback_label.text = msg
		_feedback_label.modulate = Color(1.0, 0.45, 0.45, 1.0) if is_error else Color(0.8, 1.0, 0.8, 1.0)
		_feedback_label.visible = msg != ""

func _clear_feedback():
	if _feedback_label:
		_feedback_label.text = ""
		_feedback_label.visible = false

func _play_ui_click():
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func _on_button_pressed(b: BaseButton) -> void:
	if not is_paused:
		return
	var idx := buttons.find(b)
	if idx == -1:
		return
	focus_index = idx
	_update_focus()
	_play_ui_click()
	_activate()

func _get_music_volume() -> float:
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("get_music_volume_linear"):
		return clampf(float(am.get_music_volume_linear()), 0.0, 1.0)
	return 0.65

func _refresh_music_volume_label() -> void:
	if not music_volume_label:
		return
	var percent := int(round(_get_music_volume() * 100.0))
	music_volume_label.text = "%d%%" % percent

func _set_music_volume_level(index: int) -> void:
	var i := clampi(index, 0, MUSIC_VOLUME_LEVELS.size() - 1)
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("set_music_volume_linear"):
		am.set_music_volume_linear(MUSIC_VOLUME_LEVELS[i])
	_refresh_music_volume_label()

func _step_music_volume(delta: int) -> void:
	var vol := _get_music_volume()
	var last := MUSIC_VOLUME_LEVELS.size() - 1
	if delta > 0:
		for i in range(MUSIC_VOLUME_LEVELS.size()):
			if MUSIC_VOLUME_LEVELS[i] > vol + 0.001:
				_set_music_volume_level(i)
				return
		_set_music_volume_level(last)
	else:
		for i in range(last, -1, -1):
			if MUSIC_VOLUME_LEVELS[i] < vol - 0.001:
				_set_music_volume_level(i)
				return
		_set_music_volume_level(0)

func _cycle_music_volume_down() -> void:
	var vol := _get_music_volume()
	var last := MUSIC_VOLUME_LEVELS.size() - 1
	for i in range(last, -1, -1):
		if MUSIC_VOLUME_LEVELS[i] < vol - 0.001:
			_set_music_volume_level(i)
			return
	_set_music_volume_level(last) # wrap 0% -> 100%

func _unhandled_input(event):
	if not is_inside_tree():
		return
	var vp = get_viewport()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if not is_paused:
				if _can_open_pause():
					_play_ui_click()
					open_pause()
					vp = get_viewport() if is_inside_tree() else null
					if vp:
						vp.set_input_as_handled()
				return
			else:
				# ESC again should not accidentally resume (requirement). Consume only.
				if vp:
					vp.set_input_as_handled()
				return

		if not is_paused:
			return

		match event.keycode:
			KEY_W, KEY_UP:
				focus_index = (focus_index - 1 + buttons.size()) % buttons.size()
				_update_focus()
				_play_ui_click()
				if vp:
					vp.set_input_as_handled()
			KEY_S, KEY_DOWN:
				focus_index = (focus_index + 1) % buttons.size()
				_update_focus()
				_play_ui_click()
				if vp:
					vp.set_input_as_handled()
			KEY_A, KEY_LEFT:
				if buttons.size() > 0 and buttons[focus_index] == music_btn:
					_step_music_volume(-1)
					_play_ui_click()
				else:
					focus_index = (focus_index - 1 + buttons.size()) % buttons.size()
					_update_focus()
					_play_ui_click()
				if vp:
					vp.set_input_as_handled()
			KEY_D, KEY_RIGHT:
				if buttons.size() > 0 and buttons[focus_index] == music_btn:
					_step_music_volume(1)
					_play_ui_click()
				else:
					focus_index = (focus_index + 1) % buttons.size()
					_update_focus()
					_play_ui_click()
				if vp:
					vp.set_input_as_handled()
			KEY_SPACE, KEY_ENTER:
				_play_ui_click()
				_activate()
				vp = get_viewport() if is_inside_tree() else null
				if vp:
					vp.set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and is_paused:
		if vp:
			vp.set_input_as_handled()

func _can_open_pause() -> bool:
	var main = get_tree().current_scene
	if not main:
		return false
	var shop = main.get_node_or_null("CanvasLayer/TelephoneShopUI")
	if shop and shop.visible and shop.get("is_open") == true:
		return false
	return true

func open_pause():
	is_paused = true
	visible = true
	get_tree().paused = true
	focus_index = 0 # Continue at top is default
	_home_in_progress = false
	_clear_feedback()
	_refresh_music_volume_label()
	_update_focus()

func close_pause():
	is_paused = false
	visible = false
	get_tree().paused = false

func _update_focus():
	for i in range(buttons.size()):
		var b = buttons[i]
		var focused = i == focus_index
		if b is Button:
			var style = _style_focus if focused else _style_normal
			b.add_theme_stylebox_override("normal", style)
			b.add_theme_stylebox_override("hover", style)
			b.add_theme_stylebox_override("pressed", style)
			b.add_theme_stylebox_override("disabled", style)
			b.add_theme_stylebox_override("focus", style)
		else:
			# Same visual behavior as main menu TextureButtons.
			b.modulate = Color(1, 1, 1, 1) if focused else Color(0.82, 0.82, 0.82, 0.95)
			b.scale = Vector2(1.03, 1.03) if focused else Vector2(1.0, 1.0)

func _activate():
	var b = buttons[focus_index]
	if b == home_btn:
		_on_home()
	elif b == continue_btn:
		close_pause()
	elif b == music_btn:
		# Activating the button itself cycles down through the volume levels.
		# Left/Right still steps down/up sequentially while Music is focused.
		_cycle_music_volume_down()

func _on_home():
	if _home_in_progress:
		print("[PauseMenu] HOME ignored: transition already in progress")
		return
	_home_in_progress = true
	_clear_feedback()
	print("[PauseMenu] HOME activated")
	var ok = SaveManager.go_home_from_pause()
	if ok:
		print("[PauseMenu] HOME success: unpausing and leaving to main menu")
		if is_inside_tree():
			get_tree().paused = false
		is_paused = false
		visible = false
	else:
		_home_in_progress = false
		is_paused = true
		visible = true
		get_tree().paused = true
		_show_feedback("Save or scene transition failed. Please try again.", true)
		print("[PauseMenu] HOME failed: staying in pause menu")
