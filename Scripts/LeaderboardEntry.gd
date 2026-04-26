extends Panel

@onready var rank_label: Label = $HBoxContainer/RankLabel
@onready var player_label: Label = $HBoxContainer/PlayerLabel
@onready var score_label: Label = $HBoxContainer/ScoreLabel

var player_name: String = ""
var is_gold: bool = false

func setup(rank: int, name: String, score: int, gold: bool = false) -> void:
	player_name = name
	is_gold = gold
	
	rank_label.text = "#%d" % rank
	player_label.text = name
	score_label.text = str(score)
	
	# Appliquer le style doré pour le #1
	if gold:
		_apply_gold_style()
	else:
		_apply_normal_style()

func _apply_normal_style() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.2, 0.4, 0.8)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.0, 0.8, 1.0, 1.0)
	style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel", style)

func _apply_gold_style() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.15, 0.05, 0.9)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.8, 0.0, 1.0)
	style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel", style)
	
	# Texte doré pour le #1
	rank_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.0))
	player_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
	score_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.0))

func get_player_name() -> String:
	return player_name

func highlight() -> void:
	# Animation de highlight
	var tween = create_tween()
	tween.set_looped(true)
	
	var original_color = modulate
	tween.tween_property(self, "modulate", Color(1.2, 1.2, 1.0), 0.5)
	tween.tween_property(self, "modulate", original_color, 0.5)
