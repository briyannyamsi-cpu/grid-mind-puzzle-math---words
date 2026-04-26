extends Node
## Musique + SFX. Buses **Music** et **SFX**. Voir `res://Audio/CREDITS.txt`.

# Musiques
const BGM_MENU_PATH := "res://Audio/bgm_menu.ogg"
const BGM_MATH_PATH := "res://Audio/bgm_math.ogg"
const BGM_WORD_PATH := "res://Audio/bgm_word.ogg"

# Effets sonores
const SFX_CLICK_PATH := "res://Audio/sfx_click.ogg"
const SFX_HOVER_PATH := "res://Audio/sfx_hover.ogg"
const SFX_PLACE_PATH := "res://Audio/sfx_place.ogg"
const SFX_CORRECT_PATH := "res://Audio/sfx_correct.ogg"
const SFX_WRONG_PATH := "res://Audio/sfx_wrong.ogg"
const SFX_WIN_PATH := "res://Audio/sfx_win.ogg"

var _music: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0

# Streams audio
var _bgm_streams: Dictionary = {}
var _sfx_streams: Dictionary = {}


func _ready() -> void:
	_ensure_buses()
	_init_music_player()
	_init_sfx_pool()
	_load_all_audio()
	_apply_saved_volumes()
	play_bgm_menu()

func _init_music_player() -> void:
	_music = AudioStreamPlayer.new()
	_music.name = "BgmPlayer"
	_music.bus = "Music"
	_music.volume_db = -10.0
	add_child(_music)

func _init_sfx_pool() -> void:
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer%d" % i
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

func _load_all_audio() -> void:
	# Charger les musiques
	_bgm_streams["menu"] = _load_stream(BGM_MENU_PATH, true)
	_bgm_streams["math"] = _load_stream(BGM_MATH_PATH, true)
	_bgm_streams["word"] = _load_stream(BGM_WORD_PATH, true)
	
	# Charger les SFX
	_sfx_streams["click"] = _load_stream(SFX_CLICK_PATH, false)
	_sfx_streams["hover"] = _load_stream(SFX_HOVER_PATH, false)
	_sfx_streams["place"] = _load_stream(SFX_PLACE_PATH, false)
	_sfx_streams["correct"] = _load_stream(SFX_CORRECT_PATH, false)
	_sfx_streams["wrong"] = _load_stream(SFX_WRONG_PATH, false)
	_sfx_streams["win"] = _load_stream(SFX_WIN_PATH, false)

func _load_stream(path: String, loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("Audio file not found: " + path)
		return null
	
	var stream: AudioStream = load(path)
	if stream == null:
		return null
		
	if loop:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		elif stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
	
	return stream


func _ensure_buses() -> void:
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus(1)
		AudioServer.set_bus_name(1, "Music")
		AudioServer.set_bus_send(1, "Master")
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus(2)
		AudioServer.set_bus_name(2, "SFX")
		AudioServer.set_bus_send(2, "Master")


func _apply_saved_volumes() -> void:
	var mv: float = float(SettingsManager.get_setting("audio", "music_volume", 0.7))
	var sv: float = float(SettingsManager.get_setting("audio", "sfx_volume", 0.8))
	set_music_volume_linear(mv)
	set_sfx_volume_linear(sv)


func set_music_volume_linear(linear: float) -> void:
	var b := AudioServer.get_bus_index("Music")
	if b >= 0:
		AudioServer.set_bus_volume_db(b, linear_to_db(clampf(linear, 0.0, 1.0)))


func set_sfx_volume_linear(linear: float) -> void:
	var b := AudioServer.get_bus_index("SFX")
	if b >= 0:
		AudioServer.set_bus_volume_db(b, linear_to_db(clampf(linear, 0.0, 1.0)))


# ========== MUSIQUES ==========

func play_bgm_menu() -> void:
	_play_bgm("menu")

func play_bgm_math() -> void:
	_play_bgm("math")

func play_bgm_word() -> void:
	_play_bgm("word")

func _play_bgm(track: String) -> void:
	if _music == null:
		return
	
	var stream = _bgm_streams.get(track)
	if stream == null:
		return
	
	# Si c'est déjà la même musique qui joue, ne rien faire
	if _music.stream == stream and _music.playing:
		return
	
	# Crossfade optionnel ici
	_music.stop()
	_music.stream = stream
	_music.play()


func stop_bgm() -> void:
	if _music and _music.playing:
		_music.stop()


func pause_bgm() -> void:
	if _music and _music.playing:
		_music.stream_paused = true


func resume_bgm() -> void:
	if _music and _music.stream_paused:
		_music.stream_paused = false


# ========== EFFETS SONORES ==========

func play_ui_click() -> void:
	_play_sfx("click", -12.0)

func play_ui_hover() -> void:
	_play_sfx("hover", -20.0)

func play_tile_place() -> void:
	_play_sfx("place", -10.0)

func play_correct() -> void:
	_play_sfx("correct", -8.0, 1.0)

func play_wrong() -> void:
	_play_sfx("wrong", -15.0, 0.9)


# Compat (anciens appels dans certains scripts)
func play_success() -> void:
	play_correct()


func play_error() -> void:
	play_wrong()

func play_win() -> void:
	_play_sfx("win", -5.0, 1.0)

func _play_sfx(sfx_name: String, db: float = -10.0, pitch_scale: float = 1.0) -> void:
	var stream = _sfx_streams.get(sfx_name)
	if stream == null:
		return
	if _sfx_pool.is_empty():
		return
	
	var p := _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stop()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch_scale
	p.play()


# ========== UTILITAIRES ==========

func linear_to_db(linear: float) -> float:
	if linear <= 0.0001:
		return -80.0
	return 20.0 * log(linear) / log(10.0)


func has_audio_file(path: String) -> bool:
	return ResourceLoader.exists(path)
