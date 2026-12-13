extends Node2D
class_name Plant

signal stage_changed
signal maturation_started
signal maturation_completed

enum GrowthStage {
	SEED,
	SPROUT,
	YOUNG_PLANT,
	MATURE_PLANT
}

enum PlantCategory {
	ORDINARY,
	MUTATED
}

const MATURATION_DURATION: float = 40.0
const MUTATED_CHANCE: float = 0.15

const RARE_SPECIES: Array = [
	{"id": "moonveil", "name": "Moonveil", "color": Color(0.75, 0.85, 1.0)},
	{"id": "bloodthorn", "name": "Bloodthorn", "color": Color(0.85, 0.15, 0.2)},
	{"id": "glassroot", "name": "Glassroot", "color": Color(0.7, 0.95, 0.95)},
	{"id": "wispbloom", "name": "Wispbloom", "color": Color(0.6, 1.0, 0.75)},
	{"id": "void_orchid", "name": "Void Orchid", "color": Color(0.45, 0.2, 0.75)},
	{"id": "sunken_gold", "name": "Sunken Gold", "color": Color(1.0, 0.82, 0.25)},
	{"id": "spiral_fern", "name": "Spiral Fern", "color": Color(0.2, 0.75, 0.45)},
	{"id": "weeping_lily", "name": "Weeping Lily", "color": Color(0.85, 0.55, 0.9)},
	{"id": "starcap", "name": "Starcap", "color": Color(1.0, 1.0, 0.55)},
	{"id": "veinroot", "name": "Veinroot", "color": Color(0.7, 0.25, 0.25)},
	{"id": "prism_petal", "name": "Prism Petal", "color": Color(1.0, 0.45, 0.75)},
	{"id": "hollow_claw", "name": "Hollow Claw", "color": Color(0.6, 0.6, 0.65)},
	{"id": "duskbell", "name": "Duskbell", "color": Color(0.35, 0.35, 0.8)},
	{"id": "frostbite_bloom", "name": "Frostbite Bloom", "color": Color(0.55, 0.85, 1.0)},
	{"id": "watcher_bloom", "name": "Watcher Bloom", "color": Color(0.95, 0.35, 0.35)},
]

static func get_rare_species() -> Array:
	return RARE_SPECIES

static func get_species_by_id(id: String) -> Dictionary:
	for s in RARE_SPECIES:
		if str(s.get("id", "")) == id:
			return s
	return {}

static func get_species_name(id: String) -> String:
	var s = get_species_by_id(id)
	if not s.is_empty():
		return str(s.get("name", id))
	if id == "ordinary_proto":
		return "Ordinary Plant"
	return id

static func get_species_color(id: String, category: int, stage: int) -> Color:
	var is_mutated = category == PlantCategory.MUTATED
	if not is_mutated:
		match stage:
			GrowthStage.SEED:
				return Color(0.6, 0.4, 0.2)
			GrowthStage.SPROUT:
				return Color(0.4, 0.8, 0.3)
			GrowthStage.YOUNG_PLANT:
				return Color(0.3, 0.9, 0.4)
			GrowthStage.MATURE_PLANT:
				return Color(0.2, 1.0, 0.3)
			_:
				return Color(1, 1, 1)
	var spec = get_species_by_id(id)
	var base: Color = spec.get("color", Color(1.0, 0.35, 0.95)) if not spec.is_empty() else Color(1.0, 0.35, 0.95)
	# Stage-based brightness/shape cue via scale handled separately; color slightly varies by stage
	match stage:
		GrowthStage.SEED:
			return base.darkened(0.35)
		GrowthStage.SPROUT:
			return base.darkened(0.15)
		GrowthStage.YOUNG_PLANT:
			return base.lightened(0.05)
		GrowthStage.MATURE_PLANT:
			return base
		_:
			return base

static func _resolve_rare_asset_id(id: String) -> String:
	# Handle filename/id mismatches without renaming assets
	if id == "watcher_bloom":
		# Files are named watcher_blood_*.png in assets
		return "watcher_blood"
	return id

static func get_mature_texture_path(id: String, category: int) -> String:
	if category == PlantCategory.MUTATED:
		if get_species_by_id(id).is_empty():
			return ""
		var asset_id = _resolve_rare_asset_id(id)
		return "res://assets/rare_plants/rare_plants_mature/%s_mature.png" % asset_id
	return "res://assets/ordinary_plants/ordinary_plant_mature.png"

static func get_pot_texture_path(id: String, category: int) -> String:
	if category == PlantCategory.MUTATED:
		if get_species_by_id(id).is_empty():
			return ""
		var asset_id = _resolve_rare_asset_id(id)
		return "res://assets/rare_plants/rare_plants_pot/%s_pot.png" % asset_id
	return "res://assets/ordinary_plants/ordinary_plant_pot.png"

static var _texture_cache: Dictionary = {}
static var _texture_content_offset_cache: Dictionary = {}

static func get_cached_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _texture_cache.has(path):
		return _texture_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var tex = load(path)
	if tex is Texture2D:
		_texture_cache[path] = tex
		return tex
	return null

static func get_texture_content_center_offset(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2.ZERO
	var key = tex.get_rid()
	if _texture_content_offset_cache.has(key):
		return _texture_content_offset_cache[key]
	var img = tex.get_image()
	if img == null:
		_texture_content_offset_cache[key] = Vector2.ZERO
		return Vector2.ZERO
	var used = img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		_texture_content_offset_cache[key] = Vector2.ZERO
		return Vector2.ZERO
	var tex_size = Vector2(tex.get_size())
	var used_pos = Vector2(used.position)
	var used_size = Vector2(used.size)
	var content_center = used_pos + used_size * 0.5
	var tex_center = tex_size * 0.5
	var off = tex_center - content_center
	_texture_content_offset_cache[key] = off
	return off

@export var growth_stage: GrowthStage = GrowthStage.SEED

var seed_sprite: Sprite2D = null
var sprout_sprite: Sprite2D = null
var young_plant_sprite: Sprite2D = null
var mature_plant_sprite: Sprite2D = null

var water_count: int = 0
var maturation_timer: Timer = null
var is_maturing: bool = false
var _default_placeholder_texture: Texture2D = null

# Plant type data - rolled once at planting, never rerolled
var plant_category: PlantCategory = PlantCategory.ORDINARY
var plant_id: String = "ordinary_proto"
var type_rolled: bool = false

func _ready():
	_resolve_stage_sprites()
	if mature_plant_sprite and mature_plant_sprite.texture:
		_default_placeholder_texture = mature_plant_sprite.texture
	update_visual()

func _resolve_stage_sprites() -> void:
	# Prefer SoilPlot scene-based anchors (editable in SoilPlot editor), fallback to own children.
	var p = get_parent()
	var root: Node = null
	if p:
		root = p.get_node_or_null("PlantVisualRoot")
	if root == null:
		root = self
	seed_sprite = _resolve_sprite(root, "SeedAnchor/SeedSprite", "SeedSprite")
	sprout_sprite = _resolve_sprite(root, "SproutAnchor/SproutSprite", "SproutSprite")
	young_plant_sprite = _resolve_sprite(root, "YoungPlantAnchor/YoungPlantSprite", "YoungPlantSprite")
	mature_plant_sprite = _resolve_sprite(root, "MaturePlantAnchor/MaturePlantSprite", "MaturePlantSprite")

func _resolve_sprite(root: Node, primary: String, fallback: String) -> Sprite2D:
	if root == null:
		return null
	var n = root.get_node_or_null(primary)
	if n == null:
		n = root.get_node_or_null(fallback)
	return n as Sprite2D

func roll_plant_type() -> void:
	if type_rolled:
		return
	type_rolled = true
	var roll = randf()
	if roll < MUTATED_CHANCE:
		plant_category = PlantCategory.MUTATED
		var idx = randi() % RARE_SPECIES.size()
		var spec = RARE_SPECIES[idx]
		plant_id = str(spec.get("id", "moonveil"))
	else:
		plant_category = PlantCategory.ORDINARY
		plant_id = "ordinary_proto"
	update_visual()

func get_category_name() -> String:
	if plant_category == PlantCategory.MUTATED:
		return "Mutated"
	return "Ordinary"

func water_plant() -> bool:
	if growth_stage == GrowthStage.MATURE_PLANT:
		return false
	if is_maturing:
		return false
	
	water_count += 1
	
	match growth_stage:
		GrowthStage.SEED:
			growth_stage = GrowthStage.SPROUT
			update_visual()
			emit_signal("stage_changed")
			return true
		GrowthStage.SPROUT:
			growth_stage = GrowthStage.YOUNG_PLANT
			update_visual()
			emit_signal("stage_changed")
			return true
		GrowthStage.YOUNG_PLANT:
			start_maturation()
			emit_signal("stage_changed")
			return true
		_:
			pass
	
	update_visual()
	emit_signal("stage_changed")
	return true

func start_maturation():
	if is_maturing:
		return
	_start_maturation_with_time(MATURATION_DURATION)

func _start_maturation_with_time(time_left: float):
	if is_maturing:
		return
	is_maturing = true
	maturation_timer = Timer.new()
	add_child(maturation_timer)
	maturation_timer.one_shot = true
	maturation_timer.timeout.connect(_on_maturation_complete)
	maturation_timer.start(max(0.01, time_left))
	emit_signal("maturation_started")

func _on_maturation_complete():
	is_maturing = false
	growth_stage = GrowthStage.MATURE_PLANT
	update_visual()
	emit_signal("stage_changed")
	emit_signal("maturation_completed")
	if maturation_timer:
		maturation_timer.queue_free()
		maturation_timer = null

func is_mature() -> bool:
	return growth_stage == GrowthStage.MATURE_PLANT

func can_be_watered() -> bool:
	if growth_stage == GrowthStage.MATURE_PLANT:
		return false
	if is_maturing:
		return false
	return true

func can_be_harvested() -> bool:
	return growth_stage == GrowthStage.MATURE_PLANT and not is_maturing

func get_maturation_time_left() -> float:
	if maturation_timer and is_maturing:
		return max(0.0, maturation_timer.time_left)
	return 0.0

func get_growth_percentage() -> int:
	if not is_maturing:
		if growth_stage == GrowthStage.MATURE_PLANT:
			return 100
		return 0
	if maturation_timer:
		var elapsed = MATURATION_DURATION - maturation_timer.time_left
		var pct = int(clamp((elapsed / MATURATION_DURATION) * 100.0, 0.0, 100.0))
		return pct
	return 0

func cleanup():
	if maturation_timer:
		maturation_timer.stop()
		maturation_timer.queue_free()
		maturation_timer = null

func get_plant_data() -> Dictionary:
	return {
		"plant_category": plant_category,
		"plant_id": plant_id,
		"growth_stage": growth_stage,
		"water_count": water_count,
		"is_maturing": is_maturing,
		"type_rolled": type_rolled,
		"maturation_time_left": get_maturation_time_left()
	}

func apply_plant_data(data: Dictionary) -> void:
	if data.has("plant_category"):
		plant_category = int(data["plant_category"]) as PlantCategory
	if data.has("plant_id"):
		plant_id = str(data["plant_id"])
	if data.has("growth_stage"):
		growth_stage = int(data["growth_stage"]) as GrowthStage
	if data.has("water_count"):
		water_count = int(data["water_count"])
	if data.has("type_rolled"):
		type_rolled = bool(data["type_rolled"])
	# Reset maturation runtime state before restoring
	if maturation_timer:
		maturation_timer.stop()
		maturation_timer.queue_free()
		maturation_timer = null
	is_maturing = false
	var want_maturing = bool(data.get("is_maturing", false))
	var time_left = float(data.get("maturation_time_left", 0.0))
	if want_maturing and growth_stage == GrowthStage.YOUNG_PLANT and time_left > 0.0:
		_start_maturation_with_time(time_left)
	elif want_maturing and growth_stage == GrowthStage.YOUNG_PLANT and time_left <= 0.0:
		# Safety: if saved as maturing but no time left, treat as mature
		growth_stage = GrowthStage.MATURE_PLANT
		is_maturing = false
	update_visual()

func _get_placeholder_texture() -> Texture2D:
	if _default_placeholder_texture:
		return _default_placeholder_texture
	var t = PlaceholderTexture2D.new()
	t.size = Vector2(16, 16)
	_default_placeholder_texture = t
	return t

static func get_growing_texture_path(stage: int) -> String:
	match stage:
		GrowthStage.SEED:
			return "res://assets/growing_plants/seed.png"
		GrowthStage.SPROUT:
			return "res://assets/growing_plants/sprout_1.png"
		GrowthStage.YOUNG_PLANT:
			return "res://assets/growing_plants/sprout_2.png"
		_:
			return ""

static func get_visual_texture_for_state(plant_id: String, category: int, stage: int, harvested_or_potted: bool) -> Texture2D:
	# Seed/Sprout/Young use growing plant assets
	if stage != GrowthStage.MATURE_PLANT:
		var path = get_growing_texture_path(stage)
		var tex = get_cached_texture(path)
		return tex
	if harvested_or_potted:
		return get_cached_texture(get_pot_texture_path(plant_id, category))
	return get_cached_texture(get_mature_texture_path(plant_id, category))

static func get_visual_scale_for_texture(tex: Texture2D, stage: int, harvested_or_potted: bool) -> Vector2:
	if tex == null:
		match stage:
			GrowthStage.SEED:
				return Vector2(0.3, 0.3)
			GrowthStage.SPROUT:
				return Vector2(0.5, 0.5)
			GrowthStage.YOUNG_PLANT:
				return Vector2(0.7, 0.7)
			GrowthStage.MATURE_PLANT:
				return Vector2(1.0, 1.0)
			_:
				return Vector2(1.0, 1.0)
	var h = max(1.0, tex.get_height())
	var target_h = 46.0
	if harvested_or_potted:
		target_h = 52.0
	elif stage == GrowthStage.SEED:
		target_h = 14.0
	elif stage == GrowthStage.SPROUT:
		target_h = 22.0
	elif stage == GrowthStage.YOUNG_PLANT:
		target_h = 32.0
	elif stage == GrowthStage.MATURE_PLANT:
		target_h = 20.0
	var s = target_h / h
	return Vector2(s, s)

func _get_stage_sprite(stage: int) -> Sprite2D:
	match stage:
		GrowthStage.SEED:
			return seed_sprite
		GrowthStage.SPROUT:
			return sprout_sprite
		GrowthStage.YOUNG_PLANT:
			return young_plant_sprite
		GrowthStage.MATURE_PLANT:
			return mature_plant_sprite
		_:
			return null

func _all_stage_sprites() -> Array:
	return [seed_sprite, sprout_sprite, young_plant_sprite, mature_plant_sprite]

func _hide_all_stage_sprites() -> void:
	for s in _all_stage_sprites():
		if s and is_instance_valid(s):
			s.visible = false

func update_visual():
	# Show only the current stage sprite; never overwrite manually set positions.
	if seed_sprite == null or sprout_sprite == null or young_plant_sprite == null or mature_plant_sprite == null:
		_resolve_stage_sprites()
	_hide_all_stage_sprites()
	var current_sprite = _get_stage_sprite(int(growth_stage))
	if not current_sprite or not is_instance_valid(current_sprite):
		return
	current_sprite.visible = true

	if growth_stage != GrowthStage.MATURE_PLANT:
		var tex = get_cached_texture(get_growing_texture_path(int(growth_stage)))
		if tex:
			current_sprite.texture = tex
			current_sprite.offset = get_texture_content_center_offset(tex)
			current_sprite.modulate = Color(1, 1, 1, 1)
			if growth_stage == GrowthStage.YOUNG_PLANT and is_maturing:
				current_sprite.modulate = Color(1.08, 1.08, 1.08, 1.0)
		else:
			var ph = _get_placeholder_texture()
			current_sprite.texture = ph
			current_sprite.offset = Vector2.ZERO
			var col = get_species_color(plant_id, int(plant_category), int(growth_stage))
			if growth_stage == GrowthStage.YOUNG_PLANT and is_maturing:
				col = col.lightened(0.08)
			current_sprite.modulate = col
		return

	# Mature plant growing in soil: mature artwork (no pot)
	var tex = get_cached_texture(get_mature_texture_path(plant_id, int(plant_category)))
	if tex:
		current_sprite.texture = tex
		current_sprite.offset = get_texture_content_center_offset(tex)
		current_sprite.modulate = Color(1, 1, 1, 1)
		# Normalize mature size across species/textures so ordinary and rare appear similar in pot.
		current_sprite.scale = get_visual_scale_for_texture(tex, int(growth_stage), false)
	else:
		var ph = _get_placeholder_texture()
		current_sprite.texture = ph
		current_sprite.offset = Vector2.ZERO
		current_sprite.modulate = get_species_color(plant_id, int(plant_category), int(growth_stage))
		current_sprite.scale = Vector2(1.0, 1.0)
