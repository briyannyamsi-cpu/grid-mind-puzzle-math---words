extends Control

const MAIN_MENU := "res://Scenes/MainMenu.tscn"

# TopBar references
@onready var back_btn: Button = $MarginContainer/MainLayout/TopBar/BackBtn
@onready var title_label: Label = $MarginContainer/MainLayout/TopBar/Title

# Ranking list
@onready var ranking_list: VBoxContainer = $MarginContainer/MainLayout/ScrollContainer/RankingList

# My Ranking panel
@onready var my_name_label: Label = $MarginContainer/MainLayout/MyRankingPanel/MyRankingLayout/MyNameLabel
@onready var my_score_label: Label = $MarginContainer/MainLayout/MyRankingPanel/MyRankingLayout/MyScoreLabel
@onready var my_level_label: Label = $MarginContainer/MainLayout/MyRankingPanel/MyRankingLayout/MyLevelLabel
@onready var my_rank_label: Label = $MarginContainer/MainLayout/MyRankingPanel/MyRankingLayout/MyRankLabel

# Bottom button
@onready var back_to_menu_btn: Button = $MarginContainer/MainLayout/BackToMenuBtn

# Badge colors
const COLOR_GOLD := Color(1, 0.8, 0, 1)
const COLOR_SILVER := Color(0, 0.9, 1, 1)
const COLOR_BRONZE := Color(0.8, 0.5, 0.3, 1)
const COLOR_DISABLED := Color(0.3, 0.5, 0.6, 0.5)
const COLOR_CYAN := Color(0, 0.9, 1, 1)

# Badge styles
var _style_badge_gold: StyleBoxFlat
var _style_badge_silver: StyleBoxFlat
var _style_badge_bronze: StyleBoxFlat
var _style_badge_disabled: StyleBoxFlat

func _ready() -> void:
	_build_badge_styles()
	_connect_signals()
	_load_rankings()
	_update_my_ranking()

func _build_badge_styles() -> void:
	# Gold badge (Rank 1)
	_style_badge_gold = StyleBoxFlat.new()
	_style_badge_gold.bg_color = COLOR_GOLD
	_style_badge_gold.set_corner_radius_all(20)
	_style_badge_gold.shadow_color = Color(1, 0.6, 0, 0.8)
	_style_badge_gold.shadow_size = 8
	
	# Silver badge (Rank 2)
	_style_badge_silver = StyleBoxFlat.new()
	_style_badge_silver.bg_color = COLOR_SILVER
	_style_badge_silver.set_corner_radius_all(20)
	_style_badge_silver.shadow_color = Color(0, 0.7, 0.9, 0.8)
	_style_badge_silver.shadow_size = 6
	
	# Bronze badge (Rank 3)
	_style_badge_bronze = StyleBoxFlat.new()
	_style_badge_bronze.bg_color = COLOR_BRONZE
	_style_badge_bronze.set_corner_radius_all(20)
	_style_badge_bronze.shadow_color = Color(0.7, 0.4, 0.2, 0.6)
	_style_badge_bronze.shadow_size = 5
	
	# Disabled badge (Rank 4+)
	_style_badge_disabled = StyleBoxFlat.new()
	_style_badge_disabled.bg_color = COLOR_DISABLED
	_style_badge_disabled.set_corner_radius_all(20)
	_style_badge_disabled.border_width_left = 2
	_style_badge_disabled.border_color = COLOR_CYAN

func _connect_signals() -> void:
	back_btn.pressed.connect(_on_back_pressed)
	back_to_menu_btn.pressed.connect(_on_back_pressed)

func _load_rankings() -> void:
	for child in ranking_list.get_children():
		child.queue_free()
	
	# Mock data - replace with actual leaderboard data
	var rankings := [
		{"rank": 1, "name": "CYBERMINDRX", "score": 120500, "level": 119},
		{"rank": 2, "name": "NEONPUZZLER", "score": 105200, "level": 110},
		{"rank": 3, "name": "ASTROLOGIC", "score": 98750, "level": 105},
		{"rank": 4, "name": "MYALURIC", "score": 98750, "level": 105},
		{"rank": 5, "name": "OMEES", "score": 98750, "level": 105},
		{"rank": 6, "name": "NATSOMIND", "score": 98750, "level": 105},
		{"rank": 9, "name": "MYALURIC", "score": 98750, "level": 105},
		{"rank": 10, "name": "ABCLACFIT'S", "score": 98750, "level": 105},
	]
	
	for data in rankings:
		_create_ranking_entry(data["rank"], data["name"], data["score"], data["level"])

func _create_ranking_entry(rank: int, player_name: String, score: int, level: int) -> void:
	var entry = HBoxContainer.new()
	entry.custom_minimum_size = Vector2(0, 50)
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	# Panel background
	var panel = Panel.new()
	panel.layout_mode = 1
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	if rank == 1:
		panel.add_theme_stylebox_override("panel", _create_entry_style(Color(1, 0.8, 0, 0.15), Color(1, 0.7, 0, 0.8)))
	elif rank == 2:
		panel.add_theme_stylebox_override("panel", _create_entry_style(Color(0, 0.7, 0.9, 0.15), COLOR_SILVER))
	elif rank == 3:
		panel.add_theme_stylebox_override("panel", _create_entry_style(Color(0.8, 0.5, 0.3, 0.15), COLOR_BRONZE))
	else:
		panel.add_theme_stylebox_override("panel", _create_entry_style(Color(0.05, 0.1, 0.2, 0.6), Color(0, 0.7, 0.9, 0.5)))
	
	entry.add_child(panel)
	
	# Entry layout
	var layout = HBoxContainer.new()
	layout.layout_mode = 1
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 10
	layout.offset_right = -10
	layout.add_theme_constant_override("separation", 15)
	panel.add_child(layout)
	
	# Badge (heart shape using panel)
	var badge = Panel.new()
	badge.custom_minimum_size = Vector2(32, 32)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", _get_badge_style(rank))
	layout.add_child(badge)
	
	# Rank label
	var rank_label = Label.new()
	rank_label.custom_minimum_size = Vector2(50, 0)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_label.theme_override_font_sizes/font_size = 18
	rank_label.text = str(rank)
	
	if rank == 1:
		rank_label.add_theme_color_override("font_color", COLOR_GOLD)
	elif rank == 2:
		rank_label.add_theme_color_override("font_color", COLOR_SILVER)
	elif rank == 3:
		rank_label.add_theme_color_override("font_color", COLOR_BRONZE)
	else:
		rank_label.add_theme_color_override("font_color", COLOR_CYAN)
	
	layout.add_child(rank_label)
	
	# Name label
	var name_label = Label.new()
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.theme_override_font_sizes/font_size = 16
	name_label.text = player_name.to_upper()
	
	if rank == 1:
		name_label.add_theme_color_override("font_color", Color(1, 0.9, 0.7, 1))
	elif rank <= 3:
		name_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1, 1))
	else:
		name_label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9, 1))
	
	layout.add_child(name_label)
	
	# Score label
	var score_label = Label.new()
	score_label.custom_minimum_size = Vector2(100, 0)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.theme_override_font_sizes/font_size = 18
	score_label.text = str(score).pad_zeros(6)
	score_label.add_theme_color_override("font_color", Color(0, 1, 0.8, 1))
	layout.add_child(score_label)
	
	# Level label
	var level_label = Label.new()
	level_label.custom_minimum_size = Vector2(50, 0)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.theme_override_font_sizes/font_size = 16
	level_label.text = str(level)
	level_label.add_theme_color_override("font_color", Color(0.8, 0.9, 1, 1))
	layout.add_child(level_label)
	
	ranking_list.add_child(entry)

func _create_entry_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = border_color
	style.set_corner_radius_all(8)
	return style

func _get_badge_style(rank: int) -> StyleBoxFlat:
	match rank:
		1: return _style_badge_gold
		2: return _style_badge_silver
		3: return _style_badge_bronze
		_: return _style_badge_disabled

func _update_my_ranking() -> void:
	var prof: Dictionary = ProfileManager.get_current_profile()
	var my_name: String = str(prof.get("name", "Player")) if prof else "Player"
	var my_score: int = int(ScoreManager.call("GetTotalScore"))
	var my_level: int = int(GameSession.call("GetProgression")) + 1 if GameSession else 1
	my_name_label.text = my_name
	my_score_label.text = str(my_score).pad_zeros(6)
	my_level_label.text = str(my_level)

func _on_back_pressed() -> void:
	if is_instance_valid(GameAudio):
		GameAudio.play_ui_click()
	get_tree().change_scene_to_file(MAIN_MENU)
