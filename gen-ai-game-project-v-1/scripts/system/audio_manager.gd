extends Node

# Centralized SFX playback manager.
# Autoload as AudioManager. Plays only on successful/intentional events as wired by gameplay/UI.

const BUS_SFX := "SFX"
const BUS_MUSIC := "Music"
const CLICK_DEBOUNCE_SEC := 0.05
const BGM_PATH := "res://assets/music/clair-nature-635099.mp3"
const DEFAULT_MUSIC_VOLUME := 0.65

var _streams: Dictionary = {}
var _players: Dictionary = {}
var _last_click_msec: int = -999999
var _bgm_player: AudioStreamPlayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_sfx_bus()
	_ensure_music_bus()
	# Default startup volume only; in-game adjustments are not persisted as settings.
	set_music_volume_linear(DEFAULT_MUSIC_VOLUME)
	_load_streams()
	_create_players()
	_setup_bgm()

func _ensure_sfx_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_SFX)
	if idx == -1:
		AudioServer.add_bus(AudioServer.get_bus_count())
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, BUS_SFX)
		AudioServer.set_bus_send(idx, "Master")
	# Ensure not muted by default
	AudioServer.set_bus_mute(idx, false)

func _ensure_music_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx == -1:
		AudioServer.add_bus(AudioServer.get_bus_count())
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, BUS_MUSIC)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_mute(idx, false)

func _load_streams() -> void:
	_streams["bell_notification"] = load("res://assets/sfx/bell_notification.wav")
	_streams["goldcoinprize1999"] = load("res://assets/sfx/goldcoinprize1999.wav")
	_streams["interface_click"] = load("res://assets/sfx/interface_click.wav")
	_streams["liquid_bubble"] = load("res://assets/sfx/liquid_bubble.wav")
	_streams["small_hit"] = load("res://assets/sfx/small_hit.wav")

func _create_players() -> void:
	for key in _streams.keys():
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%s" % key
		p.stream = _streams[key]
		p.bus = BUS_SFX
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players[key] = p

func play_bell_notification() -> void:
	_play("bell_notification")

func play_gold_awarded() -> void:
	_play("goldcoinprize1999")

func play_watering() -> void:
	_play("liquid_bubble")

func play_planting_seed() -> void:
	_play("small_hit")

func play_interface_click(force: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if not force and (now - _last_click_msec) < int(CLICK_DEBOUNCE_SEC * 1000.0):
		return
	_last_click_msec = now
	_play("interface_click")

func set_sfx_volume_linear(value: float) -> void:
	_ensure_sfx_bus()
	var idx := AudioServer.get_bus_index(BUS_SFX)
	if idx == -1:
		return
	var v: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(v))
	AudioServer.set_bus_mute(idx, v <= 0.0001)

func get_sfx_volume_linear() -> float:
	var idx := AudioServer.get_bus_index(BUS_SFX)
	if idx == -1:
		return 1.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))

func set_sfx_volume_db(db: float) -> void:
	_ensure_sfx_bus()
	var idx := AudioServer.get_bus_index(BUS_SFX)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, db)

func _setup_bgm() -> void:
	if _bgm_player and is_instance_valid(_bgm_player):
		return
	if not ResourceLoader.exists(BGM_PATH):
		push_warning("[AudioManager] BGM not found: %s" % BGM_PATH)
		return
	var stream = load(BGM_PATH)
	if stream == null:
		push_warning("[AudioManager] Failed to load BGM: %s" % BGM_PATH)
		return
	# Ensure loop for continuous BGM.
	if stream is AudioStreamMP3:
		stream.loop = true
	elif "loop" in stream:
		stream.loop = true
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.stream = stream
	_bgm_player.bus = BUS_MUSIC
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.autoplay = false
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)
	_bgm_player.play()

func _on_bgm_finished() -> void:
	# Defensive loop in case stream loop flag is not honored.
	if _bgm_player and is_instance_valid(_bgm_player) and _bgm_player.stream:
		if _bgm_player.stream is AudioStreamMP3 and not _bgm_player.stream.loop:
			_bgm_player.stream.loop = true
		_bgm_player.play()

func set_music_volume_linear(value: float) -> void:
	_ensure_music_bus()
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx == -1:
		return
	var v: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(v))
	AudioServer.set_bus_mute(idx, v <= 0.0001)

func get_music_volume_linear() -> float:
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx == -1:
		return 1.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))

func _play(key: String) -> void:
	var p: AudioStreamPlayer = _players.get(key, null)
	if p == null:
		return
	if p.stream == null:
		return
	# Restart to make event audible even if triggered in quick succession intentionally.
	p.stop()
	p.play()
