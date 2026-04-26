extends CanvasLayer

@onready var btn_maths: Button = $ModeRow/MathColumn/MathBtn
@onready var btn_words: Button = $ModeRow/WordColumn/WordBtn
@onready var btn_leaderboard: Button = $SystemRow/LeaderboardBtn
@onready var btn_settings: Button = $SystemRow/SettingsBtn
@onready var btn_exit: Button = $SystemRow/ExitBtn

func _ready() -> void:
	if is_instance_valid(GameAudio):
		GameAudio.play_bgm_menu()
	if OS.get_name() == "Android" and btn_exit:
		btn_exit.visible = false
	
	# Connecter tous les boutons avec vérification de sécurité
	if btn_maths:
		btn_maths.pressed.connect(_on_maths_pressed)
	if btn_words:
		btn_words.pressed.connect(_on_words_pressed)
	if btn_leaderboard:
		btn_leaderboard.pressed.connect(_on_leaderboard_pressed)
	if btn_settings:
		btn_settings.pressed.connect(_on_settings_pressed)
	if btn_exit:
		btn_exit.pressed.connect(_on_exit_pressed)

func _tap() -> void:
	if is_instance_valid(GameAudio):
		GameAudio.play_ui_click()

func _start_session() -> void:
	var cfg := SettingsManager.get_difficulty_config()
	var time_limit: int = int(cfg.get("time_limit", 180))
	var diff: int = SettingsManager.get_difficulty()
	if GameSession:
		GameSession.call("StartRun", time_limit, 3, 3, int(GameSession.call("GetProgression")), diff)

func _on_maths_pressed() -> void:
	_tap()
	_start_session()
	get_tree().change_scene_to_file("res://Scenes/MathLevel.tscn")

func _on_words_pressed() -> void:
	_tap()
	_start_session()
	get_tree().change_scene_to_file("res://Scenes/WordLevel.tscn")

func _on_leaderboard_pressed() -> void:
	_tap()
	get_tree().change_scene_to_file("res://Scenes/Leaderboard.tscn")

func _on_settings_pressed() -> void:
	_tap()
	get_tree().change_scene_to_file("res://Scenes/Settings.tscn")

func _on_exit_pressed() -> void:
	_tap()
	get_tree().quit()
