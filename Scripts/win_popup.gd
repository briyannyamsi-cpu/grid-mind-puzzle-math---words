extends CanvasLayer

signal next_level_pressed
signal menu_pressed

@onready var label_points = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LabelPoints
@onready var label_total = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LabelTotal

func setup(points_gagnes: int, score_total: int):
	label_points.text = "+ " + str(points_gagnes) + " POINTS"
	label_total.text = "TOTAL : " + str(score_total).pad_zeros(4)
	
	# Animation d'apparition
	self.offset.y = -500 # Part du haut
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "offset:y", 0, 0.5)

func _on_btn_menu_pressed():
	menu_pressed.emit()
	queue_free()

func _on_btn_suivant_pressed():
	next_level_pressed.emit()
	queue_free()
