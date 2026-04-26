extends CanvasLayer

const CELL_SCENE := preload("res://Scenes/DropZone.tscn")
const SUGGESTION_SCENE := preload("res://Scenes/DraggableNumber.tscn")
const WIN_POPUP := preload("res://Scenes/WinPopup.tscn")

@onready var grid_container: GridContainer = $MarginContainer/VerticalLayout/PuzzleArea/CenterContainer/GridContainer
@onready var suggestions_container: GridContainer = $MarginContainer/VerticalLayout/PalettePanel/CenterContainer/SuggestionsGrid
@onready var mistakes_label: Label = $MarginContainer/VerticalLayout/TopBar/MistakesLabel
@onready var timer_label: Label = $MarginContainer/VerticalLayout/TopBar/TimerLabel
@onready var score_label: Label = $MarginContainer/VerticalLayout/TopBar/ScoreLabel
@onready var menu_btn: Button = $MarginContainer/VerticalLayout/TopBar/BtnMenu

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
	
	# Instanciation du générateur C#
	if ClassDB.class_exists("MathGenerator"):
		generator = ClassDB.instantiate("MathGenerator")
		generator.Initialize(grid_size, max_number)
		if generator.has_method("SetOperations"):
			generator.SetOperations(operations)
	else:
		push_error("MathGenerator C# class not found. Please build the C# project.")

	start_game()
	_refresh_score_label()
	session.LivesChanged.connect(_on_lives_changed)
	session.TimeChanged.connect(_on_time_changed)
	session.RunEnded.connect(_on_run_ended)
	menu_btn.pressed.connect(_go_to_menu)

func _build_styles() -> void:
	_style_fixed = StyleBoxFlat.new()
	_style_fixed.bg_color = Color(0.92, 0.93, 0.94)
	_style_fixed.border_width_all = 1
	_style_fixed.border_color = Color(0.75, 0.78, 0.82)

	_style_hole = StyleBoxFlat.new()
	_style_hole.bg_color = Color(0.18, 0.80, 0.44)
	_style_hole.border_width_all = 1
	_style_hole.border_color = Color(0.16, 0.71, 0.39)

	_style_chip = StyleBoxFlat.new()
	_style_chip.bg_color = Color(0.20, 0.60, 0.86)
	_style_chip.corner_radius_all = 4

	_label_dark = LabelSettings.new()
	_label_dark.font_size = 18
	_label_dark.font_color = Color(0.2, 0.2, 0.2)

func start_game() -> void:
	if not generator:
		return
	_level_won = false
	_game_over = false
	_revive_used = false
	
	var target_eq: int = 8
	var max_val: int = 10
	var holes_count: int = 5
	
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
					var equation_text = ""
					if hole_index < equations.size():
						equation_text = equations[hole_index]
						hole_index += 1
					
					lbl.text = equation_text
					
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

func _get_equations_from_generator() -> Array:
	var equations = []
	
	if not generator:
		return equations
	
	var grid_data = generator.GetGridData()
	
	for y in range(11):
		for x in range(11):
			var val = grid_data[y][x]
			if val == "HOLE":
				var equation = _build_equation_for_cell(grid_data, x, y)
				equations.append(equation)
	
	return equations

func _build_equation_for_cell(grid_data, x: int, y: int) -> String:
	var left = grid_data[y][x - 1] if x > 0 else ""
	var right = grid_data[y][x + 1] if x < 10 else ""
	var up = grid_data[y - 1][x] if y > 0 else ""
	var down = grid_data[y + 1][x] if y < 10 else ""
	
	if left != "" and left != "HOLE" and right != "" and right != "HOLE":
		var a = int(left)
		var result = int(right)
		if result % a == 0:
			var b = result / a
			return "_ × %d = %d" % [b, result]
	
	if up != "" and up != "HOLE" and down != "" and down != "HOLE":
		var a = int(up)
		var result = int(down)
		if result % a == 0:
			var b = result / a
			return "%d\n× _\n= %d" % [a, result]
	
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
		return "_ × %d" % neighbor_val
	
	return "?"

func display_suggestions(holes: Array) -> void:
	if not suggestions_container: return
	for n in suggestions_container.get_children():
		n.queue_free()

	for h in holes:
		var chip = SUGGESTION_SCENE.instantiate()
		chip.get_node("TextLabel").text = str(h)
		chip.add_theme_stylebox_override("panel", _style_chip)
		suggestions_container.add_child(chip)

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
