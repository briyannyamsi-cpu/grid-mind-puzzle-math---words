extends CanvasLayer

signal next_level_pressed
signal menu_pressed

@onready var label_points: Label = $PanelContainer/VBoxContainer/LabelPoints
@onready var label_total: Label = $PanelContainer/VBoxContainer/LabelTotal


func _ready() -> void:
	var btn_menu: Button = $PanelContainer/VBoxContainer/HBoxContainer/BtnMenu
	var btn_next: Button = $PanelContainer/VBoxContainer/HBoxContainer/BtnSuivant
	btn_menu.pressed.connect(_on_btn_menu_pressed)
	btn_next.pressed.connect(_on_btn_suivant_pressed)


func setup(points_gagnes: int, score_total: int) -> void:
	label_points.text = "+ " + str(points_gagnes) + " POINTS"
	label_total.text = "TOTAL : " + str(score_total).pad_zeros(4)

	offset.y = -500
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "offset:y", 0, 0.5)


func _on_btn_menu_pressed() -> void:
	menu_pressed.emit()
	queue_free()


func _on_btn_suivant_pressed() -> void:
	next_level_pressed.emit()
	queue_free()
