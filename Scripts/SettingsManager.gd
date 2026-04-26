extends Node

const SETTINGS_FILE := "user://settings.cfg"

# Niveaux de difficulté
enum Difficulty {
	EASY = 0,    # Facile
	MEDIUM = 1,  # Moyen  
	HARD = 2     # Difficile
}

# Configuration par difficulté
const DIFFICULTY_CONFIG = {
	Difficulty.EASY: {
		"math_grid_size": 11,     # Min requis par MathGenerator (équations longueur 6)
		"math_operations": ["multiply"],
		"math_max_number": 10,
		"word_grid_size": 11,     # WordGenerator utilise 11x11 actuellement
		"word_count": 4,
		"word_max_length": 6,
		"time_limit": 300         # 5 minutes
	},
	Difficulty.MEDIUM: {
		"math_grid_size": 13,
		"math_operations": ["multiply", "divide"],
		"math_max_number": 12,
		"word_grid_size": 11,
		"word_count": 6,
		"word_max_length": 8,
		"time_limit": 240         # 4 minutes
	},
	Difficulty.HARD: {
		"math_grid_size": 15,
		"math_operations": ["multiply", "divide", "add", "subtract"],
		"math_max_number": 15,
		"word_grid_size": 11,
		"word_count": 8,
		"word_max_length": 10,
		"time_limit": 180         # 3 minutes
	}
}

func _ready() -> void:
	_load_and_apply_settings()

func _load_and_apply_settings() -> void:
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_FILE)
	
	if err != OK:
		return
	
	# Apply language
	var language = config.get_value("game", "language", 0)
	match language:
		0: TranslationServer.set_locale("en")
		1: TranslationServer.set_locale("fr")
		_: TranslationServer.set_locale("en")
	
	# Apply difficulty settings
	var difficulty = get_setting("game", "difficulty", Difficulty.MEDIUM)
	apply_difficulty(difficulty)

func get_setting(section: String, key: String, default = null):
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_FILE)
	if err != OK:
		return default
	return config.get_value(section, key, default)

func set_setting(section: String, key: String, value) -> void:
	var config = ConfigFile.new()
	config.load(SETTINGS_FILE)
	config.set_value(section, key, value)
	config.save(SETTINGS_FILE)

func linear_to_db(linear: float) -> float:
	if linear <= 0:
		return -80.0
	return 20.0 * log(linear) / log(10)

# ============== GESTION DE LA DIFFICULTÉ ==============

func get_difficulty() -> int:
	return get_setting("game", "difficulty", Difficulty.MEDIUM)

func set_difficulty(difficulty: int) -> void:
	set_setting("game", "difficulty", difficulty)
	apply_difficulty(difficulty)

func apply_difficulty(difficulty: int) -> void:
	var config = DIFFICULTY_CONFIG.get(difficulty, DIFFICULTY_CONFIG[Difficulty.MEDIUM])
	
	# Stocker temporairement les valeurs pour les niveaux
	_current_difficulty = difficulty
	_current_config = config

func get_difficulty_config() -> Dictionary:
	var difficulty = get_difficulty()
	return DIFFICULTY_CONFIG.get(difficulty, DIFFICULTY_CONFIG[Difficulty.MEDIUM])

func get_difficulty_name() -> String:
	var difficulty = get_difficulty()
	match difficulty:
		Difficulty.EASY: return "FACILE"
		Difficulty.MEDIUM: return "MOYEN"
		Difficulty.HARD: return "DIFFICILE"
		_: return "MOYEN"

# Variables temporaires pour la configuration actuelle
var _current_difficulty: int = Difficulty.MEDIUM
var _current_config: Dictionary = DIFFICULTY_CONFIG[Difficulty.MEDIUM]

# ============== COULEURS UI ==============

func apply_ui_color(color_name: String) -> void:
	var accent_color: Color
	match color_name:
		"cyan": accent_color = Color(0, 0.9, 1, 1)
		"green": accent_color = Color(0, 1, 0.5, 1)
		"orange": accent_color = Color(1, 0.6, 0, 1)
		"purple": accent_color = Color(0.8, 0.2, 1, 1)
		"yellow": accent_color = Color(1, 0.9, 0, 1)
		_: accent_color = Color(0, 0.9, 1, 1)
	
	# Notifier tous les éléments UI de la couleur
	print("Accent color applied: ", color_name, " -> ", accent_color)
	
	# Émettre un signal pour les éléments qui écoutent
	# (peut être implémenté si besoin)
