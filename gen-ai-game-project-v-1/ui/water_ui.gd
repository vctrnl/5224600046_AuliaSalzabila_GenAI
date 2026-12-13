extends Control

@onready var boxes_label: Label = $BoxesLabel
@onready var amount_label: Label = $AmountLabel

func _ready():
	var watering_can = get_node("/root/Main/WateringCan")
	if watering_can:
		watering_can.water_changed.connect(_on_water_changed)
		_on_water_changed(watering_can.current_water, watering_can.max_water)

func _on_water_changed(current: int, max_amount: int):
	var filled_count := clampi(current, 0, maxi(max_amount, 0))
	var empty_count := maxi(max_amount - filled_count, 0)
	var filled := "■".repeat(filled_count)
	var empty := "□".repeat(empty_count)
	if boxes_label:
		boxes_label.text = filled + empty
	if amount_label:
		amount_label.text = "%d/%d" % [filled_count, maxi(max_amount, 0)]
