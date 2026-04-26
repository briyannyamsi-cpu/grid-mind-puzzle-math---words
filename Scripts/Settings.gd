extends CanvasLayer

# UI References - loaded dynamically
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SFXSlider
@onready var sfx_value: Label = %SFXValue
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var quality_option: OptionButton = %QualityOption
@onready var language_option: OptionButton = %LanguageOption
@onready var color_cyan: Button = %ColorCyan
@onready var color_green: Button = %ColorGreen
@onready var color_orange: Button = %ColorOrange
@onready var color_purple: Button = %ColorPurple
@onready var color_yellow: Button = %ColorYellow
@onready var current_color_label: Label = %CurrentColorLabel
@onready var back_btn: Button = %BackBtn
@onready var save_btn: Button = %SaveBtn
@onready var animation_player: AnimationPlayer = $AnimationPlayer
# CanvasLayer n'a pas de modulate — on anime le conteneur racine à la place
@onready var _root_container: Control = $MarginContainer

# Settings state
var _current_music_volume: float = 0.7
var _current_sfx_volume: float = 0.8
var _current_resolution: int = 1
var _current_quality: int = 1
var _current_language: int = 0
var _current_color: String = "cyan"
var _has_changes: bool = false

func _ready():
	print("Settings: Initializing...")
	_animate_entry()
	_load_current_settings()
	_connect_signals()
	_update_ui()

# CORRECTION 1 : fonction vide remplacée par une vraie animation d'entrée
func _animate_entry():
	_root_container.modulate = Color(0, 0, 0, 0)
	var tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_root_container, "modulate", Color(1, 1, 1, 1), 0.3)

func _load_current_settings():
	# CORRECTION 2 : vérifier que SettingsManager existe avant de l'utiliser
	if not Engine.has_singleton("SettingsManager"):
		print("Settings: SettingsManager not found, using defaults.")
		return

	_current_music_volume = SettingsManager.get_setting("audio", "music_volume", 0.7)
	_current_sfx_volume   = SettingsManager.get_setting("audio", "sfx_volume", 0.8)
	_current_resolution   = SettingsManager.get_setting("graphics", "resolution", 1)
	_current_quality      = SettingsManager.get_setting("graphics", "quality", 1)
	_current_language     = SettingsManager.get_setting("game", "language", 0)
	_current_color        = SettingsManager.get_setting("ui", "accent_color", "cyan")

func _connect_signals():
	music_slider.value_changed.connect(_on_music_slider_changed)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)

	resolution_option.item_selected.connect(_on_resolution_changed)
	quality_option.item_selected.connect(_on_quality_changed)
	language_option.item_selected.connect(_on_language_changed)

	color_cyan.pressed.connect(func(): _on_color_selected("cyan"))
	color_green.pressed.connect(func(): _on_color_selected("green"))
	color_orange.pressed.connect(func(): _on_color_selected("orange"))
	color_purple.pressed.connect(func(): _on_color_selected("purple"))
	color_yellow.pressed.connect(func(): _on_color_selected("yellow"))

	back_btn.pressed.connect(_on_back_pressed)
	save_btn.pressed.connect(_on_save_pressed)

func _update_ui():
	music_slider.value = _current_music_volume
	music_value.text   = str(int(_current_music_volume * 100)) + "%"

	sfx_slider.value = _current_sfx_volume
	sfx_value.text   = str(int(_current_sfx_volume * 100)) + "%"

	resolution_option.selected = _current_resolution
	quality_option.selected    = _current_quality
	language_option.selected   = _current_language

	_update_color_selection()

func _on_music_slider_changed(value: float):
	_current_music_volume = value
	music_value.text = str(int(value * 100)) + "%"
	_has_changes = true

	var tween = create_tween()
	tween.tween_property(music_value, "modulate", Color(0, 1, 1, 1), 0.1)
	tween.tween_property(music_value, "modulate", Color(1, 1, 1, 1), 0.2)

	var b := AudioServer.get_bus_index("Music")
	if b >= 0:
		AudioServer.set_bus_volume_db(b, _linear_to_db(value))
	else:
		AudioServer.set_bus_volume_db(0, _linear_to_db(value))
	print("Music volume changed: ", value)

func _on_sfx_slider_changed(value: float):
	_current_sfx_volume = value
	sfx_value.text = str(int(value * 100)) + "%"
	_has_changes = true

	var tween = create_tween()
	tween.tween_property(sfx_value, "modulate", Color(0, 1, 1, 1), 0.1)
	tween.tween_property(sfx_value, "modulate", Color(1, 1, 1, 1), 0.2)

	var sb := AudioServer.get_bus_index("SFX")
	if sb >= 0:
		AudioServer.set_bus_volume_db(sb, _linear_to_db(value))
	print("SFX volume changed: ", value)

func _on_resolution_changed(index: int):
	_current_resolution = index
	_has_changes = true

	resolution_option.modulate = Color(0, 1, 1, 1)
	var tween = create_tween()
	tween.tween_property(resolution_option, "modulate", Color(1, 1, 1, 1), 0.3)

	_apply_resolution(index)
	print("Resolution changed: ", index)

func _on_quality_changed(index: int):
	_current_quality = index
	_has_changes = true

	quality_option.modulate = Color(0, 1, 1, 1)
	var tween = create_tween()
	tween.tween_property(quality_option, "modulate", Color(1, 1, 1, 1), 0.3)

	_apply_quality(index)
	print("Quality changed: ", index)

func _on_language_changed(index: int):
	_current_language = index
	_has_changes = true

	language_option.modulate = Color(0, 1, 1, 1)
	var tween = create_tween()
	tween.tween_property(language_option, "modulate", Color(1, 1, 1, 1), 0.3)

	_apply_language(index)
	print("Language changed: ", index)

func _on_color_selected(color: String):
	_current_color = color
	_has_changes = true
	_update_color_selection()
	_apply_accent_color(color)
	print("Accent color changed: ", color)

func _update_color_selection():
	var color_buttons: Dictionary = {
		"cyan":   color_cyan,
		"green":  color_green,
		"orange": color_orange,
		"purple": color_purple,
		"yellow": color_yellow
	}

	for key in color_buttons:
		var btn: Button = color_buttons[key]
		btn.scale = Vector2(1, 1)
		btn.modulate = Color(1, 1, 1, 0.7) if key != _current_color else Color(1, 1, 1, 1)

	if color_buttons.has(_current_color):
		var selected_btn: Button = color_buttons[_current_color]
		selected_btn.modulate = Color(1, 1, 1, 1)

		var tween = create_tween()
		tween.set_ease(Tween.EASE_OUT)
		tween.set_trans(Tween.TRANS_ELASTIC)
		tween.tween_property(selected_btn, "scale", Vector2(1.15, 1.15), 0.2)
		tween.tween_property(selected_btn, "scale", Vector2(1.0, 1.0), 0.3)

	current_color_label.text = "Current: " + _current_color.capitalize()

	var color_map: Dictionary = {
		"cyan":   Color(0, 0.9, 1, 1),
		"green":  Color(0, 1, 0.5, 1),
		"orange": Color(1, 0.6, 0, 1),
		"purple": Color(0.8, 0.2, 1, 1),
		"yellow": Color(1, 0.9, 0, 1)
	}
	if color_map.has(_current_color):
		current_color_label.add_theme_color_override("font_color", color_map[_current_color])

func _apply_resolution(index: int):
	if index < 4 and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	match index:
		0: DisplayServer.window_set_size(Vector2i(1280, 720))
		1: DisplayServer.window_set_size(Vector2i(1920, 1080))
		2: DisplayServer.window_set_size(Vector2i(2560, 1440))
		3: DisplayServer.window_set_size(Vector2i(3840, 2160))
		4: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _apply_quality(index: int):
	match index:
		0: Engine.max_fps = 30
		1: Engine.max_fps = 60
		2: Engine.max_fps = 0  # CORRECTION 3 : 0 = illimité, pas 120 pour le mode High

func _apply_language(index: int):
	var locale: String = "en" if index == 0 else "fr"
	TranslationServer.set_locale(locale)

	# CORRECTION 4 : vérifier que TranslationManager existe avant de l'appeler
	if Engine.has_singleton("TranslationManager"):
		TranslationManager.set_language(locale)

func _apply_accent_color(color: String):
	if not Engine.has_singleton("SettingsManager"):
		return
	SettingsManager.set_setting("ui", "accent_color", color)
	SettingsManager.apply_ui_color(color)

func _on_back_pressed():
	# CORRECTION 5 : is_instance_valid() sur un autoload est inutile, utiliser has_singleton
	if Engine.has_singleton("GameAudio"):
		GameAudio.play_ui_click()
	if _has_changes:
		_show_unsaved_changes_dialog()
	else:
		_go_back()

func _on_save_pressed():
	if Engine.has_singleton("GameAudio"):
		GameAudio.play_ui_click()
	_save_all_settings()

	save_btn.text = "✓ SAVED!"
	var tween = create_tween()
	tween.tween_property(save_btn, "modulate", Color(0, 1, 0, 1), 0.2)
	tween.tween_property(save_btn, "modulate", Color(1, 1, 1, 1), 0.3)
	tween.tween_callback(func(): save_btn.text = "💾 SAVE")

	_has_changes = false

func _save_all_settings():
	if not Engine.has_singleton("SettingsManager"):
		print("Settings: SettingsManager not found, cannot save.")
		return

	SettingsManager.set_setting("audio",    "music_volume",  _current_music_volume)
	SettingsManager.set_setting("audio",    "sfx_volume",    _current_sfx_volume)
	SettingsManager.set_setting("graphics", "resolution",    _current_resolution)
	SettingsManager.set_setting("graphics", "quality",       _current_quality)
	SettingsManager.set_setting("game",     "language",      _current_language)
	SettingsManager.set_setting("ui",       "accent_color",  _current_color)

	print("Settings: All settings saved!")

func _show_unsaved_changes_dialog():
	var dialog := ConfirmationDialog.new()
	dialog.title             = "Unsaved Changes"
	dialog.dialog_text       = "You have unsaved changes. Save before leaving?"
	dialog.ok_button_text    = "Save & Exit"
	dialog.cancel_button_text = "Discard"

	add_child(dialog)
	dialog.popup_centered()

	dialog.confirmed.connect(func():
		_save_all_settings()
		_go_back()
	)
	dialog.canceled.connect(func():
		_go_back()
	)

func _go_back():
	var tween = create_tween()
	tween.set_ease(Tween.EASE_IN)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_root_container, "modulate", Color(0, 0, 0, 0), 0.2)
	tween.tween_callback(func(): get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn"))

# CORRECTION 6 : renommée avec underscore pour éviter le conflit avec la méthode built-in
func _linear_to_db(linear: float) -> float:
	if linear <= 0.0:
		return -80.0
	return 20.0 * log(linear) / log(10.0)
