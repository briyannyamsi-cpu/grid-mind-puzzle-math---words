extends Node

signal language_changed(locale: String)

# Langues supportées
const SUPPORTED_LOCALES = ["fr", "en"]
const DEFAULT_LOCALE = "en"

# État actuel
var current_locale: String = ""
var translation_table: Dictionary = {}

# Mapping des locales système vers nos locales supportées
const LOCALE_MAPPING = {
	"fr": "fr",
	"fr_FR": "fr", 
	"fr_CA": "fr",
	"fr_BE": "fr",
	"fr_CH": "fr",
	"en": "en",
	"en_US": "en",
	"en_GB": "en",
	"en_CA": "en",
	"en_AU": "en"
}

func _ready() -> void:
	# Détecter la langue système au démarrage
	detect_system_language()
	# Charger les traductions
	load_translations()
	# Appliquer la langue détectée
	apply_language(current_locale)

func detect_system_language() -> void:
	var system_locale = OS.get_locale()
	print("Locale système détectée: ", system_locale)
	
	# Mapper la locale système vers notre langue supportée
	if system_locale in LOCALE_MAPPING:
		current_locale = LOCALE_MAPPING[system_locale]
	else:
		# Vérifier si la locale commence par une langue supportée
		for supported in SUPPORTED_LOCALES:
			if system_locale.begins_with(supported):
				current_locale = supported
				break
	
	# Si rien n'est trouvé, utiliser la langue par défaut
	if current_locale == "":
		current_locale = DEFAULT_LOCALE
	
	print("Locale sélectionnée: ", current_locale)

func load_translations() -> void:
	# Charger le fichier CSV principal de traductions
	var file = FileAccess.open("res://Data/translations.csv", FileAccess.ModeFlags.READ)
	if file == null:
		push_error("Impossible de charger le fichier translations.csv")
		return
	
	var csv_content = file.get_as_text()
	file.close()
	
	# Parser le CSV
	var lines = csv_content.split("\n")
	if lines.size() < 2:
		push_error("Fichier translations.csv invalide")
		return
	
	# Première ligne = clés
	var keys = lines[0].split(",")
	
	# Initialiser la table de traduction
	for key in keys:
		translation_table[key] = {}
	
	# Parser chaque langue
	for i in range(1, lines.size()):
		var line = lines[i].strip_edges()
		if line == "":
			continue
			
		var values = line.split(",")
		if values.size() != keys.size():
			continue
		
		for j in range(keys.size()):
			var key = keys[j].strip_edges()
			var value = values[j].strip_edges()
			translation_table[key][i-1] = value

func set_language(locale: String) -> void:
	if locale not in SUPPORTED_LOCALES:
		push_warning("Locale non supportée: ", locale)
		return
	
	if current_locale == locale:
		return
	
	current_locale = locale
	apply_language(locale)
	
	# Sauvegarder la préférence
	save_language_preference(locale)
	
	# Émettre le signal
	language_changed.emit(locale)

func apply_language(locale: String) -> void:
	# Mettre à jour la locale de Godot
	TranslationServer.set_locale(locale)
	
	# Notifier tous les nœuds qui ont des traductions
	get_tree().call_group("translatable", "update_translation")

func get_translation(key: String) -> String:
	if key not in translation_table:
		return key
	
	var locale_index = get_locale_index(current_locale)
	if locale_index == -1:
		return key
	
	var translations = translation_table[key]
	if locale_index not in translations:
		return key
	
	return translations[locale_index]

func get_locale_index(locale: String) -> int:
	match locale:
		"fr":
			return 1
		"en":
			return 2
		_:
			return -1

func get_current_language_name() -> String:
	match current_locale:
		"fr":
			return "Français"
		"en":
			return "English"
		_:
			return "Unknown"

func get_available_languages() -> Array[Dictionary]:
	return [
		{"locale": "fr", "name": "Français", "flag": "🇫🇷"},
		{"locale": "en", "name": "English", "flag": "🇺🇸"}
	]

func save_language_preference(locale: String) -> void:
	var config = ConfigFile.new()
	config.set_value("settings", "language", locale)
	config.save("user://settings.cfg")

func load_language_preference() -> String:
	var config = ConfigFile.new()
	var err = config.load("user://settings.cfg")
	if err != OK:
		return ""
	
	return config.get_value("settings", "language", "")

# Fonction utilitaire pour les nœuds translatables
# Renommée en translate_text pour éviter le conflit avec la fonction native tr()
func translate_text(key: String) -> String:
	return get_translation(key)

# Vérifier si une clé existe
func has_translation(key: String) -> bool:
	return key in translation_table

# Obtenir toutes les clés de traduction
func get_all_keys() -> Array[String]:
	var keys: Array[String] = []
	for key in translation_table.keys():
		keys.append(key)
	return keys
