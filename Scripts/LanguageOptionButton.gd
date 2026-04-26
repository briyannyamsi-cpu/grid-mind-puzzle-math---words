extends OptionButton

signal language_changed(locale: String)

func _ready() -> void:
	# Se connecter au TranslationManager
	if TranslationManager:
		TranslationManager.language_changed.connect(_on_language_changed)
	
	# Initialiser le menu des langues
	populate_languages()
	
	# Sélectionner la langue actuelle
	select_current_language()
	
	# Se connecter au signal de sélection
	item_selected.connect(_on_item_selected)

func populate_languages() -> void:
	clear()
	
	var languages = TranslationManager.get_available_languages()
	
	for i in range(languages.size()):
		var lang = languages[i]
		var display_text = "%s %s" % [lang.flag, lang.name]
		add_item(display_text, i)
		set_item_metadata(i, lang.locale)

func select_current_language() -> void:
	var current_locale = TranslationManager.current_locale
	
	for i in range(item_count):
		var locale = get_item_metadata(i)
		if locale == current_locale:
			selected = i
			break

func _on_item_selected(index: int) -> void:
	var locale = get_item_metadata(index)
	if locale != TranslationManager.current_locale:
		TranslationManager.set_language(locale)

func _on_language_changed(locale: String) -> void:
	# Mettre à jour la sélection quand la langue change
	select_current_language()

# Fonction utilitaire pour obtenir le nom de la langue actuelle
func get_current_language_name() -> String:
	return TranslationManager.get_current_language_name()

# Fonction pour vérifier si une langue est sélectionnée
func is_language_selected(locale: String) -> bool:
	return TranslationManager.current_locale == locale
