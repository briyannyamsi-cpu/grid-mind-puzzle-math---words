extends Control

signal back_to_menu()

# UI References - seront liées dans la scène
@onready var tab_container: TabContainer
@onready var math_container: VBoxContainer
@onready var word_container: VBoxContainer
@onready var total_container: VBoxContainer
@onready var back_button: Button

# Service
var leaderboard_service = null
var current_tab: int = 0

const ENTRY_SCENE := preload("res://Scenes/LeaderboardEntry.tscn")

# Types de scores
enum ScoreType { MATH = 0, WORD = 1, TOTAL = 2 }

func _ready() -> void:
	# CORRECTION 1 : LeaderboardService.Instance n'est pas du GDScript valide
	# On passe par Engine.get_singleton() si c'est un autoload, sinon on le trouve dans la scène
	if Engine.has_singleton("LeaderboardService"):
		leaderboard_service = Engine.get_singleton("LeaderboardService")

	# CORRECTION 2 : @onready non initialisés — les nœuds doivent être assignés manuellement
	# car les @onready sans chemin ne font rien en GDScript 4
	if has_node("TabContainer"):
		tab_container = $TabContainer
		tab_container.tab_changed.connect(_on_tab_changed)

	_update_container_refs()

	if has_node("BackButton"):
		back_button = $BackButton
		back_button.pressed.connect(_on_back_pressed)

	refresh_all_leaderboards()


func _update_container_refs() -> void:
	if not tab_container:
		return
	math_container  = tab_container.get_node_or_null("MathTab/ScrollContainer/VBoxContainer")
	word_container  = tab_container.get_node_or_null("WordTab/ScrollContainer/VBoxContainer")
	total_container = tab_container.get_node_or_null("TotalTab/ScrollContainer/VBoxContainer")


func refresh_all_leaderboards() -> void:
	_refresh_tab(ScoreType.MATH,  math_container)
	_refresh_tab(ScoreType.WORD,  word_container)
	_refresh_tab(ScoreType.TOTAL, total_container)


func _on_tab_changed(tab: int) -> void:
	current_tab = tab


func _refresh_tab(type: ScoreType, container: VBoxContainer) -> void:
	if not container:
		return

	for child in container.get_children():
		child.queue_free()

	var scores: Array = _get_local_scores(type)

	if scores.size() == 0:
		var empty_label := Label.new()
		empty_label.text = "🎮 Jouez pour enregistrer votre premier score !"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.add_theme_font_size_override("font_size", 20)
		container.add_child(empty_label)
		return

	container.add_child(_create_header_row())

	for i in range(scores.size()):
		var entry: Dictionary = scores[i]
		var entry_node: Control = ENTRY_SCENE.instantiate()
		var is_top3 := i < 3
		entry_node.setup(i + 1, entry.get("player_name", "???"), entry.get("score", 0), is_top3)
		if is_top3:
			entry_node.modulate = _get_medal_color(i)
		container.add_child(entry_node)
		_animate_entry(entry_node, i * 0.05)


func _create_header_row() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 40

	var rank_lbl := Label.new()
	rank_lbl.text = "RANK"
	rank_lbl.custom_minimum_size.x = 60
	rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var name_lbl := Label.new()
	name_lbl.text = "PLAYER"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var score_lbl := Label.new()
	score_lbl.text = "SCORE"
	score_lbl.custom_minimum_size.x = 100
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	header.add_child(rank_lbl)
	header.add_child(name_lbl)
	header.add_child(score_lbl)
	return header


func _get_medal_color(index: int) -> Color:
	match index:
		0: return Color.GOLD
		1: return Color.SILVER
		2: return Color(0.8, 0.5, 0.2)
	return Color.WHITE


func _get_local_scores(type: ScoreType) -> Array:
	if not leaderboard_service:
		return []
	var result = leaderboard_service.call("GetTopScoresLocal", int(type), 10)
	if result is Array:
		return result
	return []


func _animate_entry(entry: Control, delay: float) -> void:
	entry.modulate.a = 0.0
	# CORRECTION 3 : entry.position.y += 20 puis -= 20 cause un décalage cumulatif
	# On sauvegarde la position originale et on anime depuis un offset fixe
	var origin_y: float = entry.position.y
	entry.position.y = origin_y + 20.0

	var tween := create_tween()
	tween.set_delay(delay)
	tween.set_parallel(true)
	tween.tween_property(entry, "modulate:a", 1.0, 0.3)
	tween.tween_property(entry, "position:y", origin_y, 0.3)


func submit_score(player_name: String, score: int, type: ScoreType) -> void:
	if not leaderboard_service:
		return
	# CORRECTION 4 : vérifier SettingsManager avant de l'appeler
	var difficulty: int = 0
	if Engine.has_singleton("SettingsManager"):
		difficulty = Engine.get_singleton("SettingsManager").get_difficulty()
	leaderboard_service.call("SubmitScoreLocal", _sanitize_name(player_name), score, int(type), difficulty)


func _sanitize_name(name: String) -> String:
	name = name.strip_edges()
	if name.length() == 0:
		return "Anonymous"
	if name.length() > 20:
		name = name.substr(0, 20)
	return name


func _on_back_pressed() -> void:
	back_to_menu.emit()
