extends CanvasLayer

# ─────────────────────────────────────────────
#  WordSearchGame.gd
#  Jeu de mots mêlés style Word Search Explorer
#  9×9 grille, 8 directions, drag pour sélectionner
# ─────────────────────────────────────────────

const MAIN_MENU := "res://Scenes/MainMenu.tscn"
const GRID_COLS := 9
const GRID_ROWS := 9

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0),
	Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1),
	Vector2i(-1, 1), Vector2i(-1, -1),
]

# Couleurs des mots trouvés (style pastel comme dans le screenshot)
const FOUND_COLORS: Array[Color] = [
	Color(0.55, 0.85, 0.55, 0.75),  # vert
	Color(0.55, 0.75, 0.95, 0.75),  # bleu ciel
	Color(0.85, 0.55, 0.85, 0.75),  # mauve
	Color(0.95, 0.65, 0.55, 0.75),  # saumon
	Color(0.55, 0.92, 0.85, 0.75),  # cyan
	Color(0.95, 0.85, 0.45, 0.75),  # jaune
]

# ── UI nodes ──────────────────────────────────
@onready var btn_back: Button       = %BtnBack
@onready var level_label: Label     = %LevelLabel
@onready var coins_label: Label     = %CoinsLabel
@onready var solved_label: Label    = %SolvedLabel
@onready var theme_label: Label     = %ThemeLabel
@onready var word_flow: FlowContainer = %WordFlow
@onready var current_pill: Label    = %CurrentWordPill
@onready var letter_grid: GridContainer = %LetterGrid
@onready var btn_hint: Button       = %BtnHint
@onready var btn_shuffle: Button    = %BtnShuffle

# ── State ─────────────────────────────────────
var _rng := RandomNumberGenerator.new()
var _level: int = 1
var _coins: int = 0
var _theme: String = "PRINTING"
var _words: PackedStringArray = PackedStringArray()
var _grid: Array[PackedStringArray] = []
var _buttons: Array = []          # Array[Array[Button]]
var _found: Dictionary = {}       # mot -> Color
var _locked: Dictionary = {}      # "x,y" -> Color
var _word_labels: Dictionary = {} # mot -> Label
var _color_idx: int = 0

# Drag state
var _dragging: bool = false
var _start_cell: Vector2i = Vector2i(-1, -1)
var _hover_cell: Vector2i = Vector2i(-1, -1)

# Styles
var _style_normal: StyleBoxFlat
var _style_drag: StyleBoxFlat
var _style_found_base: StyleBoxFlat
var _style_theme_banner: StyleBoxFlat
var _style_pill: StyleBoxFlat


func _ready() -> void:
	_rng.randomize()
	_build_styles()
	_apply_theme_banner_style()
	_apply_pill_style()

	btn_back.pressed.connect(_on_back)
	btn_hint.pressed.connect(_on_hint)
	btn_shuffle.pressed.connect(_on_shuffle)

	_load_level(_level)


# ── STYLES ────────────────────────────────────

func _build_styles() -> void:
	_style_normal = StyleBoxFlat.new()
	_style_normal.bg_color = Color(1, 1, 1, 0.0)  # transparent
	_style_normal.set_corner_radius_all(6)

	_style_drag = StyleBoxFlat.new()
	_style_drag.bg_color = Color(0.55, 0.85, 0.55, 0.5)
	_style_drag.set_corner_radius_all(6)

	_style_theme_banner = StyleBoxFlat.new()
	_style_theme_banner.bg_color = Color(0.25, 0.75, 0.3, 1.0)
	_style_theme_banner.set_corner_radius_all(10)

	_style_pill = StyleBoxFlat.new()
	_style_pill.bg_color = Color(0.25, 0.75, 0.3, 1.0)
	_style_pill.set_corner_radius_all(20)


func _apply_theme_banner_style() -> void:
	var panel: PanelContainer = get_node_or_null(
		"MarginContainer/MainVBox/ThemeBanner")
	if panel:
		panel.add_theme_stylebox_override("panel", _style_theme_banner)


func _apply_pill_style() -> void:
	current_pill.add_theme_stylebox_override("normal", _style_pill)


# ── LEVEL LOADING ─────────────────────────────

func _load_level(level: int) -> void:
	level_label.text = "Level %d" % level
	solved_label.text = "Solved by %.2f%% players" % _rng.randf_range(5.0, 60.0)
	_color_idx = 0
	_found.clear()
	_locked.clear()
	_word_labels.clear()

	# Données de niveau (à remplacer par votre propre système)
	var level_data := _get_level_data(level)
	_theme = level_data["theme"]
	_words = level_data["words"]
	theme_label.text = _theme

	_generate_grid()
	_build_word_list_ui()
	_build_grid_ui()
	_refresh_coins()


func _get_level_data(level: int) -> Dictionary:
	# Banque de niveaux — étendre selon votre projet
	var levels: Array[Dictionary] = [
		{
			"theme": "PRINTING",
			"words": PackedStringArray([
				"CATALOG", "DIGITAL", "DYE", "FORMAT",
				"KERN", "LOGO", "MOUNT", "PAPER",
				"PHOTO", "PRESS", "PROOF", "SCRIPT", "STAPLE"
			])
		},
		{
			"theme": "NATURE",
			"words": PackedStringArray([
				"TREE", "RIVER", "CLOUD", "STONE",
				"LEAF", "RAIN", "WIND", "MOON", "SUN"
			])
		},
		{
			"theme": "OCEAN",
			"words": PackedStringArray([
				"WAVE", "CORAL", "SHARK", "TIDE",
				"REEF", "SALT", "FISH", "KELP", "SAND"
			])
		},
	]
	var idx := (level - 1) % levels.size()
	return levels[idx]


# ── GRID GENERATION ───────────────────────────

func _generate_grid() -> void:
	# Choisir les mots qui tiennent dans la grille
	var chosen: Array[String] = []
	for w in _words:
		if str(w).length() <= maxi(GRID_COLS, GRID_ROWS):
			chosen.append(str(w).to_upper())
	chosen.sort_custom(func(a, b): return a.length() > b.length())

	for attempt in range(100):
		if _try_generate(chosen):
			return
	push_error("WordSearchGame: impossible de générer la grille.")


func _try_generate(chosen: Array[String]) -> bool:
	# Init grille vide
	_grid.clear()
	for _y in GRID_ROWS:
		var row := PackedStringArray()
		row.resize(GRID_COLS)
		for x in GRID_COLS:
			row[x] = "."
		_grid.append(row)

	# Placer chaque mot
	for w in chosen:
		if not _place_word(w):
			return false

	# Remplir les cases vides
	const AZ := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	for y in GRID_ROWS:
		for x in GRID_COLS:
			if _grid[y][x] == ".":
				_grid[y][x] = AZ.substr(_rng.randi_range(0, 25), 1)
	return true


func _place_word(word: String) -> bool:
	for _t in range(500):
		var d: Vector2i = DIRS[_rng.randi() % DIRS.size()]
		var sx := _rng.randi_range(0, GRID_COLS - 1)
		var sy := _rng.randi_range(0, GRID_ROWS - 1)
		var ex := sx + d.x * (word.length() - 1)
		var ey := sy + d.y * (word.length() - 1)
		if ex < 0 or ex >= GRID_COLS or ey < 0 or ey >= GRID_ROWS:
			continue
		var ok := true
		for i in word.length():
			var cx := sx + d.x * i
			var cy := sy + d.y * i
			var cell: String = _grid[cy][cx]
			if cell != "." and cell != word.substr(i, 1):
				ok = false
				break
		if not ok:
			continue
		for i in word.length():
			_grid[sy + d.y * i][sx + d.x * i] = word.substr(i, 1)
		return true
	return false


# ── UI BUILDING ───────────────────────────────

func _build_word_list_ui() -> void:
	for child in word_flow.get_children():
		child.queue_free()
	_word_labels.clear()

	for w in _words:
		var upper := str(w).to_upper()
		if upper.length() > maxi(GRID_COLS, GRID_ROWS):
			continue
		var lbl := Label.new()
		lbl.text = upper
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6, 1))
		word_flow.add_child(lbl)
		_word_labels[upper] = lbl


func _build_grid_ui() -> void:
	for child in letter_grid.get_children():
		child.queue_free()
	_buttons.clear()

	letter_grid.columns = GRID_COLS

	for y in GRID_ROWS:
		_buttons.append([])
		for x in GRID_COLS:
			var ch: String = _grid[y][x]
			var btn := Button.new()
			btn.text = ch
			btn.flat = true
			btn.custom_minimum_size = Vector2(38, 38)
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_font_size_override("font_size", 20)
			btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
			btn.add_theme_stylebox_override("normal", _style_normal.duplicate())
			btn.add_theme_stylebox_override("hover",  _style_normal.duplicate())
			btn.add_theme_stylebox_override("pressed", _style_normal.duplicate())
			var bx := x
			var by := y
			btn.button_down.connect(_on_cell_down.bind(bx, by))
			btn.mouse_entered.connect(_on_cell_enter.bind(bx, by))
			btn.button_up.connect(_on_cell_up.bind(bx, by))
			letter_grid.add_child(btn)
			_buttons[y].append(btn)

	_restore_found_styles()


# ── INPUT HANDLING ────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_on_cell_up(-1, -1)


func _on_cell_down(x: int, y: int) -> void:
	_dragging = true
	_start_cell = Vector2i(x, y)
	_hover_cell = _start_cell
	current_pill.visible = true
	current_pill.text = _grid[y][x]
	_paint_selection()


func _on_cell_enter(x: int, y: int) -> void:
	if not _dragging:
		return
	_hover_cell = Vector2i(x, y)
	current_pill.text = _build_string(_start_cell, _hover_cell)
	_paint_selection()


func _on_cell_up(_x: int, _y: int) -> void:
	if not _dragging:
		return
	_dragging = false
	current_pill.visible = false
	_try_match()
	_clear_drag_paint()
	_restore_found_styles()


# ── SELECTION PAINTING ────────────────────────

func _paint_selection() -> void:
	_clear_drag_paint()
	_restore_found_styles()
	for c in _line_cells(_start_cell, _hover_cell):
		var key := _key(c)
		if _locked.has(key):
			continue
		var btn: Button = _buttons[c.y][c.x]
		var sb := _style_drag.duplicate() as StyleBoxFlat
		btn.add_theme_stylebox_override("normal", sb)


func _clear_drag_paint() -> void:
	for y in GRID_ROWS:
		for x in GRID_COLS:
			var key := _key(Vector2i(x, y))
			if not _locked.has(key):
				var btn: Button = _buttons[y][x]
				btn.add_theme_stylebox_override("normal", _style_normal.duplicate())


func _restore_found_styles() -> void:
	for key in _locked:
		var col: Color = _locked[key]
		var parts: PackedStringArray = key.split(",")
		var x := int(parts[0])
		var y := int(parts[1])
		if y < _buttons.size() and x < (_buttons[y] as Array).size():
			var btn: Button = _buttons[y][x]
			var sb := StyleBoxFlat.new()
			sb.bg_color = col
			sb.set_corner_radius_all(6)
			btn.add_theme_stylebox_override("normal", sb)


# ── MATCHING ──────────────────────────────────

func _try_match() -> void:
	var s := _build_string(_start_cell, _hover_cell)
	if s.length() < 2:
		return
	var rev := _reverse(s)

	var matched := ""
	for w in _word_labels.keys():
		if _found.has(w):
			continue
		if s == w or rev == w:
			matched = w
			break

	if matched.is_empty():
		return

	var col: Color = FOUND_COLORS[_color_idx % FOUND_COLORS.size()]
	_color_idx += 1
	_found[matched] = col

	# Marquer les cellules
	for c in _line_cells(_start_cell, _hover_cell):
		_locked[_key(c)] = col

	# Mettre à jour le label du mot
	var lbl: Label = _word_labels.get(matched)
	if lbl:
		lbl.add_theme_color_override("font_color", Color(0.1, 0.1, 0.15, 1))
		# Effet de grossissement
		var tween := create_tween()
		tween.tween_property(lbl, "scale", Vector2(1.25, 1.25), 0.1)
		tween.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.15)

	_coins += 10 + matched.length() * 2
	_refresh_coins()

	if _found.size() >= _word_labels.size():
		_on_level_complete()


# ── HINT ──────────────────────────────────────

func _on_hint() -> void:
	if _coins < 5:
		return
	_coins -= 5
	_refresh_coins()

	# Trouver un mot non trouvé et révéler sa première lettre
	for w in _word_labels.keys():
		if _found.has(w):
			continue
		# Chercher la cellule contenant la première lettre dans la grille
		var first: String = str(w).substr(0, 1)
		for y in GRID_ROWS:
			for x in GRID_COLS:
				if _grid[y][x] == first and not _locked.has(_key(Vector2i(x, y))):
					var btn: Button = _buttons[y][x]
					var tween := create_tween()
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color(1, 0.9, 0.3, 0.8)
					sb.set_corner_radius_all(6)
					btn.add_theme_stylebox_override("normal", sb)
					tween.tween_interval(1.0)
					tween.tween_callback(func():
						if not _locked.has(_key(Vector2i(x, y))):
							btn.add_theme_stylebox_override("normal", _style_normal.duplicate())
					)
					return
		break


# ── SHUFFLE ───────────────────────────────────

func _on_shuffle() -> void:
	# Régénère la grille en gardant les mots trouvés
	_generate_grid()
	_build_grid_ui()


# ── HELPERS ───────────────────────────────────

func _key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


func _build_string(a: Vector2i, b: Vector2i) -> String:
	var acc := ""
	for c in _line_cells(a, b):
		acc += _grid[c.y][c.x]
	return acc


func _reverse(s: String) -> String:
	var out := ""
	for i in range(s.length() - 1, -1, -1):
		out += s.substr(i, 1)
	return out


func _line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if a == b:
		out.append(a)
		return out
	var dx := signi(b.x - a.x)
	var dy := signi(b.y - a.y)
	# Valider : horizontal, vertical ou diagonal strict
	if dx != 0 and dy != 0 and absi(b.x - a.x) != absi(b.y - a.y):
		return out
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(steps + 1):
		out.append(Vector2i(a.x + dx * i, a.y + dy * i))
	return out


func _refresh_coins() -> void:
	coins_label.text = "%d 🪙" % _coins


# ── NAVIGATION ────────────────────────────────

func _on_back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)


func _on_level_complete() -> void:
	_level += 1
	_coins += 50
	_refresh_coins()

	# Feedback visuel
	var lbl := Label.new()
	lbl.text = "⭐ NIVEAU TERMINÉ ! ⭐"
	lbl.add_theme_font_size_override("font_size", 36)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.z_index = 100
	add_child(lbl)

	var tween := create_tween()
	tween.tween_property(lbl, "scale", Vector2(1.3, 1.3), 0.2)
	tween.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.15)
	tween.tween_interval(1.0)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tween.tween_callback(lbl.queue_free)
	tween.tween_callback(_load_scene.bind(""))


func _load_scene(scene_path: String) -> void:
	if scene_path.is_empty():
		_load_level(_level)
	else:
		get_tree().change_scene_to_file(scene_path)
