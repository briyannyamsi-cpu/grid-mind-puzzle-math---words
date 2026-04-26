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

# CORRECTION 1 : autoload via Engine.get_singleton()
var _session = null

var generator = null
var _level_won: bool = false
var _game_over: bool = false

var _style_fixed: StyleBoxFlat
var _style_hole: StyleBoxFlat
var _style_chip: StyleBoxFlat


func _ready() -> void:
	# CORRECTION 2 : récupérer les autoloads proprement
	if Engine.has_singleton("GameSession"):
		_session = Engine.get_singleton("GameSession")
	if Engine.has_singleton("GameAudio"):
		Engine.get_singleton("GameAudio").play_bgm_math()

	_build_styles()

	if ClassDB.class_exists("MathGenerator"):
		generator = ClassDB.instantiate("MathGenerator")
		if Engine.has_singleton("SettingsManager"):
			var cfg: Dictionary = Engine.get_singleton("SettingsManager").get_difficulty_config()
			var grid_size: int = maxi(int(cfg.get("math_grid_size", 11)), 11)
			generator.Initialize(grid_size, grid_size)
	else:
		push_error("MathGenerator C# class not found.")

	if menu_btn:
		menu_btn.pressed.connect(_go_to_menu)

	if _session:
		_session.LivesChanged.connect(_on_lives_changed)
		_session.TimeChanged.connect(_on_time_changed)
		_session.RunEnded.connect(_on_run_ended)

		if not _session.call("IsRunning"):
			if Engine.has_singleton("SettingsManager"):
				var sm = Engine.get_singleton("SettingsManager")
				var cfg: Dictionary = sm.get_difficulty_config()
				var t: int = int(cfg.get("time_limit", 180))
				var d: int = sm.get_difficulty()
				_session.call("StartRun", t, 3, 3, int(_session.call("GetProgression")), d)

	_refresh_score_label()
	start_game()


func _build_styles() -> void:
	_style_fixed = StyleBoxFlat.new()
	_style_fixed.bg_color = Color(0.12, 0.14, 0.22)
	_style_fixed.border_width_left   = 1
	_style_fixed.border_width_top    = 1
	_style_fixed.border_width_right  = 1
	_style_fixed.border_width_bottom = 1
	_style_fixed.border_color = Color(0.0, 0.85, 1.0, 0.7)
	# CORRECTION 3 : corner_radius_all n'est pas une propriété — utiliser set_corner_radius_all()
	_style_fixed.set_corner_radius_all(6)

	_style_hole = StyleBoxFlat.new()
	_style_hole.bg_color = Color(0.05, 0.12, 0.2, 0.92)
	# CORRECTION 4 : border_width_all n'existe pas — définir les 4 côtés
	_style_hole.border_width_left   = 2
	_style_hole.border_width_top    = 2
	_style_hole.border_width_right  = 2
	_style_hole.border_width_bottom = 2
	_style_hole.border_color = Color(0.2, 1.0, 0.6, 0.85)
	_style_hole.set_corner_radius_all(6)

	_style_chip = StyleBoxFlat.new()
	_style_chip.bg_color = Color(0.0, 0.45, 0.75, 0.9)
	_style_chip.border_width_left   = 1
	_style_chip.border_width_top    = 1
	_style_chip.border_width_right  = 1
	_style_chip.border_width_bottom = 1
	_style_chip.border_color = Color(0.4, 0.95, 1.0, 1.0)
	_style_chip.set_corner_radius_all(8)


func start_game() -> void:
	if not generator:
		return
	_level_won = false
	_game_over = false

	var target_eq: int = 7
	var max_val: int = 40
	var holes_count: int = 6

	if _session:
		if _session.has_method("GetMathTargetEquations"):
			target_eq = int(_session.call("GetMathTargetEquations"))
		if _session.has_method("GetMathMaxValue"):
			max_val = int(_session.call("GetMathMaxValue"))
		if _session.has_method("GetMathHoles"):
			holes_count = int(_session.call("GetMathHoles"))
	elif Engine.has_singleton("SettingsManager"):
		var diff: int = Engine.get_singleton("SettingsManager").get_difficulty()
		target_eq   = 5 + diff * 2
		max_val     = 15 + diff * 15
		holes_count = 5 + diff

	generator.GenerateAdvancedPuzzle(target_eq, max_val)
	var holes = generator.ExtractPuzzlePieces(holes_count)
	display_grid()
	display_suggestions(holes)


func display_grid() -> void:
	for n in grid_container.get_children():
		n.queue_free()

	var grid_data: Dictionary = generator.GetGridData()
	var h: int = grid_data.size()
	if h <= 0:
		return
	var row0: Array = grid_data[0]
	var w: int = row0.size()
	grid_container.columns = w

	var equations: Array = _get_equations_from_generator()
	var hole_index := 0

	for y in range(h):
		var row: Array = grid_data[y]
		for x in range(w):
			var val: Variant = row[x]
			if str(val) == "":
				var spacer := Control.new()
				spacer.custom_minimum_size = Vector2(44, 44)
				grid_container.add_child(spacer)
			else:
				var cell := CELL_SCENE.instantiate()
				cell.custom_minimum_size = Vector2(44, 44)
				grid_container.add_child(cell)
				cell.grid_x = x
				cell.grid_y = y
				var lbl: Label = cell.get_node_or_null("TextLabel")
				if lbl:
					lbl.label_settings = null
					lbl.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
					if val == "HOLE":
						var equation_text := ""
						if hole_index < equations.size():
							equation_text = str(equations[hole_index])
							hole_index += 1
						lbl.text = equation_text
						var fs := 14
						if equation_text.length() > 10:
							fs = 9
						elif equation_text.length() > 7:
							fs = 11
						lbl.add_theme_font_size_override("font_size", fs)
						cell.is_fixed = false
						cell.add_theme_stylebox_override("panel", _style_hole)
					else:
						lbl.text = str(val)
						lbl.add_theme_font_size_override("font_size", 16)
						cell.is_fixed = true
						cell.add_theme_stylebox_override("panel", _style_fixed)


func _get_equations_from_generator() -> Array:
	var equations: Array = []
	if not generator:
		return equations
	var grid_data: Dictionary = generator.GetGridData()
	var h: int = grid_data.size()
	if h <= 0:
		return equations
	var w: int = (grid_data[0] as Array).size()
	for y in range(h):
		for x in range(w):
			if grid_data[y][x] == "HOLE":
				equations.append(_build_equation_for_cell(grid_data, x, y, w, h))
	return equations


func _build_equation_for_cell(grid_data: Dictionary, x: int, y: int, w: int, h: int) -> String:
	var left   = grid_data[y][x - 1] if x > 0       else ""
	var right  = grid_data[y][x + 1] if x < w - 1   else ""
	var up     = grid_data[y - 1][x] if y > 0       else ""
	var down   = grid_data[y + 1][x] if y < h - 1   else ""

	if left != "" and left != "HOLE" and str(left).is_valid_int() \
			and right != "" and right != "HOLE" and str(right).is_valid_int():
		var a := int(left)
		var result := int(right)
		if a != 0 and result % a == 0:
			return "_ × %d = %d" % [result / a, result]

	if up != "" and up != "HOLE" and str(up).is_valid_int() \
			and down != "" and down != "HOLE" and str(down).is_valid_int():
		var a2 := int(up)
		var result2 := int(down)
		if a2 != 0 and result2 % a2 == 0:
			return "%d\n× _\n= %d" % [a2, result2]

	var neighbor_val := 0
	if left  != "" and left  != "HOLE" and str(left).is_valid_int():
		neighbor_val = int(left)
	elif right != "" and right != "HOLE" and str(right).is_valid_int():
		neighbor_val = int(right)
	elif up   != "" and up   != "HOLE" and str(up).is_valid_int():
		neighbor_val = int(up)
	elif down != "" and down != "HOLE" and str(down).is_valid_int():
		neighbor_val = int(down)

	if neighbor_val > 0:
		return "_ × %d" % neighbor_val
	return "?"


func display_suggestions(holes) -> void:
	for n in suggestions_container.get_children():
		n.queue_free()
	for piece in holes:
		var chip: Label = SUGGESTION_SCENE.instantiate()
		chip.text = str(piece)
		chip.custom_minimum_size = Vector2(52, 52)
		chip.add_theme_stylebox_override("normal", _style_chip)
		chip.add_theme_color_override("font_color", Color(0.9, 1.0, 1.0))
		chip.add_theme_font_size_override("font_size", 22)
		suggestions_container.add_child(chip)


func consume_suggestion(val: String) -> void:
	for c in suggestions_container.get_children():
		if c is Label and c.text == val:
			c.queue_free()
			return


func add_score(amount: int) -> void:
	if Engine.has_singleton("ScoreManager"):
		Engine.get_singleton("ScoreManager").call("AddMathPoints", amount)
	_refresh_score_label()


func take_damage() -> void:
	if _level_won or _game_over:
		return
	if _session:
		_session.call("OnWrong")


func check_victory() -> void:
	if _level_won or _game_over:
		return
	for cell in grid_container.get_children():
		if cell is Panel and not cell.is_fixed:
			var tl: Label = cell.get_node_or_null("TextLabel")
			if tl and (str(tl.text).is_empty() or str(tl.text) == "?"):
				return
	_win_level()


func _win_level() -> void:
	if _level_won:
		return
	_level_won = true
	var time_left: int = 0
	if _session:
		time_left = int(_session.call("GetTimeLeftSeconds"))
		_session.call("StopRun")
		_session.call("OnPuzzleWon")
	var bonus: int = 50 + time_left * 2
	if Engine.has_singleton("ScoreManager"):
		Engine.get_singleton("ScoreManager").call("AddMathPoints", bonus)
	_refresh_score_label()
	var popup := WIN_POPUP.instantiate()
	add_child(popup)
	var total: int = 0
	if Engine.has_singleton("ScoreManager"):
		total = int(Engine.get_singleton("ScoreManager").call("GetTotalScore"))
	popup.setup(bonus, total)
	popup.menu_pressed.connect(_go_to_menu)
	popup.next_level_pressed.connect(_on_next_level)


func _on_next_level() -> void:
	if _session and Engine.has_singleton("SettingsManager"):
		var sm = Engine.get_singleton("SettingsManager")
		var cfg: Dictionary = sm.get_difficulty_config()
		var t: int = int(cfg.get("time_limit", 180))
		var d: int = sm.get_difficulty()
		_session.call("StartRun", t, 3, 3, int(_session.call("GetProgression")), d)
	start_game()


func _go_to_menu() -> void:
	if Engine.has_singleton("GameAudio"):
		Engine.get_singleton("GameAudio").play_ui_click()
	if _session:
		_session.call("StopRun")
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")


func _on_lives_changed(lives: int, max_lives: int) -> void:
	if mistakes_label:
		mistakes_label.text = "MISTAKES: %d/%d" % [max_lives - lives, max_lives]


func _on_time_changed(time_left_seconds: int, _duration: int) -> void:
	if timer_label:
		timer_label.text = "▶ %02d:%02d" % [int(time_left_seconds / 60.0), time_left_seconds % 60]


func _on_run_ended(_reason: String) -> void:
	if _level_won:
		return
	_game_over = true
	await get_tree().create_timer(0.45).timeout
	_go_to_menu()


func _refresh_score_label() -> void:
	if score_label and Engine.has_singleton("ScoreManager"):
		score_label.text = "SCORE: " + str(int(Engine.get_singleton("ScoreManager").call("GetTotalScore"))).pad_zeros(4)
