extends Control

@onready var status_label: Label = $VBoxContainer/StatusLabel
@onready var progress_bar: ProgressBar = $VBoxContainer/ProgressBar

func _ready():
	visible = false
	var dm = _get_delivery_manager()
	if dm:
		dm.state_changed.connect(_on_state_changed)
		dm.delivery_progress.connect(_on_delivery_progress)
		_on_state_changed(dm.state)

func _get_delivery_manager():
	var main = get_tree().root.get_node_or_null("Main")
	if main:
		return main.get_node_or_null("DeliveryManager")
	return null

func _on_state_changed(new_state: int) -> void:
	var dm = _get_delivery_manager()
	if not dm:
		visible = false
		return
	if new_state == dm.DeliveryState.DELIVERING:
		visible = true
		if dm.get_delivery_type() == dm.DeliveryType.OUTGOING_PLANTS:
			status_label.text = "Your package is on its way"
		else:
			status_label.text = "Wait for your order to arrive"
		progress_bar.value = 0
	else:
		visible = false

func _on_delivery_progress(progress: float) -> void:
	if progress_bar:
		progress_bar.value = progress * 100.0
