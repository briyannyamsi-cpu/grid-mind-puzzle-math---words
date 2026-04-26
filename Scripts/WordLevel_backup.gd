extends Control

const MAIN_MENU := "res://Scenes/MainMenu.tscn"
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

enum WordMode { FILL_IN, SEARCH }

var _round_index: int = 0
var _strikes: int = 0
var _current: Dictionary = {}
var _rounds: Array[Dictionary] = []
var _category_name: String = "MOTS"
var _puzzle_completed := false
var _revive_used := false

# Mode de jeu
var _current_mode: WordMode = WordMode.FILL_IN
var _generator = null

# References UI communes
@onready var session = GameSession
@onready var ads = AdsManager
@onready var word_repo = WordRepository
@onready var mistakes_label: Label = $MarginContainer/MainVBox/TopBar/MistakesLabel
@onready var timer_label: Label = $MarginContainer/MainVBox/TopBar/TimerLabel
@onready var score_label: Label = $MarginContainer/MainVBox/TopBar/ScoreLabel
@onready var menu_btn: Button = $MarginContainer/MainVBox/TopBar/BtnMenu
@onready var mode_label: Label = $MarginContainer/MainVBox/ModeLabel

# Mode Fill-in references
@onready var fill_container: VBoxContainer = $MarginContainer/MainVBox/FillContainer
@onready var hint_label: Label = $MarginContainer/MainVBox/FillContainer/HintLabel
@onready var word_label: Label = $MarginContainer/MainVBox/FillContainer/WordLabel
@onready var fill_grid: GridContainer = $MarginContainer/MainVBox/FillContainer/FillGridPanel/CenterContainer/FillGrid
@onready var choices_row: HBoxContainer = $MarginContainer/MainVBox/FillContainer/ChoicesRow

# Mode Search references
@onready var search_container: VBoxContainer = $MarginContainer/MainVBox/SearchContainer
@onready var word_list_flow: FlowContainer = $MarginContainer/MainVBox/SearchContainer/WordListPanel/WordListFlow
@onready var search_grid: GridContainer = $MarginContainer/MainVBox/SearchContainer/SearchGridPanel/CenterContainer/SearchGrid
@onready var selection_line: Panel = $MarginContainer/MainVBox/SearchContainer/SearchGridPanel/SelectionLine

# Styles néon
var _style_fixed: StyleBoxFlat
var _style_hole: StyleBoxFlat
var _style_badge: StyleBoxFlat

# Swipe detection
var _is_dragging: bool = false
var _drag_start_cell: Vector2i = Vector2i(-1, -1)
var _drag_current_cell: Vector2i = Vector2i(-1, -1)
var _selected_cells: Array[Vector2i] = []
var _search_words: Array = []
var _found_words: Array[String] = []

# Couleurs néon pour les mots trouvés (style Word Search moderne)
const WORD_COLORS = [
	Color(1.0, 0.4, 0.6),    # Rose néon
	Color(0.2, 0.9, 1.0),    # Cyan néon
	Color(0.4, 1.0, 0.4),    # Vert néon
	Color(1.0, 0.8, 0.2),    # Jaune néon
	Color(0.8, 0.4, 1.0),    # Violet néon
	Color(1.0, 0.6, 0.2),    # Orange néon
	Color(0.4, 0.8, 1.0),    # Bleu clair
	Color(1.0, 0.4, 0.8),    # Magenta
]
var _word_color_map: Dictionary = {}
var _found_lines: Array[Line2D] = []


func _ready() -> void:
	_build_styles()
	menu_btn.pressed.connect(_to_menu)
	session.LivesChanged.connect(_on_lives_changed)
	session.TimeChanged.connect(_on_time_changed)
	session.RunEnded.connect(_on_run_ended)
	
	# Instancier le générateur
	if ClassDB.class_exists("WordGenerator"):
		_generator = ClassDB.instantiate("WordGenerator")
		_generator.Initialize()
		
		# Déterminer le mode aléatoirement
		var mode_int: int = _generator.GetRandomMode()
		_current_mode = WordMode.FILL_IN if mode_int == 0 else WordMode.SEARCH
	else:
		push_error("WordGenerator C# class not found")
		_current_mode = WordMode.FILL_IN
	
	# Configurer l'affichage selon le mode
	_setup_mode()
	
	if not session.IsRunning:
		session.StartRun(180, 3, 3)
	
	_refresh_score()
	_start_game()

func _build_styles() -> void:
	# Style pour les cases fixes
	_style_fixed = StyleBoxFlat.new()
	_style_fixed.bg_color = Color(0.08, 0.15, 0.3, 0.85)
	_style_fixed.set_border_width_all(2)
	_style_fixed.border_color = Color(0.0, 0.8, 1.0, 0.9)
	_style_fixed.set_corner_radius_all(10)
	_style_fixed.shadow_color = Color(0.0, 0.6, 1.0, 0.4)
	_style_fixed.shadow_size = 4
	
	# Style pour les trous
	_style_hole = StyleBoxFlat.new()
	_style_hole.bg_color = Color(0.05, 0.08, 0.15, 0.6)
	_style_hole.set_border_width_all(1)
	_style_hole.border_color = Color(0.0, 0.5, 0.7, 0.7)
	_style_hole.set_corner_radius_all(10)
	_style_hole.shadow_color = Color(0.0, 0.4, 0.6, 0.3)
	_style_hole.shadow_size = 3
	
	# Style pour les badges de mots
	_style_badge = StyleBoxFlat.new()
	_style_badge.bg_color = Color(0.15, 0.3, 0.6, 0.7)
	_style_badge.set_border_width_all(2)
	_style_badge.border_color = Color(0.2, 0.7, 1.0, 0.85)
	_style_badge.set_corner_radius_all(12)
	_style_badge.shadow_color = Color(0.0, 0.5, 0.9, 0.5)
	_style_badge.shadow_size = 5

func _setup_mode() -> void:
	if _current_mode == WordMode.FILL_IN:
		mode_label.text = "MODE: Fill-in-the-Blanks"
		fill_container.visible = true
		search_container.visible = false
	else:
		mode_label.text = "MODE: Word Search"
		fill_container.visible = false
		search_container.visible = true

func _start_game() -> void:
	if _current_mode == WordMode.FILL_IN:
		_build_rounds()
		_load_round()
	else:
		_start_word_search()

func _start_word_search() -> void:
	if _generator:
		# Nettoyer les lignes précédentes
		for line in _found_lines:
			if line:
				line.queue_free()
		_found_lines.clear()
		_found_words.clear()
		_word_color_map.clear()
		
		# Récupérer la difficulté des paramètres
		var diff_config = SettingsManager.get_difficulty_config()
		var difficulty: int = SettingsManager.get_difficulty()  # 0 = EASY, 1 = MEDIUM, 2 = HARD
		var word_count: int = diff_config.get("word_count", 6)
		var grid_size: int = diff_config.get("word_grid_size", 12)
		var max_length: int = diff_config.get("word_max_length", 8)
		
		# Générer avec les paramètres de difficulté
		_generator.GenerateWordSearch(word_count, difficulty)
		
		# Attendre que les mots soient générés
		_search_words = _generator.GetSearchWords()
		
		# Assigner une couleur unique à chaque mot
		for i in range(_search_words.size()):
			var word_data = _search_words[i]
			var word: String = str(word_data["word"])
			_word_color_map[word] = WORD_COLORS[i % WORD_COLORS.size()]
		
		_display_search_grid()
		_display_word_list()

func _display_search_grid() -> void:
	for child in search_grid.get_children():
		child.queue_free()
	
	if not _generator:
		return
		
	var grid_data: Dictionary = _generator.GetGridData()
	var size: int = grid_data.size()
	search_grid.columns = size
	
	for y in range(size):
		var row: Array = grid_data[y]
		for x in range(size):
			var letter: String = str(row[x])
			var cell = _create_cell(letter, x, y)
			search_grid.add_child(cell)

func _create_cell(letter: String, x: int, y: int) -> Panel:
	var cell = Panel.new()
	cell.custom_minimum_size = Vector2(38, 38)
	cell.add_theme_stylebox_override("panel", _style_fixed)
	cell.set_meta("grid_x", x)
	cell.set_meta("grid_y", y)
	cell.set_meta("letter", letter)
	
	var lbl = Label.new()
	lbl.text = letter
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	cell.add_child(lbl)
	return cell

func _display_word_list() -> void:
	for child in word_list_flow.get_children():
		child.queue_free()
	
	if not _generator:
		return
		
	_search_words = _generator.GetSearchWords()
	
	# Créer une grille pour les mots (3 colonnes comme dans la capture)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.theme_override_constants/h_separation = 12
	grid.theme_override_constants/v_separation = 8
	word_list_flow.add_child(grid)
	
	for word_data in _search_words:
		var word: String = str(word_data["word"])
		var color = _word_color_map.get(word, Color.WHITE)
		
		# Créer un panel avec style coloré
		var word_panel = PanelContainer.new()
		word_panel.name = "Word_" + word
		word_panel.custom_minimum_size = Vector2(100, 35)
		
		var style = StyleBoxFlat.new()
		style.bg_color = Color(color.r, color.g, color.b, 0.15)
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.border_color = Color(color.r, color.g, color.b, 0.6)
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		style.corner_radius_bottom_right = 8
		style.corner_radius_bottom_left = 8
		word_panel.theme_override_styles/panel = style
		
		var lbl = Label.new()
		lbl.text = word
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(color.r * 0.7 + 0.3, color.g * 0.7 + 0.3, color.b * 0.7 + 0.3, 1.0))
		word_panel.add_child(lbl)
		
		grid.add_child(word_panel)

func _create_word_badge(word: String) -> Label:
	var badge = Label.new()
	badge.text = word
	badge.add_theme_stylebox_override("normal", _style_badge)
	badge.add_theme_font_size_override("font_size", 16)
	badge.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(100, 40)
	badge.set_meta("word", word)
	badge.set_meta("found", false)
	return badge

func _load_round() -> void:
	if _round_index >= _rounds.size():
		if not _puzzle_completed:
			_puzzle_completed = true
			session.OnPuzzleWon()
		hint_label.text = "Série terminée — bien joué !"
		word_label.text = ""
		_clear_choices()
		var done := Button.new()
		done.text = "MENU"
		done.pressed.connect(_to_menu)
		choices_row.add_child(done)
		return

	_current = _rounds[_round_index]
	hint_label.text = str(_current["hint"])
	word_label.text = str(_current["masked"])

	_clear_choices()
	for letter in _current["choices"]:
		var b := Button.new()
		b.text = str(letter)
		b.custom_minimum_size = Vector2(72, 48)
		b.pressed.connect(_on_choice.bind(str(letter), str(_current["answer"])))
		choices_row.add_child(b)

func _build_rounds() -> void:
	_rounds.clear()
	_round_index = 0
	_puzzle_completed = false
	_revive_used = false
	
	# Récupérer la difficulté des paramètres
	var diff_config = SettingsManager.get_difficulty_config()
	var word_count: int = diff_config.get("word_count", 6)
	var max_length: int = diff_config.get("word_max_length", 8)
	var min_length: int = 3
	match max_length:
		6: min_length = 3  # Facile
		8: min_length = 4  # Moyen
		10: min_length = 5  # Difficile
	
	var progression: int = session.GetProgression()
	var rounds_count: int = word_count + min(2, int(progression / 3))

	var words: Array[String] = []
	if word_repo and word_repo.IsLoadedData:
		var cat = word_repo.GetRandomCategory()
		# Utiliser min_length et max_length selon la difficulté
		var fetched = word_repo.GetRandomWords(cat, rounds_count, min_length, max_length)
		var picked: Array[String] = []
		for w in fetched:
			picked.append(str(w).to_upper())
		if picked.size() > 0:
			_category_name = cat
			words = picked

	if words.size() == 0:
		_category_name = "MOTS"
		words = ["CHAT", "LUNE", "CODE", "LASER", "NEON", "ROBOT", "NUAGE"]

	for w in words:
		var word_str: String = str(w)
		var round: Dictionary = _make_round_from_word(word_str.to_upper())
		if not round.is_empty():
			_rounds.append(round)

	if _rounds.is_empty():
		_rounds = [
			{"hint": "Catégorie : " + _category_name, "masked": "C_OD", "answer": "O", "choices": ["O", "A", "E", "I"]}
		]

func _make_round_from_word(word: String) -> Dictionary:
	if word.length() < 3:
		return {}
	var hide_idx := randi_range(1, word.length() - 2)
	var answer := word.substr(hide_idx, 1)
	var masked := word.substr(0, hide_idx) + "_" + word.substr(hide_idx + 1)
	var choices: Array[String] = [answer]
	while choices.size() < 4:
		var c := ALPHABET.substr(randi_range(0, ALPHABET.length() - 1), 1)
		if not choices.has(c):
			choices.append(c)
	choices.shuffle()
	return {
		"hint": "Catégorie : " + _category_name,
		"masked": masked,
		"answer": answer,
		"choices": choices
	}

func _clear_choices() -> void:
	for child: Control in choices_row.get_children():
		child.queue_free()

var _combo_count: int = 0
var _last_correct_time: float = 0.0

func _on_choice(picked: String, correct: String) -> void:
	if picked == correct:
		var current_time = Time.get_ticks_msec() / 1000.0
		if current_time - _last_correct_time < 3.0:
			_combo_count += 1
		else:
			_combo_count = 1
		
		_last_correct_time = current_time
		var combo_bonus = (_combo_count - 1) * 10
		var total_points = 25 + combo_bonus
		
		ScoreManager.AddWordPoints(total_points)
		_round_index += 1
		
		# Feedback HP
		_show_feedback("+%d" % total_points, Color.CYAN)
		if _combo_count > 1:
			_show_feedback("COMBO x%d" % _combo_count, Color.GOLD, Vector2(0, -40))
			
		_refresh_score()
		_load_round()
	else:
		_strikes += 1
		_combo_count = 0
		session.OnWrong()
		_show_feedback("WRONG", Color.RED)
		hint_label.text = str(_current.get("hint", "")) + " — ce n'est pas ça."

func _show_feedback(text: String, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 24)
	add_child(lbl)
	lbl.position = get_global_mouse_position() + offset
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 80, 0.6)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tween.finished.connect(lbl.queue_free)

func _refresh_score() -> void:
	var total = ScoreManager.GetTotalScore()
	score_label.text = "SCORE: " + str(total).pad_zeros(4)

func _input(event: InputEvent) -> void:
	if _current_mode != WordMode.SEARCH:
		return
		
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_start_drag(event.position)
			else:
				_end_drag()
	elif event is InputEventMouseMotion and _is_dragging:
		_update_drag(event.position)

func _start_drag(pos: Vector2) -> void:
	var cell = _get_cell_at_position(pos)
	if cell:
		_is_dragging = true
		_drag_start_cell = Vector2i(cell.get_meta("grid_x"), cell.get_meta("grid_y"))
		_drag_current_cell = _drag_start_cell
		_selected_cells = [_drag_start_cell]
		_update_selection_line()

func _update_drag(pos: Vector2) -> void:
	var cell = _get_cell_at_position(pos)
	if cell:
		var new_pos = Vector2i(cell.get_meta("grid_x"), cell.get_meta("grid_y"))
		if new_pos != _drag_current_cell:
			_drag_current_cell = new_pos
			_selected_cells = _get_cells_in_line(_drag_start_cell, _drag_current_cell)
			_update_selection_line()

func _end_drag() -> void:
	if _is_dragging and _selected_cells.size() > 0:
		_check_word_selection()
	_is_dragging = false
	_drag_start_cell = Vector2i(-1, -1)
	_drag_current_cell = Vector2i(-1, -1)
	_selected_cells.clear()
	selection_line.visible = false

func _get_cell_at_position(pos: Vector2) -> Panel:
	var local_pos = search_grid.to_local(pos)
	for child in search_grid.get_children():
		if child.get_rect().has_point(local_pos):
			return child
	return null

func _get_cells_in_line(start: Vector2i, end: Vector2i) -> Array:
	var cells: Array = []
	var dx = sign(end.x - start.x)
	var dy = sign(end.y - start.y)
	var dist = max(abs(end.x - start.x), abs(end.y - start.y))
	
	for i in range(dist + 1):
		cells.append(Vector2i(start.x + dx * i, start.y + dy * i))
	
	return cells

func _update_selection_line() -> void:
	if _selected_cells.size() < 2:
		selection_line.visible = false
		return
	
	var first_cell = _get_cell_at_grid(_selected_cells[0])
	var last_cell = _get_cell_at_grid(_selected_cells[_selected_cells.size() - 1])
	
	if first_cell and last_cell:
		selection_line.global_position = first_cell.global_position
		selection_line.size = Vector2(40, 40)
		selection_line.visible = true

func _get_cell_at_grid(pos: Vector2i) -> Panel:
	for child in search_grid.get_children():
		if child.get_meta("grid_x") == pos.x and child.get_meta("grid_y") == pos.y:
			return child
	return null

func _check_word_selection() -> void:
	if not _generator or _selected_cells.size() < 2:
		return
		
	var positions = PackedVector2Array()
	for cell in _selected_cells:
		positions.append(Vector2(cell.x, cell.y))
	
	if _generator.CheckWordSelection(positions):
		var word = _get_word_from_cells(_selected_cells)
		if word not in _found_words:
			_found_words.append(word)
			
			# Dessiner la ligne colorée sur la grille
			_draw_found_word_line(_selected_cells, word)
			
			_mark_word_as_found(word)
			ScoreManager.AddWordPoints(50)
			_refresh_score()
			_show_feedback("WORD FOUND!", Color.GREEN)
			
			# Vibration tactile si disponible
			Input.vibrate_handheld(50)
			
			if _found_words.size() >= _search_words.size():
				_puzzle_completed = true
				session.OnPuzzleWon()
				_show_feedback("PUZZLE COMPLETE!", Color.GOLD)
	else:
		# Feedback négatif léger
		_show_feedback("NOT A WORD", Color.RED)
		selection_line.visible = false

func _get_word_from_cells(cells: Array[Vector2i]) -> String:
	var word = ""
	for pos in cells:
		for child in search_grid.get_children():
			if child.get_meta("grid_x") == pos.x and child.get_meta("grid_y") == pos.y:
				word += str(child.get_meta("letter"))
				break
	return word

func _mark_word_as_found(word: String) -> void:
	# Mettre à jour l'affichage visuel dans la liste
	for child in word_list_flow.get_children():
		if child is GridContainer:
			for word_panel in child.get_children():
				if word_panel.name == "Word_" + word:
					var color = _word_color_map.get(word, Color.WHITE)
					
					# Style "trouvé" - plus fade et barré
					var style = StyleBoxFlat.new()
					style.bg_color = Color(color.r, color.g, color.b, 0.05)
					style.border_width_left = 2
					style.border_width_top = 2
					style.border_width_right = 2
					style.border_width_bottom = 2
					style.border_color = Color(color.r, color.g, color.b, 0.3)
					style.corner_radius_top_left = 8
					style.corner_radius_top_right = 8
					style.corner_radius_bottom_right = 8
					style.corner_radius_bottom_left = 8
					word_panel.theme_override_styles/panel = style
					
					var lbl = word_panel.get_child(0) as Label
					if lbl:
						lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5, 0.6))
					break

func _draw_found_word_line(cells: Array[Vector2i], word: String) -> void:
	"""Dessine une ligne colorée sur le mot trouvé dans la grille"""
	if cells.size() < 2:
		return
	
	var color = _word_color_map.get(word, Color.CYAN)
	
	# Calculer les positions des cellules de début et fin
	var start_cell = _get_cell_at_grid(cells[0])
	var end_cell = _get_cell_at_grid(cells[cells.size() - 1])
	
	if not start_cell or not end_cell:
		return
	
	# Créer une ligne colorée
	var line = Line2D.new()
	line.name = "FoundLine_" + word
	line.width = 10
	line.default_color = Color(color.r, color.g, color.b, 0.8)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_index = 5
	
	# Points de la ligne (centre des cellules)
	var start_pos = start_cell.global_position + start_cell.size / 2
	var end_pos = end_cell.global_position + end_cell.size / 2
	
	# Convertir en coordonnées locales du search_container
	line.add_point(search_container.to_local(start_pos))
	line.add_point(search_container.to_local(end_pos))
	
	search_container.add_child(line)
	_found_lines.append(line)
	
	# Animation d'apparition
	var tween = create_tween()
	line.width = 0
	tween.tween_property(line, "width", 10, 0.3).set_ease(Tween.EASE_OUT)
	
	# Colorer les cellules traversées
	for pos in cells:
		var cell = _get_cell_at_grid(pos)
		if cell:
			var cell_style = StyleBoxFlat.new()
			cell_style.bg_color = Color(color.r, color.g, color.b, 0.4)
			cell_style.corner_radius_top_left = 8
			cell_style.corner_radius_top_right = 8
			cell_style.corner_radius_bottom_right = 8
			cell_style.corner_radius_bottom_left = 8
			cell.add_theme_stylebox_override("panel", cell_style)

func _to_menu() -> void:
	session.StopRun()
	get_tree().change_scene_to_file(MAIN_MENU)

func _on_lives_changed(lives: int, max_lives: int) -> void:
	var used := max_lives - lives
	mistakes_label.text = "MISTAKES: %d/%d" % [used, max_lives]

func _on_time_changed(time_left_seconds: int, _duration_seconds: int) -> void:
	var minutes := int(time_left_seconds / 60.0)
	var seconds := time_left_seconds % 60
	timer_label.text = "▶ %02d:%02d" % [minutes, seconds]

func _on_run_ended(reason: String) -> void:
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
			return

	await get_tree().create_timer(0.3).timeout
	_to_menu()
