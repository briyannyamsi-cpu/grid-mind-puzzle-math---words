extends Label

func _get_drag_data(_at_position: Vector2) -> Variant:
	# 1. Créer le conteneur principal du fantôme
	var preview_container = Control.new()
	# AJOUTE CETTE LIGNE CRUCIALE :
	preview_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 2. Créer le carré de fond (ColorRect)
	var square_background = ColorRect.new()
	square_background.size = Vector2(60, 60) # Modifie la taille selon tes besoins
	square_background.color = Color("#00e5ff", 0.7) # Le cyan "Cyber" semi-transparent
	
	# CRUCIAL : Le fantôme ne doit pas bloquer la souris !
	square_background.mouse_filter = Control.MOUSE_FILTER_IGNORE 
	
	preview_container.add_child(square_background)

	# 3. Créer le texte du chiffre à l'intérieur
	var number_label = Label.new()
	number_label.text = self.text
	number_label.size = square_background.size
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# Si tu as défini un thème global avec ta police, décommente cette ligne :
	# number_label.theme = self.theme

	square_background.add_child(number_label)

	# 4. Centrer le carré pile sous le curseur
	preview_container.position = -square_background.size / 2.0

	# 5. Dire à Godot d'afficher ce visuel
	set_drag_preview(preview_container)

	# 6. Envoyer la donnée (le texte) à la zone de drop (qui est en C#)
	return self.text
