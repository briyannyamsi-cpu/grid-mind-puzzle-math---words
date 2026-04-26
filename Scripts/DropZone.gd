extends Panel # Doit correspondre au type de nœud racine de DraggableNumber.tscn

@onready var text_label = $TextLabel

var grid_x: int = 0
var grid_y: int = 0
var is_fixed: bool = false 

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_STRING or is_fixed:
		return false
	var t := str(text_label.text)
	# Trou : vide, joker, ou indice avec trou "_"
	return t.is_empty() or t == "?" or t.contains("_")

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var main_level = get_tree().current_scene
	
	# Vérifications de sécurité
	if not main_level:
		push_error("DropZone: main_level is null")
		return
		
	if not main_level.generator:
		push_error("DropZone: generator is null")
		return
	
	# Appel au moteur C#
	if main_level.generator.VerifyAnswer(grid_x, grid_y, data):
		# --- SUCCÈS ---
		text_label.text = data
		text_label.add_theme_color_override("font_color", Color.GREEN)
		
		# Feedback visuel
		modulate = Color(0, 1, 0.5)
		var tween = create_tween()
		tween.tween_property(self, "modulate", Color(1, 1, 1), 0.3)
		
		if main_level.has_method("consume_suggestion"):
			main_level.consume_suggestion(str(data))
		if main_level.has_method("add_score"):
			main_level.add_score(15)
		if main_level.has_method("check_victory"):
			main_level.check_victory()
		if is_instance_valid(GameAudio):
			GameAudio.play_success()
	else:
		# --- ÉCHEC ---
		if main_level.has_method("take_damage"):
			main_level.take_damage()
		if is_instance_valid(GameAudio):
			GameAudio.play_error()
		modulate = Color(1, 0, 0)
		var tween = create_tween()
		tween.tween_property(self, "modulate", Color(1, 1, 1), 0.3)
