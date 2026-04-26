extends Node

signal profile_changed(profile_id: int)
signal profile_created(profile_data: Dictionary)
signal profile_deleted(profile_id: int)

const PROFILES_FILE := "user://profiles.cfg"
const MAX_PROFILES := 4

# Données du profil actif
var current_profile_id: int = 0
var profiles: Array[Dictionary] = []

func _ready() -> void:
	load_profiles()
	# Si aucun profil n'existe, créer un profil par défaut
	if profiles.is_empty():
		create_profile("Joueur 1", "🎮")

# ============== GESTION DES PROFILS ==============

func create_profile(profile_name: String, avatar: String = "🎮") -> int:
	if profiles.size() >= MAX_PROFILES:
		push_error("Nombre maximum de profils atteint (" + str(MAX_PROFILES) + ")")
		return -1
	
	var profile_id = _get_next_profile_id()
	var profile_data = {
		"id": profile_id,
		"name": profile_name,
		"avatar": avatar,
		"created_at": Time.get_unix_time_from_system(),
		"last_played": Time.get_unix_time_from_system(),
		"total_score": 0,
		"math_high_score": 0,
		"word_high_score": 0,
		"games_played": 0,
		"settings": {}  # Paramètres spécifiques au profil
	}
	
	profiles.append(profile_data)
	save_profiles()
	
	# Si c'est le premier profil, le sélectionner automatiquement
	if profiles.size() == 1:
		switch_profile(profile_id)
	
	profile_created.emit(profile_data)
	return profile_id

func delete_profile(profile_id: int) -> bool:
	var index = _find_profile_index(profile_id)
	if index == -1:
		return false
	
	# Supprimer les données sauvegardées de ce profil
	_delete_profile_data(profile_id)
	
	profiles.remove_at(index)
	save_profiles()
	
	# Si on a supprimé le profil actif, switcher vers un autre
	if current_profile_id == profile_id:
		if profiles.size() > 0:
			switch_profile(profiles[0]["id"])
		else:
			create_profile("Joueur 1", "🎮")
	
	profile_deleted.emit(profile_id)
	return true

func switch_profile(profile_id: int) -> bool:
	var profile = get_profile(profile_id)
	if profile == null:
		return false
	
	current_profile_id = profile_id
	
	# Mettre à jour le timestamp de dernière connexion
	profile["last_played"] = Time.get_unix_time_from_system()
	save_profiles()
	
	# Charger les paramètres du profil
	_load_profile_settings(profile_id)
	
	profile_changed.emit(profile_id)
	return true

func update_profile(profile_id: int, new_data: Dictionary) -> bool:
	var index = _find_profile_index(profile_id)
	if index == -1:
		return false
	
	# Mettre à jour seulement les champs autorisés
	var allowed_fields = ["name", "avatar"]
	for field in allowed_fields:
		if field in new_data:
			profiles[index][field] = new_data[field]
	
	profiles[index]["last_played"] = Time.get_unix_time_from_system()
	save_profiles()
	return true

# ============== ACCÈS AUX DONNÉES ==============

func get_profile(profile_id: int) -> Dictionary:
	for profile in profiles:
		if profile["id"] == profile_id:
			return profile
	return {}

func get_current_profile() -> Dictionary:
	return get_profile(current_profile_id)

func get_all_profiles() -> Array[Dictionary]:
	return profiles.duplicate()

func get_profile_count() -> int:
	return profiles.size()

func has_available_slot() -> bool:
	return profiles.size() < MAX_PROFILES

# ============== STATISTIQUES DU PROFIL ==============

func add_score(points: int) -> void:
	var profile = get_current_profile()
	if profile.is_empty():
		return
	
	var index = _find_profile_index(current_profile_id)
	profiles[index]["total_score"] += points
	save_profiles()

func update_high_score(mode: String, score: int) -> void:
	var profile = get_current_profile()
	if profile.is_empty():
		return
	
	var index = _find_profile_index(current_profile_id)
	var field = mode + "_high_score"
	
	if score > profiles[index].get(field, 0):
		profiles[index][field] = score
		save_profiles()

func increment_games_played() -> void:
	var profile = get_current_profile()
	if profile.is_empty():
		return
	
	var index = _find_profile_index(current_profile_id)
	profiles[index]["games_played"] += 1
	save_profiles()

# ============== SAUVEGARDE / CHARGEMENT ==============

func save_profiles() -> void:
	var config = ConfigFile.new()
	
	config.set_value("metadata", "version", 1)
	config.set_value("metadata", "current_profile", current_profile_id)
	config.set_value("metadata", "profile_count", profiles.size())
	
	for i in range(profiles.size()):
		var section = "profile_" + str(profiles[i]["id"])
		for key in profiles[i].keys():
			if key != "settings":  # Les settings sont sauvegardés séparément
				config.set_value(section, key, profiles[i][key])
	
	var err = config.save(PROFILES_FILE)
	if err != OK:
		push_error("Erreur sauvegarde profils: " + str(err))

func load_profiles() -> void:
	var config = ConfigFile.new()
	var err = config.load(PROFILES_FILE)
	
	if err != OK:
		return  # Aucun profil existant
	
	current_profile_id = config.get_value("metadata", "current_profile", 0)
	var count = config.get_value("metadata", "profile_count", 0)
	
	profiles.clear()
	
	for i in range(count):
		var section = "profile_" + str(i)
		if not config.has_section(section):
			section = "profile_" + str(i + 1)  # Essayer l'ancien format
			if not config.has_section(section):
				continue
		
		var profile_data = {
			"id": config.get_value(section, "id", i),
			"name": config.get_value(section, "name", "Joueur " + str(i + 1)),
			"avatar": config.get_value(section, "avatar", "🎮"),
			"created_at": config.get_value(section, "created_at", 0),
			"last_played": config.get_value(section, "last_played", 0),
			"total_score": config.get_value(section, "total_score", 0),
			"math_high_score": config.get_value(section, "math_high_score", 0),
			"word_high_score": config.get_value(section, "word_high_score", 0),
			"games_played": config.get_value(section, "games_played", 0),
			"settings": {}
		}
		
		profiles.append(profile_data)
	
	# Charger les settings du profil actuel
	if current_profile_id > 0:
		_load_profile_settings(current_profile_id)

# ============== PARAMÈTRES PAR PROFIL ==============

func _load_profile_settings(profile_id: int) -> void:
	var settings_file = "user://profile_" + str(profile_id) + "_settings.cfg"
	var config = ConfigFile.new()
	
	if config.load(settings_file) == OK:
		# Appliquer les paramètres chargés
		var music_volume = config.get_value("audio", "music_volume", 0.7)
		var _sfx_volume = config.get_value("audio", "sfx_volume", 0.8)
		var language = config.get_value("game", "language", 0)
		
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(music_volume))
		
		match language:
			0: TranslationServer.set_locale("en")
			1: TranslationServer.set_locale("fr")

func save_profile_settings(profile_id: int, settings: Dictionary) -> void:
	var settings_file = "user://profile_" + str(profile_id) + "_settings.cfg"
	var config = ConfigFile.new()
	
	for section in settings.keys():
		for key in settings[section].keys():
			config.set_value(section, key, settings[section][key])
	
	config.save(settings_file)

# ============== SAUVEGARDE DE JEU ==============

func get_save_file_path() -> String:
	return "user://save_profile_" + str(current_profile_id) + ".cfg"

func get_settings_file_path() -> String:
	return "user://profile_" + str(current_profile_id) + "_settings.cfg"

# ============== UTILITAIRES ==============

func _get_next_profile_id() -> int:
	var max_id = 0
	for profile in profiles:
		if profile["id"] > max_id:
			max_id = profile["id"]
	return max_id + 1

func _find_profile_index(profile_id: int) -> int:
	for i in range(profiles.size()):
		if profiles[i]["id"] == profile_id:
			return i
	return -1

func _delete_profile_data(profile_id: int) -> void:
	# Supprimer fichier de sauvegarde
	var save_file = "user://save_profile_" + str(profile_id) + ".cfg"
	var settings_file = "user://profile_" + str(profile_id) + "_settings.cfg"
	
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(save_file)
	
	if FileAccess.file_exists(settings_file):
		DirAccess.remove_absolute(settings_file)

func linear_to_db(linear: float) -> float:
	if linear <= 0:
		return -80.0
	return 20.0 * log(linear) / log(10)

# ============== AVATARS DISPONIBLES ==============

const AVATARS = [
	"🎮", "🧩", "🔢", "📚", "🎯",
	"🚀", "⭐", "🔥", "💎", "🎨",
	"🎭", "🎪", "🎬", "🎸", "🎺",
	"🏆", "🥇", "🥈", "🥉", "🏅"
]

func get_available_avatars() -> Array:
	return AVATARS.duplicate()

func get_avatar_for_profile(profile_id: int) -> String:
	var profile = get_profile(profile_id)
	if profile.is_empty():
		return "🎮"
	return profile.get("avatar", "🎮")
