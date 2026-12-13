extends Control

var buttons: Array[BaseButton] = []
var focus_index: int = 0

@onready var play_btn: BaseButton = %PlayButton
@onready var restart_btn: BaseButton = %RestartButton
@onready var quit_btn: BaseButton = %QuitButton

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	buttons = [play_btn, restart_btn, quit_btn]
	for b in buttons:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_index = 0
	_update_focus()
	# Ensure normal gameplay state
	get_tree().paused = false

func _play_ui_click():
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func _unhandled_input(event):
	if not is_inside_tree():
		return
	var vp = get_viewport()
	if event is InputEventKey and event.pressed and not event.echo:
		# DEMO SHORTCUT: open ending directly from main menu (no save/collection changes).
		if event.keycode == KEY_T:
			_play_ui_click()
			_demo_open_ending_scene()
			if vp:
				vp.set_input_as_handled()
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
			KEY_SPACE, KEY_ENTER:
				_play_ui_click()
				_activate()
				vp = get_viewport() if is_inside_tree() else null
				if vp:
					vp.set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if vp:
			vp.set_input_as_handled()

func _update_focus():
	for i in range(buttons.size()):
		var b = buttons[i]
		var focused = i == focus_index
		if b is Button:
			# Fallback for plain Button nodes
			var normal = StyleBoxFlat.new()
			normal.bg_color = Color(0.16, 0.2, 0.16, 0.95)
			normal.border_color = Color(0.45, 0.55, 0.45, 1.0)
			normal.set_border_width_all(2)
			normal.set_corner_radius_all(6)
			normal.set_content_margin_all(10)
			var foc = StyleBoxFlat.new()
			foc.bg_color = Color(0.24, 0.34, 0.22, 1.0)
			foc.border_color = Color(0.95, 0.9, 0.35, 1.0)
			foc.set_border_width_all(3)
			foc.set_corner_radius_all(6)
			foc.set_content_margin_all(10)
			var style = foc if focused else normal
			b.add_theme_stylebox_override("normal", style)
			b.add_theme_stylebox_override("hover", style)
			b.add_theme_stylebox_override("pressed", style)
			b.add_theme_stylebox_override("disabled", style)
			b.add_theme_stylebox_override("focus", style)
		else:
			# TextureButton / other BaseButton: use modulate + slight scale for focus
			b.modulate = Color(1, 1, 1, 1) if focused else Color(0.82, 0.82, 0.82, 0.95)
			b.scale = Vector2(1.03, 1.03) if focused else Vector2(1.0, 1.0)

func _activate():
	if focus_index < 0 or focus_index >= buttons.size():
		return
	var b = buttons[focus_index]
	if b == play_btn:
		SaveManager.start_play()
	elif b == restart_btn:
		SaveManager.restart_game()
	elif b == quit_btn:
		SaveManager.quit_game()

# TEMP DEMO SHORTCUT - remove after demonstration.
func _demo_open_ending_scene():
	print("[MainMenu][DEMO] Opening Ending Scene for demonstration (no save/collection/flag changes)")
	get_tree().paused = false
	var err = get_tree().change_scene_to_file("res://scenes/ui/ending_scene.tscn")
	print("[MainMenu][DEMO] change_scene_to_file err: %s" % err)
