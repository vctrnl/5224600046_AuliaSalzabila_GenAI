extends Control

@export var seed_price: int = 50

var is_open: bool = false
var current_tab: String = "BUY" # BUY / SELL

# BUY state
var quantity: int = 1

# Focus/navigation
var focus_index: int = 0
var focusables: Array = [] # Array of Dictionaries {id, node, type}

# UI refs (built dynamically)
var panel: Panel
var vbox: VBoxContainer
var title_label: Label
var tab_buy_btn: Button
var tab_sell_btn: Button
var content_holder: VBoxContainer
var message_label: Label
var gold_label: Label

# BUY nodes
var buy_seed_label: Label
var buy_price_label: Label
var buy_minus_btn: Button
var buy_qty_label: Label
var buy_plus_btn: Button
var buy_total_label: Label
var buy_action_btn: Button
var buy_close_btn: Button

# SELL nodes
var sell_ordinary_label: Label
var sell_ordinary_qty: Label
var sell_ordinary_price: Label
var sell_rare_label: Label
var sell_rare_qty: Label
var sell_rare_price: Label
var sell_reward_label: Label
var sell_action_btn: Button
var sell_close_btn: Button

var _style_normal: StyleBoxFlat
var _style_focus: StyleBoxFlat
var _style_tab_normal: StyleBoxFlat
var _style_tab_active: StyleBoxFlat
var _style_tab_focus: StyleBoxFlat

func _ready():
	visible = false
	set_process_unhandled_input(true)
	_setup_styles()
	_build_ui()
	_connect_external_signals()
	_refresh_all()

func _setup_styles():
	_style_normal = StyleBoxFlat.new()
	_style_normal.bg_color = Color(0.18, 0.18, 0.2, 1.0)
	_style_normal.border_color = Color(0.45, 0.45, 0.5, 1.0)
	_style_normal.set_border_width_all(2)
	_style_normal.set_corner_radius_all(4)
	_style_normal.set_content_margin_all(6)

	_style_focus = StyleBoxFlat.new()
	_style_focus.bg_color = Color(0.28, 0.32, 0.22, 1.0)
	_style_focus.border_color = Color(0.95, 0.9, 0.35, 1.0)
	_style_focus.set_border_width_all(3)
	_style_focus.set_corner_radius_all(4)
	_style_focus.set_content_margin_all(6)

	_style_tab_normal = StyleBoxFlat.new()
	_style_tab_normal.bg_color = Color(0.2, 0.2, 0.24, 1.0)
	_style_tab_normal.border_color = Color(0.4, 0.4, 0.45, 1.0)
	_style_tab_normal.set_border_width_all(2)
	_style_tab_normal.set_corner_radius_all(4)
	_style_tab_normal.set_content_margin_all(6)

	_style_tab_active = StyleBoxFlat.new()
	_style_tab_active.bg_color = Color(0.25, 0.35, 0.45, 1.0)
	_style_tab_active.border_color = Color(0.6, 0.8, 1.0, 1.0)
	_style_tab_active.set_border_width_all(2)
	_style_tab_active.set_corner_radius_all(4)
	_style_tab_active.set_content_margin_all(6)

	_style_tab_focus = StyleBoxFlat.new()
	_style_tab_focus.bg_color = Color(0.35, 0.45, 0.3, 1.0)
	_style_tab_focus.border_color = Color(0.95, 0.9, 0.35, 1.0)
	_style_tab_focus.set_border_width_all(3)
	_style_tab_focus.set_corner_radius_all(4)
	_style_tab_focus.set_content_margin_all(6)

func _build_ui():
	# Clear existing panel children to replace old design safely
	panel = get_node_or_null("Panel")
	if not panel:
		panel = Panel.new()
		panel.name = "Panel"
		add_child(panel)
	# Ensure panel layout
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -260
	panel.offset_top = -230
	panel.offset_right = 260
	panel.offset_bottom = 230
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH

	var existing_vbox = panel.get_node_or_null("VBoxContainer")
	if existing_vbox:
		existing_vbox.name = "OldVBoxContainer"
		existing_vbox.queue_free()

	vbox = VBoxContainer.new()
	vbox.name = "VBoxContainer"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 16
	vbox.offset_top = 16
	vbox.offset_right = -16
	vbox.offset_bottom = -16
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	title_label = Label.new()
	title_label.text = "Telephone"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title_label)

	# Tabs
	var tab_row = HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 12)
	vbox.add_child(tab_row)

	tab_buy_btn = _make_button("BUY", Vector2(140, 40))
	tab_sell_btn = _make_button("SELL", Vector2(140, 40))
	tab_row.add_child(tab_buy_btn)
	tab_row.add_child(tab_sell_btn)

	# Content holder
	content_holder = VBoxContainer.new()
	content_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_holder.add_theme_constant_override("separation", 8)
	vbox.add_child(content_holder)

	_build_buy_content()
	_build_sell_content()

	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.custom_minimum_size = Vector2(0, 24)
	vbox.add_child(message_label)

	gold_label = Label.new()
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(gold_label)

	_update_tab_visibility()
	_rebuild_focusables()

func _make_button(text: String, min_size: Vector2 = Vector2(120, 40)) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _make_label(text: String, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = align
	return l

func _build_buy_content():
	# Container node markers aren't necessary; just add to content_holder and toggle visibility
	buy_seed_label = _make_label("Seed", HORIZONTAL_ALIGNMENT_LEFT)
	buy_seed_label.name = "BuySeedLabel"
	content_holder.add_child(buy_seed_label)

	buy_price_label = _make_label("50 Gold", HORIZONTAL_ALIGNMENT_RIGHT)
	buy_price_label.name = "BuyPriceLabel"
	# put seed+price in one row
	var seed_row = HBoxContainer.new()
	seed_row.name = "BuySeedRow"
	seed_row.add_theme_constant_override("separation", 8)
	var seed_name = _make_label("Seed", HORIZONTAL_ALIGNMENT_LEFT)
	seed_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var seed_price_lbl = _make_label("50 Gold", HORIZONTAL_ALIGNMENT_RIGHT)
	seed_row.add_child(seed_name)
	seed_row.add_child(seed_price_lbl)
	content_holder.add_child(seed_row)
	# keep refs for compatibility
	buy_seed_label = seed_name
	buy_price_label = seed_price_lbl

	var qty_title = _make_label("Quantity", HORIZONTAL_ALIGNMENT_CENTER)
	qty_title.name = "BuyQtyTitle"
	content_holder.add_child(qty_title)

	var qty_row = HBoxContainer.new()
	qty_row.alignment = BoxContainer.ALIGNMENT_CENTER
	qty_row.add_theme_constant_override("separation", 12)
	content_holder.add_child(qty_row)

	buy_minus_btn = _make_button("-", Vector2(50, 44))
	buy_qty_label = _make_label("1", HORIZONTAL_ALIGNMENT_CENTER)
	buy_qty_label.custom_minimum_size = Vector2(90, 44)
	buy_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# quantity box look
	var qty_panel = PanelContainer.new()
	qty_panel.custom_minimum_size = Vector2(90, 44)
	var qty_style = StyleBoxFlat.new()
	qty_style.bg_color = Color(0.12, 0.12, 0.14, 1)
	qty_style.border_color = Color(0.6, 0.6, 0.65, 1)
	qty_style.set_border_width_all(2)
	qty_style.set_corner_radius_all(4)
	qty_panel.add_theme_stylebox_override("panel", qty_style)
	qty_panel.add_child(buy_qty_label)
	buy_plus_btn = _make_button("+", Vector2(50, 44))
	qty_row.add_child(buy_minus_btn)
	qty_row.add_child(qty_panel)
	qty_row.add_child(buy_plus_btn)

	buy_total_label = _make_label("Total: 50 Gold", HORIZONTAL_ALIGNMENT_CENTER)
	buy_total_label.name = "BuyTotalLabel"
	content_holder.add_child(buy_total_label)

	buy_action_btn = _make_button("BUY", Vector2(180, 44))
	var buy_action_row = HBoxContainer.new()
	buy_action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buy_action_row.add_child(buy_action_btn)
	content_holder.add_child(buy_action_row)

	buy_close_btn = _make_button("CLOSE", Vector2(180, 40))
	var buy_close_row = HBoxContainer.new()
	buy_close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buy_close_row.add_child(buy_close_btn)
	content_holder.add_child(buy_close_row)

func _build_sell_content():
	var ordinary_row = HBoxContainer.new()
	ordinary_row.name = "SellOrdinaryRow"
	ordinary_row.add_theme_constant_override("separation", 8)
	sell_ordinary_label = _make_label("Ordinary Plants", HORIZONTAL_ALIGNMENT_LEFT)
	sell_ordinary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_ordinary_qty = _make_qty_box("0")
	sell_ordinary_price = _make_label("65 Gold / Plant", HORIZONTAL_ALIGNMENT_RIGHT)
	sell_ordinary_price.custom_minimum_size = Vector2(140, 0)
	ordinary_row.add_child(sell_ordinary_label)
	ordinary_row.add_child(sell_ordinary_qty.get_parent())
	ordinary_row.add_child(sell_ordinary_price)
	content_holder.add_child(ordinary_row)

	var rare_row = HBoxContainer.new()
	rare_row.name = "SellRareRow"
	rare_row.add_theme_constant_override("separation", 8)
	sell_rare_label = _make_label("Rare Plants", HORIZONTAL_ALIGNMENT_LEFT)
	sell_rare_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_rare_qty = _make_qty_box("0")
	sell_rare_price = _make_label("130 Gold / Plant", HORIZONTAL_ALIGNMENT_RIGHT)
	sell_rare_price.custom_minimum_size = Vector2(140, 0)
	rare_row.add_child(sell_rare_label)
	rare_row.add_child(sell_rare_qty.get_parent())
	rare_row.add_child(sell_rare_price)
	content_holder.add_child(rare_row)

	sell_reward_label = _make_label("Estimated Reward: 0 Gold", HORIZONTAL_ALIGNMENT_CENTER)
	sell_reward_label.name = "SellRewardLabel"
	content_holder.add_child(sell_reward_label)

	sell_action_btn = _make_button("SELL", Vector2(180, 44))
	var sell_action_row = HBoxContainer.new()
	sell_action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sell_action_row.add_child(sell_action_btn)
	content_holder.add_child(sell_action_row)

	sell_close_btn = _make_button("CLOSE", Vector2(180, 40))
	var sell_close_row = HBoxContainer.new()
	sell_close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sell_close_row.add_child(sell_close_btn)
	content_holder.add_child(sell_close_row)

func _make_qty_box(text: String) -> Label:
	var panel_box = PanelContainer.new()
	panel_box.custom_minimum_size = Vector2(70, 36)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.14, 1)
	style.border_color = Color(0.6, 0.6, 0.65, 1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel_box.add_theme_stylebox_override("panel", style)
	var lbl = Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(70, 36)
	panel_box.add_child(lbl)
	return lbl

func _connect_external_signals():
	var gm = _get_gold_manager()
	if gm and gm.has_signal("gold_changed") and not gm.gold_changed.is_connected(_on_gold_changed):
		gm.gold_changed.connect(_on_gold_changed)
	var dm = _get_delivery_manager()
	if dm:
		if dm.has_signal("state_changed") and not dm.state_changed.is_connected(_on_delivery_state_changed):
			dm.state_changed.connect(_on_delivery_state_changed)
		if dm.has_signal("outgoing_delivery_completed") and not dm.outgoing_delivery_completed.is_connected(_on_outgoing_completed):
			dm.outgoing_delivery_completed.connect(_on_outgoing_completed)

func _on_gold_changed(_a):
	if is_open:
		_refresh_all()

func _on_delivery_state_changed(_s):
	if is_open:
		_refresh_all()

func _on_outgoing_completed(reward: int):
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		var ui = main.get_node_or_null("CanvasLayer/InteractionPromptUI")
		if ui and ui.has_method("show_temporary_prompt"):
			ui.show_temporary_prompt("Package delivered! +" + str(reward) + " G", 2.0)
	if is_open:
		_refresh_all()

func open_shop():
	is_open = true
	visible = true
	quantity = 1
	current_tab = "BUY"
	message_label.text = ""
	_set_player_movement(false)
	_update_tab_visibility()
	_rebuild_focusables()
	focus_index = _default_focus_index()
	_refresh_all()
	_update_focus_visuals()
	_play_ui_click()

func close_shop():
	if not is_open:
		return
	_play_ui_click()
	is_open = false
	visible = false
	_set_player_movement(true)

func _default_focus_index() -> int:
	# Prefer main action in current tab
	for i in range(focusables.size()):
		if focusables[i].id == "buy_action" and current_tab == "BUY":
			return i
	for i in range(focusables.size()):
		if focusables[i].id == "sell_action" and current_tab == "SELL":
			return i
	return 0

func _update_tab_visibility():
	var buy_nodes = [
		buy_seed_label.get_parent(), # seed row
		_get_node_by_name(content_holder, "BuyQtyTitle"),
		buy_minus_btn.get_parent(), # qty row
		buy_total_label,
		buy_action_btn.get_parent(),
		buy_close_btn.get_parent(),
	]
	var sell_nodes = [
		_get_node_by_name(content_holder, "SellOrdinaryRow"),
		_get_node_by_name(content_holder, "SellRareRow"),
		sell_reward_label,
		sell_action_btn.get_parent(),
		sell_close_btn.get_parent(),
	]
	for n in buy_nodes:
		if n and is_instance_valid(n):
			n.visible = (current_tab == "BUY")
	for n in sell_nodes:
		if n and is_instance_valid(n):
			n.visible = (current_tab == "SELL")

func _get_node_by_name(parent: Node, node_name: String) -> Node:
	if not parent:
		return null
	for c in parent.get_children():
		if c.name == node_name:
			return c
	return null

func _rebuild_focusables():
	focusables.clear()
	# Tabs always focusable
	focusables.append({"id": "tab_buy", "node": tab_buy_btn, "type": "tab"})
	focusables.append({"id": "tab_sell", "node": tab_sell_btn, "type": "tab"})
	if current_tab == "BUY":
		focusables.append({"id": "buy_minus", "node": buy_minus_btn, "type": "button"})
		focusables.append({"id": "buy_plus", "node": buy_plus_btn, "type": "button"})
		focusables.append({"id": "buy_action", "node": buy_action_btn, "type": "button"})
		focusables.append({"id": "buy_close", "node": buy_close_btn, "type": "button"})
	else:
		focusables.append({"id": "sell_action", "node": sell_action_btn, "type": "button"})
		focusables.append({"id": "sell_close", "node": sell_close_btn, "type": "button"})
	if focus_index >= focusables.size():
		focus_index = max(0, focusables.size() - 1)
	_update_focus_visuals()

func _refresh_all():
	_refresh_buy()
	_refresh_sell()
	_refresh_gold()
	_update_focus_visuals()

func _refresh_gold():
	var gm = _get_gold_manager()
	var gold = gm.get_gold() if gm else 0
	gold_label.text = "Your Gold: " + str(gold) + " G"

func _refresh_buy():
	var gm = _get_gold_manager()
	var dm = _get_delivery_manager()
	var gold = gm.get_gold() if gm else 0
	var max_qty = max(1, int(floor(gold / float(seed_price)))) if gold >= seed_price else 1
	if quantity < 1:
		quantity = 1
	if gold >= seed_price and quantity > max_qty:
		quantity = max_qty
	var total = quantity * seed_price
	buy_qty_label.text = str(quantity)
	buy_total_label.text = "Total: " + str(total) + " Gold"

	var delivery_busy = dm != null and (dm.is_busy() or not dm.can_start_delivery())
	var seed_waiting = dm != null and dm.has_method("is_seed_package_waiting") and dm.is_seed_package_waiting()
	var can_buy = dm != null and dm.can_start_delivery() and gold >= seed_price and gold >= total
	buy_action_btn.disabled = not can_buy

	if current_tab == "BUY":
		if gold < seed_price:
			_set_message("Not Enough Gold")
		elif seed_waiting:
			_set_message("Collect seed package first")
		elif delivery_busy:
			if dm.get_delivery_type() == dm.DeliveryType.OUTGOING_PLANTS:
				_set_message("Plant delivery in progress")
			else:
				_set_message("Seed delivery in progress")
		else:
			# clear only auto-status messages
			if message_label.text in ["Not Enough Gold", "Collect seed package first", "Plant delivery in progress", "Seed delivery in progress"]:
				_set_message("")

func _refresh_sell():
	var ps = _get_packing_station()
	var dm = _get_delivery_manager()
	var ordinary_count = 0
	var rare_count = 0
	var reward = 0
	if ps:
		var pdata = ps.get_package_data()
		for p in pdata:
			var cat = int(p.get("plant_category", -1))
			if cat == 0:
				ordinary_count += 1
				reward += 65
			elif cat == 1:
				rare_count += 1
				reward += 130
	sell_ordinary_qty.text = str(ordinary_count)
	sell_rare_qty.text = str(rare_count)
	sell_reward_label.text = "Estimated Reward: " + str(reward) + " Gold"

	var delivery_busy = dm != null and (dm.is_busy() or not dm.can_start_delivery())
	var seed_waiting = dm != null and dm.has_method("is_seed_package_waiting") and dm.is_seed_package_waiting()
	var package_full = ps != null and ps.is_full()
	var can_sell = (not delivery_busy) and package_full and dm != null and dm.can_start_delivery()
	sell_action_btn.disabled = not can_sell

	if current_tab == "SELL":
		if seed_waiting:
			_set_message("Collect seed package first")
		elif delivery_busy:
			if dm.get_delivery_type() == dm.DeliveryType.OUTGOING_PLANTS:
				_set_message("Plant delivery in progress")
			else:
				_set_message("Seed delivery in progress")
		elif ps and not package_full:
			# only show when not conflicting with other status; keep informative
			if message_label.text in ["", "Not Enough Gold", "Collect seed package first", "Plant delivery in progress", "Seed delivery in progress"]:
				_set_message("Package must contain exactly 3 plants")
		else:
			if message_label.text in ["Not Enough Gold", "Collect seed package first", "Plant delivery in progress", "Seed delivery in progress", "Package must contain exactly 3 plants"]:
				_set_message("")

func _set_message(t: String):
	if message_label:
		message_label.text = t

func _play_ui_click():
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_interface_click"):
		am.play_interface_click()

func _process(_delta):
	if not is_open:
		return
	# Keep sell/buy displays in sync with actual game state (PackingStation contents can change).
	_refresh_all()

func _unhandled_input(event):
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var handled = true
		match event.keycode:
			KEY_W:
				_move_focus(Vector2.UP)
			KEY_S:
				_move_focus(Vector2.DOWN)
			KEY_A:
				_move_focus(Vector2.LEFT)
			KEY_D:
				_move_focus(Vector2.RIGHT)
			KEY_SPACE:
				_activate_focused()
			KEY_ESCAPE:
				close_shop()
			_:
				handled = false
		if handled:
			var vp = get_viewport()
			if vp:
				vp.set_input_as_handled()
	# Also consume mouse? no need; mouse filter ignore on buttons
	if event is InputEventMouseButton and event.pressed:
		# Block mouse interaction for this UI
		var vp = get_viewport()
		if vp:
			vp.set_input_as_handled()

func _move_focus(dir: Vector2):
	if focusables.is_empty():
		return
	var current = focusables[focus_index]
	var cid = str(current.id)

	# Tab navigation
	if cid.begins_with("tab_"):
		if dir == Vector2.LEFT or dir == Vector2.RIGHT:
			if cid == "tab_buy" and dir == Vector2.RIGHT:
				_focus_by_id("tab_sell")
			elif cid == "tab_sell" and dir == Vector2.LEFT:
				_focus_by_id("tab_buy")
			return
		if dir == Vector2.DOWN:
			# go to first control in content
			if current_tab == "BUY":
				_focus_by_id("buy_minus")
			else:
				_focus_by_id("sell_action")
			return
		return

	if current_tab == "BUY":
		_move_focus_buy(cid, dir)
	else:
		_move_focus_sell(cid, dir)

func _move_focus_buy(cid: String, dir: Vector2):
	if cid == "buy_minus":
		if dir == Vector2.RIGHT:
			_focus_by_id("buy_plus")
		elif dir == Vector2.UP:
			_focus_by_id("tab_buy")
		elif dir == Vector2.DOWN:
			_focus_by_id("buy_action")
	elif cid == "buy_plus":
		if dir == Vector2.LEFT:
			_focus_by_id("buy_minus")
		elif dir == Vector2.UP:
			_focus_by_id("tab_buy")
		elif dir == Vector2.DOWN:
			_focus_by_id("buy_action")
	elif cid == "buy_action":
		if dir == Vector2.UP:
			_focus_by_id("buy_minus")
		elif dir == Vector2.DOWN:
			_focus_by_id("buy_close")
	elif cid == "buy_close":
		if dir == Vector2.UP:
			_focus_by_id("buy_action")

func _move_focus_sell(cid: String, dir: Vector2):
	if cid == "sell_action":
		if dir == Vector2.UP:
			_focus_by_id("tab_sell")
		elif dir == Vector2.DOWN:
			_focus_by_id("sell_close")
	elif cid == "sell_close":
		if dir == Vector2.UP:
			_focus_by_id("sell_action")

func _focus_by_id(id: String):
	for i in range(focusables.size()):
		if str(focusables[i].id) == id:
			if focus_index != i:
				focus_index = i
				_update_focus_visuals()
				_play_ui_click()
			return

func _update_focus_visuals():
	# Tabs
	for b in [tab_buy_btn, tab_sell_btn]:
		var is_active = (b == tab_buy_btn and current_tab == "BUY") or (b == tab_sell_btn and current_tab == "SELL")
		var is_focused = false
		for i in range(focusables.size()):
			if i == focus_index and focusables[i].node == b:
				is_focused = true
		if is_focused:
			b.add_theme_stylebox_override("normal", _style_tab_focus)
			b.add_theme_stylebox_override("hover", _style_tab_focus)
			b.add_theme_stylebox_override("pressed", _style_tab_focus)
			b.add_theme_stylebox_override("disabled", _style_tab_focus)
		elif is_active:
			b.add_theme_stylebox_override("normal", _style_tab_active)
			b.add_theme_stylebox_override("hover", _style_tab_active)
			b.add_theme_stylebox_override("pressed", _style_tab_active)
			b.add_theme_stylebox_override("disabled", _style_tab_active)
		else:
			b.add_theme_stylebox_override("normal", _style_tab_normal)
			b.add_theme_stylebox_override("hover", _style_tab_normal)
			b.add_theme_stylebox_override("pressed", _style_tab_normal)
			b.add_theme_stylebox_override("disabled", _style_tab_normal)

	# Other buttons
	var all_buttons = [buy_minus_btn, buy_plus_btn, buy_action_btn, buy_close_btn, sell_action_btn, sell_close_btn]
	for b in all_buttons:
		if not b or not is_instance_valid(b):
			continue
		var is_focused = false
		for i in range(focusables.size()):
			if i == focus_index and focusables[i].node == b:
				is_focused = true
		var style = _style_focus if is_focused else _style_normal
		b.add_theme_stylebox_override("normal", style)
		b.add_theme_stylebox_override("hover", style)
		b.add_theme_stylebox_override("pressed", style)
		b.add_theme_stylebox_override("disabled", style)
		# disabled visual cue
		if b.disabled:
			b.modulate = Color(0.6, 0.6, 0.6, 0.9)
		else:
			b.modulate = Color(1, 1, 1, 1)

func _activate_focused():
	if focusables.is_empty():
		return
	_play_ui_click()
	var cur = focusables[focus_index]
	var id = str(cur.id)
	match id:
		"tab_buy":
			_switch_tab("BUY")
		"tab_sell":
			_switch_tab("SELL")
		"buy_minus":
			_decrease_quantity()
		"buy_plus":
			_increase_quantity()
		"buy_action":
			_confirm_buy()
		"buy_close":
			close_shop()
		"sell_action":
			_confirm_sell()
		"sell_close":
			close_shop()
	_refresh_all()
	_update_focus_visuals()

func _switch_tab(tab: String):
	if current_tab == tab:
		return
	current_tab = tab
	message_label.text = ""
	_update_tab_visibility()
	_rebuild_focusables()
	# set sensible default focus
	if tab == "BUY":
		_focus_by_id("buy_action")
	else:
		_focus_by_id("sell_action")
	_refresh_all()
	_update_focus_visuals()

func _increase_quantity():
	var gm = _get_gold_manager()
	if not gm:
		return
	var max_qty = max(1, int(floor(gm.get_gold() / float(seed_price))))
	if quantity < max_qty:
		quantity += 1
		_play_ui_click()
		_refresh_buy()
		_update_focus_visuals()

func _decrease_quantity():
	if quantity > 1:
		quantity -= 1
		_play_ui_click()
		_refresh_buy()
		_update_focus_visuals()

func _confirm_buy():
	var gm = _get_gold_manager()
	var dm = _get_delivery_manager()
	if not gm or not dm:
		return
	if dm.is_busy() or not dm.can_start_delivery():
		if dm.has_method("is_seed_package_waiting") and dm.is_seed_package_waiting():
			_set_message("Collect seed package first")
		else:
			_set_message("Delivery in progress")
		_refresh_all()
		return
	var total = quantity * seed_price
	if not gm.has_enough_gold(total):
		_set_message("Not Enough Gold")
		_refresh_all()
		return
	if gm.spend_gold(total):
		if dm.start_seed_delivery(quantity):
			close_shop()
		else:
			gm.add_gold(total)
			_set_message("Order failed")
			_refresh_all()

func _confirm_sell():
	var dm = _get_delivery_manager()
	var ps = _get_packing_station()
	if not dm or not ps:
		return
	if dm.is_busy() or not dm.can_start_delivery():
		if dm.has_method("is_seed_package_waiting") and dm.is_seed_package_waiting():
			_set_message("Collect seed package first")
		else:
			_set_message("Delivery in progress")
		_refresh_all()
		return
	if not ps.is_full():
		_set_message("Package must contain exactly 3 plants")
		_refresh_all()
		return
	var payload = ps.get_package_data()
	if payload.size() != 3:
		_set_message("Package must contain exactly 3 plants")
		_refresh_all()
		return
	# DM calculates reward from payload
	if dm.start_outgoing_delivery(payload):
		ps.clear_package()
		close_shop()
	else:
		if dm.has_method("is_seed_package_waiting") and dm.is_seed_package_waiting():
			_set_message("Collect seed package first")
		else:
			_set_message("Cannot send package")
		_refresh_all()

func _set_player_movement(enabled: bool):
	var main = get_tree().root.get_node_or_null("Main")
	if not main:
		return
	var zane = main.get_node_or_null("Zane")
	if zane:
		zane.set_physics_process(enabled)

func _get_gold_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("GoldManager")
	return null

func _get_delivery_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("DeliveryManager")
	return null

func _get_packing_station():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("PackingStation")
	return null
