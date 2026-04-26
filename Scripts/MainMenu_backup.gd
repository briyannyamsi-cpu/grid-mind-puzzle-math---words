extends CanvasLayer

@onready var btn_maths: Button = $MarginContainer/MainLayout/ButtonsLayout/MathBtn
@onready var btn_words: Button = $MarginContainer/MainLayout/ButtonsLayout/WordBtn
@onready var btn_leaderboard: Button = $MarginContainer/MainLayout/BottomBar/LeaderboardBtn
@onready var btn_settings: Button = $MarginContainer/MainLayout/BottomBar/SettingsBtn
@onready var btn_exit: Button = $MarginContainer/MainLayout/BottomBar/ExitBtn

func _ready():
	print("MainMenu _ready()")
	
	if btn_maths:
		btn_maths.pressed.connect(_on_maths_pressed)
	else:
		push_error("MathBtn not found")
		
	if btn_words:
		btn_words.pressed.connect(_on_words_pressed)
	else:
		push_error("WordBtn not found")
		
	if btn_leaderboard:
		btn_leaderboard.pressed.connect(_on_leaderboard_pressed)
	else:
		push_error("LeaderboardBtn not found")
		
	if btn_settings:
		btn_settings.pressed.connect(_on_settings_pressed)
	else:
		push_error("SettingsBtn not found")
		
	if btn_exit:
		btn_exit.pressed.connect(_on_exit_pressed)
	else:
		push_error("ExitBtn not found")

func _on_maths_pressed():
	print("Loading MathLevel...")
	get_tree().change_scene_to_file("res://Scenes/MathLevel.tscn")

func _on_words_pressed():
	print("Loading WordLevel...")
	get_tree().change_scene_to_file("res://Scenes/WordLevel.tscn")

func _on_leaderboard_pressed():
	print("Loading Leaderboard...")
	get_tree().change_scene_to_file("res://Scenes/Leaderboard.tscn")

func _on_settings_pressed():
	print("Loading Settings...")
	get_tree().change_scene_to_file("res://Scenes/Settings.tscn")

func _on_exit_pressed():
	print("Exiting game...")
	get_tree().quit()
