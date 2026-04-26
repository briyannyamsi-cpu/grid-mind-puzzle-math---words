extends CanvasLayer

const CELL_SCENE = preload("res://Scenes/DropZone.tscn")
const SUGGESTION_SCENE = preload("res://Scenes/DraggableNumber.tscn")

@onready var grid_container = $MarginContainer/VerticalLayout/PuzzleArea/CenterContainer/GridContainer
@onready var suggestions_container = $MarginContainer/VerticalLayout/PalettePanel/CenterContainer/SuggestionsGrid
@onready var mistakes_label = $MarginContainer/VerticalLayout/TopBar/MistakesLabel
@onready var timer_label = $MarginContainer/VerticalLayout/TopBar/TimerLabel
@onready var score_label = $MarginContainer/VerticalLayout/TopBar/ScoreLabel
@onready var menu_btn = $MarginContainer/VerticalLayout/TopBar/BtnMenu

@onready var session = GameSession

var generator = null
var _level_won = false
var _game_over = false
var _revive_used = false

var _style_fixed
var _style_hole
var _style_chip

func _ready():
	_build_styles()
	
	var diff_config = SettingsManager.get_difficulty_config()
	var grid_size = diff_config.get("math_grid_size", 5)
	var max_number = diff_config.get("math_max_number", 12)
	var operations = diff_config.get("math_operations", ["multiply"])
	
	if ClassDB.class_exists("MathGenerator"):
		generator = ClassDB.instantiate("MathGenerator")
		generator.Initialize(grid_size, max_number)
		if generator.has_method("SetOperations"):
			generator.SetOperations(operations)
	else:
		push_error("MathGenerator C# class not found.")

	start_game()
	_refresh_score_label()
	session.LivesChanged.connect(_on_lives_changed)
	session.TimeChanged.connect(_on_time_changed)
	session.RunEnded.connect(_on_run_ended)
	menu_btn.pressed.connect(_go_to_menu)

func _build_styles():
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

func start_game():
	if not generator:
		return
	_level_won = false
	_game_over = false
	_revive_used = false
	
	var target_eq = 8
	var max_val = 10
	var holes_count = 5
	
	generator.GenerateAdvancedPuzzle(target_eq, max_val)
	var holes = generator.ExtractPuzzlePieces(holes_count)
	display_grid()
	display_suggestions(holes)

func display_grid():
	if not grid_container:
		return
	for n in grid_container.get_children():
		n.queue_free()

	var grid_data = generator.GetGridData()
	var equations = _get_equations_from_generator()
	grid_container.columns = 11
	
	var hole_index = 0

	for y in range(11):
		var row = grid_data[y]
		for x in range(11):
			var val = row[x]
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
				
				var lbl = cell.get_node("TextLabel")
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

func _get_equations_from_generator():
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

func _build_equation_for_cell(grid_data, x, y):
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

func display_suggestions(holes):
	if not suggestions_container:
		return
	for n in suggestions_container.get_children():
		n.queue_free()

	for h in holes:
		var chip = SUGGESTION_SCENE.instantiate()
		chip.get_node("TextLabel").text = str(h)
		chip.add_theme_stylebox_override("panel", _style_chip)
		suggestions_container.add_child(chip)

func _on_lives_changed(lives, max_lives):
	if mistakes_label:
		mistakes_label.text = "MISTAKES: %d/%d" % [max_lives - lives, max_lives]

func _on_time_changed(time_left_seconds, _duration):
	if timer_label:
		timer_label.text = "▶ %02d:%02d" % [int(time_left_seconds / 60), time_left_seconds % 60]

func _refresh_score_label():
	if score_label:
		score_label.text = "SCORE: " + str(ScoreManager.GetTotalScore()).pad_zeros(4)

func _go_to_menu():
	if session:
		session.StopRun()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
