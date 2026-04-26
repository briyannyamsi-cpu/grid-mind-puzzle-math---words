# Fonction améliorée display_grid pour afficher les équations complètes
# À intégrer dans MathLevel.gd

func display_grid() -> void:
	if not generator:
		return
		
	grid_data = generator.GetPlayGrid()
	grid_container.columns = grid_data[0].size()
	
	for child in grid_container.get_children():
		child.queue_free()
	
	# Récupérer les informations sur les équations
	var equations_info = _get_equations_info()
	var hole_index = 0
	
	for y in range(grid_data.size()):
		for x in range(grid_data[y].size()):
			var val = grid_data[y][x]
			var cell: Panel = DROPZONE_SCENE.instantiate()
			var txt: Label = cell.get_node("TextLabel")
			
			if val == "HOLE":
				cell.is_fixed = false
				
				# Construire l'équation complète
				var equation_text = ""
				if hole_index < equations_info.size():
					var eq = equations_info[hole_index]
					var op_symbol = _get_operator_symbol(eq["operation"])
					
					# Format: "_ × 7 = 14" ou "5 × _ = 35"
					if eq["hole_position"] == 0:
						equation_text = "_ %s %d = %d" % [op_symbol, eq["b"], eq["result"]]
					else:
						equation_text = "%d %s _ = %d" % [eq["a"], op_symbol, eq["result"]]
					hole_index += 1
				
				txt.text = equation_text if equation_text != "" else "?"
				
				# Adapter la taille de police
				if equation_text.length() > 10:
					txt.add_theme_font_size_override("font_size", 12)
				elif equation_text.length() > 7:
					txt.add_theme_font_size_override("font_size", 14)
				else:
					txt.add_theme_font_size_override("font_size", 16)
				
				cell.add_theme_stylebox_override("panel", _style_hole)
				
				# Stocker les métadonnées pour la vérification
				cell.set_meta("equation", equation_text)
				cell.set_meta("expected_value", str(eq.get("expected", "")))
				
			else:
				cell.is_fixed = true
				txt.text = str(val)
				cell.add_theme_stylebox_override("panel", _style_fixed)
			
			grid_container.add_child(cell)

# Fonction pour récupérer les informations des équations
func _get_equations_info() -> Array:
	var equations = []
	
	if generator and generator.has_method("GetEquations"):
		return generator.GetEquations()
	
	# Fallback: extraire depuis les suggestions et le grid
	var holes = generator.GetSuggestions() if generator.has_method("GetSuggestions") else []
	
	for i in range(holes.size()):
		var hole_val = holes[i]
		
		# Déterminer l'opération et les valeurs basées sur la position dans la grille
		var eq = {
			"a": 0,
			"b": 0,
			"operation": "multiply",
			"result": 0,
			"hole_position": 0,  # 0 = a est inconnu, 1 = b est inconnu
			"expected": hole_val
		}
		
		# Essayer de déduire l'équation depuis le contexte de la grille
		if grid_data.size() > 0:
			var grid_size_y = grid_data.size()
			var grid_size_x = grid_data[0].size()
			
			# Parcourir pour trouver les valeurs connues proches
			for y in range(grid_size_y):
				for x in range(grid_size_x):
					if grid_data[y][x] == "HOLE":
						# Chercher les voisins pour construire l'équation
						var left = x > 0 ? grid_data[y][x - 1] : ""
						var right = x < grid_size_x - 1 ? grid_data[y][x + 1] : ""
						
						if left != "" and left != "HOLE" and right != "" and right != "HOLE":
							# Format: a × b = result
							var a_val = int(left)
							var b_val = int(right)
							eq["a"] = a_val
							eq["b"] = b_val
							eq["result"] = a_val * b_val
							eq["hole_position"] = 0 if a_val == 0 else 1
							break
					
					if eq["result"] != 0:
						break
				if eq["result"] != 0:
					break
		
		equations.append(eq)
	
	return equations

func _get_operator_symbol(op: String) -> String:
	match op:
		"multiply", "*", "×", "x", "X": return "×"
		"divide", "/", "÷": return "÷"
		"add", "+", "plus": return "+"
		"subtract", "-", "minus": return "-"
		"": return "×"  # Default
		_: return "×"
