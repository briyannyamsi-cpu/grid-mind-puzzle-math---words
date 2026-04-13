extends Control

# --- CONFIGURATION ---
const GRID_SIZE = 11
const TARGET_EQUATIONS = 6
const MAX_VAL = 20

# --- RÉFÉRENCES UI ---
@onready var grid_container = find_child("GridContainer")
@onready var suggestions_container = find_child("SuggestionsHBox")
@onready var timer_label = find_child("TimerLabel")
@onready var lives_label = find_child("LivesLabel")
@onready var score_label = find_child("ScoreLabel")
@onready var ad_popup = get_node_or_null("AdPopup")

# --- VARIABLES ---
var generator = null
var score = 0
var lives = 3
var time_left = 180 # 3 minutes

func _ready():
	if ad_popup: ad_popup.hide()
	
	# Initialisation du générateur C#
	var gen_script = load("res://Scripts/MathGenerator.cs")
	if gen_script:
		generator = gen_script.new()
		generator.Initialize(GRID_SIZE, GRID_SIZE)
		start_game()

func start_game():
	score = 0
	lives = 3
	time_left = 180
	
	generator.GenerateAdvancedPuzzle(TARGET_EQUATIONS, MAX_VAL)
	var holes = generator.ExtractPuzzlePieces(6)
	holes.shuffle()
	
	display_grid()
	display_suggestions(holes)
	update_ui()
	
	# Lancement du Timer
	var timer = get_tree().create_timer(1.0)
	timer.timeout.connect(_on_timer_tick)

# --- AFFICHAGE ---

func display_grid():
	for n in grid_container.get_children(): n.queue_free()
	grid_container.columns = GRID_SIZE
	
	var grid_data = generator.GetGridData()
	
	for y in range(GRID_SIZE):
		var row = grid_data[y]
		for x in range(GRID_SIZE):
			var val = row[x]
			
			if val == "":
				# Case vide (invisible)
				var empty = Control.new()
				empty.custom_minimum_size = Vector2(65, 65)
				grid_container.add_child(empty)
			else:
				# On instancie la scène du Panel de réponse
				var cell_scene = load("res://Scenes/ResponsePanel.tscn")
				var cell = cell_scene.instantiate()
				
				# Configuration de la cellule
				cell.grid_x = x
				cell.grid_y = y
				
				var label = cell.get_node("TextLabel")
				if val == "HOLE":
					label.text = "?"
					cell.is_fixed = false
				else:
					label.text = val
					cell.is_fixed = true
					if val in ["+", "-", "x", "/", "="]:
						label.add_theme_color_override("font_color", Color.CYAN)
				
				grid_container.add_child(cell)

func display_suggestions(holes):
	for n in suggestions_container.get_children(): n.queue_free()
	for val in holes:
		# On utilise une étiquette stylisée pour le Drag
		var sugg = Label.new()
		sugg.text = str(val)
		sugg.custom_minimum_size = Vector2(70, 70)
		sugg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sugg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sugg.mouse_filter = Control.MOUSE_FILTER_STOP
		
		# On lui attache ton script de Drag (celui avec le fantôme)
		sugg.set_script(load("res://Scripts/DragLogic.gd"))
		
		# Style visuel (Cyan/Néon)
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0, 0.9, 1, 0.2)
		style.border_width_left = 2; style.border_color = Color("#00e5ff")
		sugg.add_theme_stylebox_override("normal", style)
		
		suggestions_container.add_child(sugg)

# --- LOGIQUE DE JEU ---

func _on_timer_tick():
	if time_left > 0:
		time_left -= 1
		update_ui()
		get_tree().create_timer(1.0).timeout.connect(_on_timer_tick)
	else:
		game_over("Temps écoulé !")

func add_score(points):
	score += points
	update_ui()

func take_damage():
	lives -= 1
	update_ui()
	if lives <= 0:
		game_over("Plus de vies !")

func update_ui():
	if score_label: score_label.text = "SCORE: " + str(score)
	if lives_label: lives_label.text = "VIES: " + "❤️".repeat(max(0, lives))
	if timer_label:
		timer_label.text = "%02d:%02d" % [time_left / 60, time_left % 60]

func check_victory():
	# On vérifie s'il reste des "?" dans la grille
	for cell in grid_container.get_children():
		if cell.has_node("TextLabel"):
			if cell.get_node("TextLabel").text == "?":
				return
	print("Niveau Réussi !")
	# Ici : charger niveau suivant

func game_over(reason):
	if ad_popup:
		ad_popup.show()
		var lbl = ad_popup.find_child("ReasonLabel")
		if lbl: lbl.text = reason
