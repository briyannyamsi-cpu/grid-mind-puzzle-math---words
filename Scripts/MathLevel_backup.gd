extends Control

const CELL_SCENE := preload("res://Scenes/DropZone.tscn")
const SUGGESTION_SCENE := preload("res://Scenes/DraggableNumber.tscn")
const WIN_POPUP := preload("res://Scenes/WinPopup.tscn")

@onready var grid_container: GridContainer = $MarginContainer/VerticalLayout/PuzzleArea/CenterContainer/GridContainer
@onready var suggestions_container: GridContainer = $MarginContainer/VerticalLayout/PalettePanel/CenterContainer/SuggestionsGrid
@onready var mistakes_label: Label = $MarginContainer/VerticalLayout/TopBar/MistakesLabel
@onready var timer_label: Label = $MarginContainer/VerticalLayout/TopBar/TimerLabel
@onready var score_label: Label = $MarginContainer/VerticalLayout/TopBar/ScoreLabel
@onready var menu_btn: Button = $MarginContainer/VerticalLayout/TopBar/BtnMenu

# Vérification des singletons (assure-toi qu'ils sont dans Autoload)
@onready var session = GameSession
@onready var ads = AdsManager

var generator = null
var _level_won: bool = false
var _game_over: bool = false

var _revive_used: bool = false

var _style_fixed: StyleBoxFlat
var _style_hole: StyleBoxFlat
var _style_chip: StyleBoxFlat
var _label_dark: LabelSettings

func _ready() -> void:
	_build_styles()
	
	# Récupérer la configuration de difficulté
	var diff_config = SettingsManager.get_difficulty_config()
	var grid_size = diff_config.get("math_grid_size", 5)
	var max_number = diff_config.get("math_max_number", 12)
	var operations = diff_config.get("math_operations", ["multiply"])
	
	# Instanciation du générateur C# avec la difficulté
	if ClassDB.class_exists("MathGenerator"):
		generator = ClassDB.instantiate("MathGenerator")
		# Utiliser la taille de grille selon la difficulté
		generator.Initialize(grid_size, max_number)
		# Configurer les opérations selon la difficulté
		if generator.has_method("SetOperations"):
			generator.SetOperations(operations)
	else:
		push_error("MathGenerator C# class not found. Please build the C# project in Godot (Project > Tools > C# > Build).")

	if menu_btn:
		menu_btn.pressed.connect(_go_to_menu)

	if session:
		session.LivesChanged.connect(_on_lives_changed)
		session.TimeChanged.connect(_on_time_changed)
		session.RunEnded.connect(_on_run_ended)

	_refresh_score_label()
	start_game()

func _build_styles() -> void:
	# 1. Style pour les cases fixes (Chiffres/Opérateurs de départ) - Bleu sombre arrondi
	_style_fixed = StyleBoxFlat.new()
	_style_fixed.bg_color = Color(0.05, 0.1, 0.2, 0.8)  # Fond sombre translucide
	_style_fixed.set_border_width_all(2)
	_style_fixed.border_color = Color(0.0, 0.9, 1.0, 1.0)  # Cyan Néon vif
	_style_fixed.set_corner_radius_all(10)  # ARRONDISSAGE ICI
	_style_fixed.shadow_color = Color(0.0, 0.8, 1.0, 0.3)
	_style_fixed.shadow_size = 4

	# 2. Style pour les trous '?' (Slots holographiques) - Bordure cyan fine arrondie
	_style_hole = StyleBoxFlat.new()
	_style_hole.bg_color = Color(0.0, 0.05, 0.1, 0.4)  # Plus sombre
	_style_hole.set_border_width_all(1)
	_style_hole.border_color = Color(0.0, 0.6, 0.8, 0.6)  # Cyan adouci
	_style_hole.set_corner_radius_all(10)  # ARRONDISSAGE ICI
	_style_hole.border_blend = true  # Effet de fondu holographique

	# 3. Style pour les chips draggable (Suggestions) - 'Bulle d'énergie' arrondie
	_style_chip = StyleBoxFlat.new()
	_style_chip.bg_color = Color(0.0, 0.6, 1.0, 0.9)  # Bleu cyan plein
	_style_chip.set_border_width_all(2)
	_style_chip.border_color = Color(0.6, 1.0, 1.0, 1.0)  # Bordure presque blanche
	_style_chip.set_corner_radius_all(12)  # ARRONDISSAGE PLUS FORT pour un look 'chip'
	_style_chip.shadow_color = Color(0.0, 1.0, 1.0, 0.5)
	_style_chip.shadow_size = 6

	_label_dark = LabelSettings.new()
	_label_dark.font_color = Color(0.8, 1.0, 1.0, 1.0)
	_label_dark.outline_size = 2
	_label_dark.outline_color = Color(0.0, 0.4, 0.6, 0.8)

func start_game() -> void:
	_level_won = false
	_game_over = false
	_revive_used = false
	
	if session and not session.IsRunning:
		session.StartRun(180, 3, 3)

	if not generator:
		push_error("MathGenerator not initialized!")
		return
		
	if not session:
		push_error("GameSession not available!")
		return
		
	var target_eq: int = session.GetMathTargetEquations()
	var max_val: int = session.GetMathMaxValue()
	var holes_count: int = session.GetMathHoles()

	generator.GenerateAdvancedPuzzle(target_eq, max_val)
	var holes: Array = generator.ExtractPuzzlePieces(holes_count)
	display_grid()
	display_suggestions(holes)

func display_grid() -> void:
	if not grid_container: return
	for n in grid_container.get_children():
		n.queue_free()

	var grid_data = generator.GetGridData()
	var equations = _get_equations_from_generator()
	grid_container.columns = 11
	
	var hole_index = 0

	for y in range(11):
		var row: Array = grid_data[y]
		for x in range(11):
			var val: Variant = row[x]
			if str(val) == "":
				var spacer = Control.new()
				spacer.custom_minimum_size = Vector2(44, 44)
				grid_container.add_child(spacer)
			else:
				var cell = CELL_SCENE.instantiate()
				cell.custom_minimum_size = Vector2(44, 44)
				grid_container.add_child(cell)
				cell.grid_x = x
				cell.grid_y = y
				
				var lbl: Label = cell.get_node("TextLabel")
				if val == "HOLE":
					# Afficher l'équation complète
					var equation_text = ""
					if hole_index < equations.size():
						equation_text = equations[hole_index]
						hole_index += 1
					
					lbl.text = equation_text
					# Adapter la taille de police selon la longueur
					if equation_text.length() > 10:
						lbl.add_theme_font_size_override("font_size", 10)
					elif equation_text.length() > 7:
						lbl.add_theme_font_size_override("font_size", 12)
					else:
						lbl.add_theme_font_size_override("font_size", 14)
					
					cell.is_fixed = false
					cell.add_theme_stylebox_override("panel", _style_hole)
				else:
					lbl.text = str(val)
					cell.is_fixed = true
					cell.add_theme_stylebox_override("panel", _style_fixed)

# Fonction pour récupérer et formater les équations du générateur
func _get_equations_from_generator() -> Array:
	var equations = []
	
	if not generator:
		return equations
	
	# Essayer de récupérer les équations depuis le générateur
	var grid_data = generator.GetGridData()
	
	# Parcourir la grille pour trouver les trous et construire les équations
	for y in range(11):
		for x in range(11):
			var val = grid_data[y][x]
			if val == "HOLE":
				# Chercher les valeurs autour pour construire l'équation
				var equation = _build_equation_for_cell(grid_data, x, y)
				equations.append(equation)
	
	return equations

# Construit une équation complète pour une cellule trou
func _build_equation_for_cell(grid_data, x: int, y: int) -> String:
	# Déterminer l'opération selon les voisins
		var left = grid_data[y][x - 1] if x > 0 else ""
	var right = grid_data[y][x + 1] if x < 10 else ""
	var up = grid_data[y - 1][x] if y > 0 else ""
	var down = grid_data[y + 1][x] if y < 10 else ""
	
	# Multiplication horizontale: _ × b = c ou a × _ = c
	if left != "" and left != "HOLE" and right != "" and right != "HOLE":
		var a = int(left)
		var result = int(right)
		if result % a == 0:
			var b = result / a
			return "_ × %d = %d" % [b, result]
	
	# Multiplication verticale
	if up != "" and up != "HOLE" and down != "" and down != "HOLE":
		var a = int(up)
		var result = int(down)
		if result % a == 0:
			var b = result / a
			return "%d\n× _\n= %d" % [a, result]
	
	# Par défaut, chercher toute valeur numérique pour construire une équation
	var neighbor_val = 0
	if left != "" and left != "HOLE":
		neighbor_val = int(left)
	elif right != "" and right != "HOLE":
		neighbor_val = int(right)
	elif up != "" and up != "HOLE":
		neighbor_val = int(up)
	elif down != "" and down != "HOLE":
		neighbor_val = int(down)
	
	if neighbor_val > 0:
		# Créer une équation simple
		return "_ × %d" % neighbor_val
	
	return "?"

func display_suggestions(holes: Array) -> void:
	if not suggestions_container: return
	for c in suggestions_container.get_children():
		c.queue_free()
	for piece in holes:
		var chip = SUGGESTION_SCENE.instantiate()
		chip.text = str(piece)
		chip.custom_minimum_size = Vector2(52, 52)
		chip.add_theme_stylebox_override("normal", _style_chip)
		chip.label_settings = _label_dark
		suggestions_container.add_child(chip)

func consume_suggestion(val: String) -> void:
	for c in suggestions_container.get_children():
		if c is Label and c.text == val:
			c.queue_free()
			return

var _combo_count: int = 0
var _last_correct_time: float = 0.0

func add_score(amount: int) -> void:
	var current_time = Time.get_ticks_msec() / 1000.0
	if current_time - _last_correct_time < 2.0:
		_combo_count += 1
	else:
		_combo_count = 1
	
	_last_correct_time = current_time
	
	var combo_bonus = min(_combo_count - 1, 5) * 5
	var total_gain = amount + combo_bonus
	
	ScoreManager.AddMathPoints(total_gain)
	_refresh_score_label()
	
	var pulse_tween = create_tween()
	pulse_tween.tween_property(score_label, "scale", Vector2(1.2, 1.2), 0.1)
	pulse_tween.tween_property(score_label, "scale", Vector2(1.0, 1.0), 0.1)
	
	if _combo_count > 1:
		_show_combo_feedback(total_gain)

func _show_combo_feedback(points: int) -> void:
	var combo_lbl = Label.new()
	combo_lbl.text = "COMBO x%d (+%d)" % [_combo_count, points]
	combo_lbl.label_settings = _label_dark
	add_child(combo_lbl)
	combo_lbl.position = get_global_mouse_position() + Vector2(20, -20)
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(combo_lbl, "position:y", combo_lbl.position.y - 100, 0.8)
	tween.tween_property(combo_lbl, "modulate:a", 0.0, 0.8)
	tween.finished.connect(combo_lbl.queue_free)

func take_damage() -> void:
	if _level_won or _game_over:
		return
	session.OnWrong()

func check_victory() -> void:
	if _level_won or _game_over:
		return
	for cell in grid_container.get_children():
		if cell is Panel and not cell.is_fixed:
			var tl: Label = cell.get_node_or_null("TextLabel")
			if tl and (str(tl.text) == "?" or str(tl.text) == ""):
				return
	_win_level()

func _win_level() -> void:
	if _level_won:
		return
	_level_won = true
	session.StopRun()
	session.OnPuzzleWon()
	var bonus: int = 50 + int(session.TimeLeftSeconds) * 2
	ScoreManager.AddMathPoints(bonus)
	_refresh_score_label()

	var popup = WIN_POPUP.instantiate()
	add_child(popup)
	popup.setup(bonus, ScoreManager.GetTotalScore())
	popup.menu_pressed.connect(_go_to_menu)
	popup.next_level_pressed.connect(_on_next_level)

func _on_next_level() -> void:
	start_game()

func _on_run_ended(reason: String) -> void:
	if _level_won or _game_over:
		return

	if not _revive_used and ads and ads.CanShowRewarded:
		_revive_used = true
		ads.ShowRewarded("revive")
		var ad_result = await ads.rewarded_result
		var rewarded: bool = ad_result[0]
		if rewarded:
			if reason == "no_lives":
				session.AddLife(1)
			session.AddTime(30)
			session.ResumeRun()
			_game_over = false
			return

	_game_over = true
	await get_tree().create_timer(0.4).timeout
	_go_to_menu()

func _on_lives_changed(lives: int, max_lives: int) -> void:
	if mistakes_label:
		mistakes_label.text = "MISTAKES: %d/%d" % [max_lives - lives, max_lives]

func _on_time_changed(time_left_seconds: int, _duration: int) -> void:
	if timer_label:
		timer_label.text = "▶ %02d:%02d" % [int(time_left_seconds / 60), time_left_seconds % 60]

func _refresh_score_label() -> void:
	if score_label:
		score_label.text = "SCORE: " + str(ScoreManager.GetTotalScore()).pad_zeros(4)

func _go_to_menu() -> void:
	if session: session.StopRun()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
