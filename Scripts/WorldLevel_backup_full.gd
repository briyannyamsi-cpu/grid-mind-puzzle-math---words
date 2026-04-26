extends Control

## Mots mêlés : mise en page type appli mobile + sélection en ligne (8 directions).

const MAIN_MENU := "res://Scenes/MainMenu.tscn"
const GRID_SIZE := 10
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

@onready var session = GameSession
@onready var word_repo = WordRepository
@onready var ads = AdsManager
@onready var btn_back: Button = $Margin/MainVBox/TopBar/BtnBack
@onready var mistakes_label: Label = $Margin/MainVBox/TopBar/MistakesLabel
@onready var timer_label: Label = $Margin/MainVBox/TopBar/TimerLabel
@onready var level_label: Label = $Margin/MainVBox/TopBar/LevelLabel
@onready var coins_label: Label = $Margin/MainVBox/TopBar/CoinsLabel
@onready var category_label: Label = $Margin/MainVBox/WordBanner/CategoryLabel
@onready var word_flow: FlowContainer = $Margin/MainVBox/WordListScroll/WordFlow
@onready var current_pill: Label = $Margin/MainVBox/CurrentPill
@onready var letter_grid: GridContainer = $Margin/MainVBox/GridPanel/LetterGrid

var _rng := RandomNumberGenerator.new()
var _theme_name := "NATURE"
var _words_pool: PackedStringArray = PackedStringArray([
	"CHAT", "EAU", "ROSE", "MAIN", "LUNE", "NUAGE", "ARBRE", "SOLEIL",
	"PLANETE", "ETOILE", "GALAXIE", "NEON", "CYBER", "ORBIT", "ROBOT", "LASER"
])
var _words: PackedStringArray = PackedStringArray()
var _grid: Array = []
var _buttons: Array = []
var _found_words: Dictionary = {}
var _word_buttons: Dictionary = {}
var _locked_cells: Dictionary = {}

var _dragging := false
var _press_cell := Vector2i(-1, -1)
var _hover_cell := Vector2i(-1, -1)
var _line_colors: Array[Color] = [
	Color(0.45, 0.78, 0.95, 0.55),
	Color(0.45, 0.88, 0.55, 0.55),
	Color(0.98, 0.55, 0.72, 0.55),
	Color(0.98, 0.78, 0.35, 0.55),
]
var _color_idx := 0
var _revive_used := false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _dragging:
			_on_cell_up(0, 0)


func _ready() -> void:
	_rng.randomize()
	btn_back.pressed.connect(_to_menu)
	session.LivesChanged.connect(_on_lives_changed)
	session.TimeChanged.connect(_on_time_changed)
	session.RunEnded.connect(_on_run_ended)
	if not session.IsRunning:
		session.StartRun(180, 3, 3)
	_revive_used = false

	var word_count: int = session.GetWordSearchWordCount()
	_pick_words_for_level(word_count)

	level_label.text = "Niveau " + str(session.GetProgression() + 1)
	category_label.text = _theme_name
	current_pill.visible = false
	_build_word_list()
	_generate_level_until_ok()


func _pick_words_for_level(count: int) -> void:
	_words = PackedStringArray()
	var c := clampi(count, 4, 12)

	if word_repo and bool(word_repo.call("IsLoadedData")):
		var cat := str(word_repo.call("GetRandomCategory"))
		var fetched = word_repo.call("GetRandomWords", cat, c, 3, 10)
		var picked := PackedStringArray()
		for w in fetched:
			picked.append(str(w).to_upper())
		if picked.size() > 0:
			_theme_name = cat
			_words = picked
			return

	# Fallback local si repo indisponible
	_theme_name = "NATURE"
	var local_count := min(c, _words_pool.size())
	var list: Array[String] = []
	for w in _words_pool:
		list.append(str(w).to_upper())
	list.shuffle()
	for i in range(local_count):
		_words.append(list[i])


func _build_word_list() -> void:
	for c in word_flow.get_children():
		c.queue_free()
	_word_buttons.clear()
	for w in _words:
		var b := Button.new()
		b.text = w
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", Color(0.42, 0.42, 0.45))
		word_flow.add_child(b)
		_word_buttons[str(w).to_upper()] = b


func _generate_level_until_ok() -> void:
	for _attempt in range(80):
		if _try_generate_once():
			return
	push_error("WorldLevel: impossible de placer tous les mots.")


func _try_generate_once() -> bool:
	for c in letter_grid.get_children():
		c.queue_free()
	_buttons.clear()
	_found_words.clear()
	_locked_cells.clear()
	_color_idx = 0

	_grid.clear()
	for y in GRID_SIZE:
		var row: Array = []
		for x in GRID_SIZE:
			row.append(".")
		_grid.append(row)

	var sorted: Array[String] = []
	for w in _words:
		sorted.append(str(w).to_upper())
	sorted.sort_custom(func(a, b): return a.length() > b.length())

	for w in sorted:
		if not _try_place_word(w):
			return false

	for y in GRID_SIZE:
		for x in GRID_SIZE:
			if str(_grid[y][x]) == ".":
				const AZ := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
				_grid[y][x] = AZ.substr(_rng.randi_range(0, 25), 1)

	for y in GRID_SIZE:
		_buttons.append([])
		for x in GRID_SIZE:
			var ch: String = str(_grid[y][x])
			var cell := Button.new()
			cell.text = ch
			cell.flat = true
			cell.custom_minimum_size = Vector2(40, 40)
			cell.focus_mode = Control.FOCUS_NONE
			cell.add_theme_font_size_override("font_size", 19)
			cell.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
			var sx := x
			var sy := y
			cell.button_down.connect(_on_cell_down.bind(sx, sy))
			cell.mouse_entered.connect(_on_cell_enter.bind(sx, sy))
			cell.button_up.connect(_on_cell_up.bind(sx, sy))
			letter_grid.add_child(cell)
			_buttons[y].append(cell)

	_apply_default_cell_styles()
	_refresh_coins()
	return true


func _try_place_word(word: String) -> bool:
	var upper := word.to_upper()
	for _t in range(800):
		var d: Vector2i = DIRS[_rng.randi() % DIRS.size()]
		var sx := _rng.randi_range(0, GRID_SIZE - 1)
		var sy := _rng.randi_range(0, GRID_SIZE - 1)
		var ex := sx + d.x * (upper.length() - 1)
		var ey := sy + d.y * (upper.length() - 1)
		if ex < 0 or ex >= GRID_SIZE or ey < 0 or ey >= GRID_SIZE:
			continue
		var ok := true
		for i in upper.length():
			var cx := sx + d.x * i
			var cy := sy + d.y * i
			var cell := str(_grid[cy][cx])
			var letter := upper.substr(i, 1)
			if cell != "." and cell != letter:
				ok = false
				break
		if not ok:
			continue
		for i in upper.length():
			var cx := sx + d.x * i
			var cy := sy + d.y * i
			_grid[cy][cx] = upper.substr(i, 1)
		return true
	return false


func _cell_key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


func _apply_default_cell_styles() -> void:
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			var k := _cell_key(Vector2i(x, y))
			if _locked_cells.has(k):
				continue
			var b: Button = _buttons[y][x]
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 1)
			sb.set_border_width_all(1)
			sb.border_color = Color(0.86, 0.86, 0.9)
			sb.set_corner_radius_all(4)
			b.add_theme_stylebox_override("normal", sb)


func _on_cell_down(x: int, y: int) -> void:
	_dragging = true
	_press_cell = Vector2i(x, y)
	_hover_cell = _press_cell
	current_pill.visible = true
	current_pill.text = _buttons[y][x].text
	_paint_drag_line()


func _on_cell_enter(x: int, y: int) -> void:
	if not _dragging:
		return
	_hover_cell = Vector2i(x, y)
	current_pill.text = _string_along_line(_press_cell, _hover_cell)
	_paint_drag_line()


func _on_cell_up(_x: int, _y: int) -> void:
	if not _dragging:
		return
	_finish_drag()
	_dragging = false
	current_pill.visible = false
	_apply_default_cell_styles()
	_restore_locked_styles()


func _finish_drag() -> void:
	if _press_cell.x < 0:
		return
	var s := _string_along_line(_press_cell, _hover_cell)
	if s.length() < 2:
		return
	var rev := _str_rev(s)
	var matched := ""
	for w in _words:
		var u := str(w).to_upper()
		if _found_words.has(u):
			continue
		if s == u or rev == u:
			matched = u
			break
	if matched == "":
		return
	_found_words[matched] = true
	ScoreManager.AddWordPoints(40)
	_refresh_coins()
	var wb: Node = _word_buttons.get(matched, null)
	if wb is Button:
		(wb as Button).add_theme_color_override("font_color", Color(0.02, 0.02, 0.02))
	var col := _line_colors[_color_idx % _line_colors.size()]
	_color_idx += 1
	for c in _cells_on_line(_press_cell, _hover_cell):
		var k := _cell_key(c)
		_locked_cells[k] = col
		var b: Button = _buttons[c.y][c.x]
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)
	if _found_words.size() >= _words.size():
		session.OnPuzzleWon()
		await get_tree().create_timer(0.7).timeout
		_to_menu()


func _restore_locked_styles() -> void:
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			var k := _cell_key(Vector2i(x, y))
			if not _locked_cells.has(k):
				continue
			var col: Color = _locked_cells[k]
			var b: Button = _buttons[y][x]
			var sb := StyleBoxFlat.new()
			sb.bg_color = col
			sb.set_corner_radius_all(6)
			b.add_theme_stylebox_override("normal", sb)


func _paint_drag_line() -> void:
	_apply_default_cell_styles()
	_restore_locked_styles()
	for c in _cells_on_line(_press_cell, _hover_cell):
		var k := _cell_key(c)
		if _locked_cells.has(k):
			continue
		var b: Button = _buttons[c.y][c.x]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.72, 0.88, 0.98, 0.45)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)


func _str_rev(t: String) -> String:
	var out := ""
	for i in range(t.length() - 1, -1, -1):
		out += t.substr(i, 1)
	return out


func _string_along_line(a: Vector2i, b: Vector2i) -> String:
	var acc := ""
	for c in _cells_on_line(a, b):
		acc += _buttons[c.y][c.x].text
	return acc


func _cells_on_line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if a == b:
		out.append(a)
		return out
	var dx := signi(b.x - a.x)
	var dy := signi(b.y - a.y)
	if dx != 0 and dy != 0:
		if absi(b.x - a.x) != absi(b.y - a.y):
			return out
		var steps := absi(b.x - a.x)
		for i in range(steps + 1):
			out.append(Vector2i(a.x + i * dx, a.y + i * dy))
		return out
	if dx != 0 and dy == 0:
		var sx := mini(a.x, b.x)
		var ex := maxi(a.x, b.x)
		for x in range(sx, ex + 1):
			out.append(Vector2i(x, a.y))
		return out
	if dy != 0 and dx == 0:
		var sy := mini(a.y, b.y)
		var ey := maxi(a.y, b.y)
		for y in range(sy, ey + 1):
			out.append(Vector2i(a.x, y))
	return out


func _refresh_coins() -> void:
	coins_label.text = str(ScoreManager.GetTotalScore()) + "  W"


func _on_lives_changed(lives: int, max_lives: int) -> void:
	var used := max_lives - lives
	mistakes_label.text = "Erreurs : %d/%d" % [used, max_lives]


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


func _to_menu() -> void:
	session.StopRun()
	get_tree().change_scene_to_file(MAIN_MENU)
