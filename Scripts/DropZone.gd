extends Panel # Doit correspondre au type de nœud racine de DraggableNumber.tscn

@onready var text_label = $TextLabel

var grid_x: int = 0
var grid_y: int = 0
var is_fixed: bool = false 

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	# On accepte si c'est du texte, pas fixe, et case vide ou "?"
	return typeof(data) == TYPE_STRING and not is_fixed and (text_label.text == "" or text_label.text == "?")

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var main_level = get_tree().current_scene
	
	# Appel au moteur C#
	if main_level.generator.VerifyAnswer(grid_x, grid_y, data):
		# --- SUCCÈS ---
		text_label.text = data
		text_label.add_theme_color_override("font_color", Color.GREEN)
		
		# Feedback visuel
		modulate = Color(0, 1, 0.5)
		var tween = create_tween()
		tween.tween_property(self, "modulate", Color(1, 1, 1), 0.3)
		
		main_level.add_score(15)
		main_level.check_victory()
	else:
		# --- ÉCHEC ---
		main_level.take_damage()
		modulate = Color(1, 0, 0)
		var tween = create_tween()
		tween.tween_property(self, "modulate", Color(1, 1, 1), 0.3)
