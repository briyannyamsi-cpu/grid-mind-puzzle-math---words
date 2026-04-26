extends CanvasLayer

const MAIN_MENU := "res://Scenes/MainMenu.tscn"

@onready var profiles_grid: GridContainer = %ProfilesGrid
@onready var create_dialog: PanelContainer = %CreateProfileDialog
@onready var edit_dialog: PanelContainer = %EditProfileDialog
@onready var confirmation_dialog: PanelContainer = %ConfirmationDialog
@onready var avatar_grid: GridContainer = %AvatarGrid
@onready var edit_avatar_grid: GridContainer = %EditAvatarGrid
@onready var name_input: LineEdit = %NameInput
@onready var edit_name_input: LineEdit = %EditNameInput
@onready var current_avatar_label: Label = %CurrentAvatar
@onready var confirmation_message: Label = %ConfirmationMessage

var _selected_avatar: String = "🎮"
var _editing_profile_id: int = -1
var _profile_to_delete: int = -1

# CORRECTION 1 : référence à ProfileManager via Engine.get_singleton()
var _profile_manager = null


func _ready() -> void:
	if Engine.has_singleton("ProfileManager"):
		_profile_manager = Engine.get_singleton("ProfileManager")
		_profile_manager.profile_created.connect(_on_profile_created)
		_profile_manager.profile_deleted.connect(_on_profile_deleted)
	else:
		push_error("ProfileManager singleton not found.")

	_setup_avatar_grids()
	_refresh_profiles_display()

	%BackBtn.pressed.connect(_on_back_pressed)
	%AddBtn.pressed.connect(_show_create_dialog)
	%CreateBtn.pressed.connect(_on_create_profile)
	%CancelBtn.pressed.connect(_hide_create_dialog)
	%SaveBtn.pressed.connect(_on_save_edit)
	%DeleteBtn.pressed.connect(_on_delete_request)
	%YesBtn.pressed.connect(_on_confirm_delete)
	%NoBtn.pressed.connect(_hide_confirmation)
	# CORRECTION 2 : get_node() peut crasher — utiliser get_node_or_null()
	var cancel_edit: Button = edit_dialog.get_node_or_null("Layout/Buttons/CancelBtn")
	if cancel_edit:
		cancel_edit.pressed.connect(_hide_edit_dialog)


func _setup_avatar_grids() -> void:
	if not _profile_manager:
		return
	var avatars: Array = _profile_manager.AVATARS

	for avatar in avatars:
		var btn := Button.new()
		btn.text = avatar
		btn.custom_minimum_size = Vector2(50, 50)
		# CORRECTION 3 : theme_override_font_sizes/font_size n'est pas une propriété GDScript
		# Il faut utiliser add_theme_font_size_override()
		btn.add_theme_font_size_override("font_size", 28)
		btn.add_theme_stylebox_override("normal", _create_avatar_style(false))
		btn.add_theme_stylebox_override("pressed", _create_avatar_style(true))
		btn.pressed.connect(func(): _on_avatar_selected(avatar, btn))
		avatar_grid.add_child(btn)

	for avatar in avatars:
		var btn := Button.new()
		btn.text = avatar
		btn.custom_minimum_size = Vector2(50, 50)
		btn.add_theme_font_size_override("font_size", 28)
		btn.add_theme_stylebox_override("normal", _create_avatar_style(false))
		btn.add_theme_stylebox_override("pressed", _create_avatar_style(true))
		btn.pressed.connect(func(): _on_edit_avatar_selected(avatar, btn))
		edit_avatar_grid.add_child(btn)


func _create_avatar_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if selected:
		style.bg_color = Color(0, 0.8, 1, 0.6)
		style.border_width_left   = 3
		style.border_width_top    = 3
		style.border_width_right  = 3
		style.border_width_bottom = 3
		style.border_color = Color(0, 0.9, 1, 1)
	else:
		style.bg_color = Color(0.2, 0.25, 0.35, 0.8)
		style.border_width_left   = 2
		style.border_width_top    = 2
		style.border_width_right  = 2
		style.border_width_bottom = 2
		style.border_color = Color(0, 0.7, 0.9, 0.4)
	style.corner_radius_top_left     = 10
	style.corner_radius_top_right    = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left  = 10
	return style


func _refresh_profiles_display() -> void:
	for child in profiles_grid.get_children():
		child.queue_free()

	if not _profile_manager:
		return

	var profiles: Array = _profile_manager.get_all_profiles()
	for profile in profiles:
		profiles_grid.add_child(_create_profile_card(profile))

	if _profile_manager.has_available_slot():
		profiles_grid.add_child(_create_add_profile_card())


func _create_profile_card(profile: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(300, 200)

	var is_current: bool = profile["id"] == _profile_manager.current_profile_id

	var style := StyleBoxFlat.new()
	if is_current:
		style.bg_color = Color(0.15, 0.25, 0.4, 0.9)
		style.border_width_left   = 3
		style.border_width_top    = 3
		style.border_width_right  = 3
		style.border_width_bottom = 3
		style.border_color = Color(0, 0.9, 1, 0.9)
		style.shadow_color = Color(0, 0.9, 1, 0.5)
		style.shadow_size = 8
	else:
		style.bg_color = Color(0.1, 0.15, 0.25, 0.8)
		style.border_width_left   = 2
		style.border_width_top    = 2
		style.border_width_right  = 2
		style.border_width_bottom = 2
		style.border_color = Color(0, 0.7, 0.9, 0.4)
	style.corner_radius_top_left     = 15
	style.corner_radius_top_right    = 15
	style.corner_radius_bottom_right = 15
	style.corner_radius_bottom_left  = 15
	# CORRECTION 4 : theme_override_styles/panel n'est pas une propriété GDScript
	# Il faut utiliser add_theme_stylebox_override()
	card.add_theme_stylebox_override("panel", style)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(layout)

	var avatar_lbl := Label.new()
	avatar_lbl.text = profile.get("avatar", "🎮")
	avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_lbl.add_theme_font_size_override("font_size", 60)
	layout.add_child(avatar_lbl)

	var name_label := Label.new()
	name_label.text = profile.get("name", "Joueur")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1, 1))
	layout.add_child(name_label)

	var stats := Label.new()
	stats.text = "Score: %d" % profile.get("total_score", 0)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 16)
	stats.add_theme_color_override("font_color", Color(0.5, 0.6, 0.7, 1))
	layout.add_child(stats)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	layout.add_child(spacer)

	var btn_container := HBoxContainer.new()
	btn_container.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(btn_container)

	var select_btn := Button.new()
	select_btn.custom_minimum_size = Vector2(120, 40)
	select_btn.add_theme_font_size_override("font_size", 16)

	var btn_style := StyleBoxFlat.new()
	if is_current:
		btn_style.bg_color = Color(0, 0.8, 0.3, 0.8)
		btn_style.border_color = Color(0, 1, 0.4, 0.9)
		select_btn.text = "JOUER"
	else:
		btn_style.bg_color = Color(0, 0.7, 0.9, 0.8)
		btn_style.border_color = Color(0, 0.9, 1, 0.9)
		select_btn.text = "SÉLECTIONNER"
	btn_style.border_width_left   = 2
	btn_style.border_width_top    = 2
	btn_style.border_width_right  = 2
	btn_style.border_width_bottom = 2
	btn_style.corner_radius_top_left     = 10
	btn_style.corner_radius_top_right    = 10
	btn_style.corner_radius_bottom_right = 10
	btn_style.corner_radius_bottom_left  = 10
	btn_style.shadow_color = Color(0, 0.8, 1, 0.4)
	btn_style.shadow_size = 4
	select_btn.add_theme_stylebox_override("normal", btn_style)
	select_btn.pressed.connect(func(): _on_select_profile(profile["id"]))
	btn_container.add_child(select_btn)

	var edit_btn := Button.new()
	edit_btn.custom_minimum_size = Vector2(50, 40)
	edit_btn.text = "✏️"
	edit_btn.add_theme_font_size_override("font_size", 16)
	var edit_style := StyleBoxFlat.new()
	edit_style.bg_color = Color(0.3, 0.35, 0.4, 0.6)
	edit_style.border_width_left   = 2
	edit_style.border_width_top    = 2
	edit_style.border_width_right  = 2
	edit_style.border_width_bottom = 2
	edit_style.border_color = Color(0.5, 0.6, 0.7, 0.6)
	edit_style.corner_radius_top_left     = 10
	edit_style.corner_radius_top_right    = 10
	edit_style.corner_radius_bottom_right = 10
	edit_style.corner_radius_bottom_left  = 10
	edit_btn.add_theme_stylebox_override("normal", edit_style)
	edit_btn.pressed.connect(func(): _show_edit_dialog(profile))
	btn_container.add_child(edit_btn)

	return card


func _create_add_profile_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(300, 200)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.12, 0.5)
	style.border_width_left   = 2
	style.border_width_top    = 2
	style.border_width_right  = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.3, 0.4, 0.5, 0.3)
	style.corner_radius_top_left     = 15
	style.corner_radius_top_right    = 15
	style.corner_radius_bottom_right = 15
	style.corner_radius_bottom_left  = 15
	style.draw_center = false
	card.add_theme_stylebox_override("panel", style)

	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(layout)

	var icon := Label.new()
	icon.text = "➕"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 60)
	icon.add_theme_color_override("font_color", Color(0.3, 0.4, 0.5, 1))
	layout.add_child(icon)

	var text := Label.new()
	text.text = "Nouveau profil"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", Color(0.4, 0.5, 0.6, 1))
	layout.add_child(text)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	layout.add_child(spacer)

	var add_btn := Button.new()
	add_btn.custom_minimum_size = Vector2(150, 45)
	add_btn.text = "CRÉER"
	add_btn.add_theme_font_size_override("font_size", 18)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.3, 0.35, 0.4, 0.6)
	btn_style.border_width_left   = 2
	btn_style.border_width_top    = 2
	btn_style.border_width_right  = 2
	btn_style.border_width_bottom = 2
	btn_style.border_color = Color(0.5, 0.6, 0.7, 0.6)
	btn_style.corner_radius_top_left     = 12
	btn_style.corner_radius_top_right    = 12
	btn_style.corner_radius_bottom_right = 12
	btn_style.corner_radius_bottom_left  = 12
	add_btn.add_theme_stylebox_override("normal", btn_style)
	add_btn.pressed.connect(_show_create_dialog)
	layout.add_child(add_btn)

	return card


# ============== ACTIONS ==============

func _on_select_profile(profile_id: int) -> void:
	if _profile_manager:
		_profile_manager.switch_profile(profile_id)
	_change_scene_with_fade(MAIN_MENU)


func _on_avatar_selected(avatar: String, btn: Button) -> void:
	_selected_avatar = avatar
	current_avatar_label.text = avatar
	for child in avatar_grid.get_children():
		if child is Button:
			child.add_theme_stylebox_override("normal", _create_avatar_style(false))
	btn.add_theme_stylebox_override("normal", _create_avatar_style(true))


func _on_edit_avatar_selected(avatar: String, btn: Button) -> void:
	_selected_avatar = avatar
	for child in edit_avatar_grid.get_children():
		if child is Button:
			child.add_theme_stylebox_override("normal", _create_avatar_style(false))
	btn.add_theme_stylebox_override("normal", _create_avatar_style(true))


func _on_create_profile() -> void:
	if not _profile_manager:
		return
	var pname: String = name_input.text.strip_edges()
	if pname.is_empty():
		pname = "Joueur"
	var profile_id: int = _profile_manager.create_profile(pname, _selected_avatar)
	if profile_id > 0:
		_hide_create_dialog()
		_refresh_profiles_display()


func _on_profile_created(_profile_data: Dictionary) -> void:
	_show_feedback("Profil créé !", Color(0, 1, 0.5))


func _on_profile_deleted(_profile_id: int) -> void:
	_refresh_profiles_display()
	_show_feedback("Profil supprimé", Color(1, 0.4, 0.4))


func _show_create_dialog() -> void:
	if not _profile_manager:
		return
	_selected_avatar = "🎮"
	current_avatar_label.text = _selected_avatar
	name_input.text = "Joueur " + str(_profile_manager.get_profile_count() + 1)
	for child in avatar_grid.get_children():
		if child is Button:
			child.add_theme_stylebox_override("normal", _create_avatar_style(false))
	create_dialog.show()


func _hide_create_dialog() -> void:
	create_dialog.hide()


func _show_edit_dialog(profile: Dictionary) -> void:
	_editing_profile_id = profile["id"]
	edit_name_input.text = profile["name"]
	_selected_avatar = profile.get("avatar", "🎮")
	for child in edit_avatar_grid.get_children():
		if child is Button:
			child.add_theme_stylebox_override("normal", _create_avatar_style(child.text == _selected_avatar))
	edit_dialog.show()


func _hide_edit_dialog() -> void:
	edit_dialog.hide()
	_editing_profile_id = -1


func _on_save_edit() -> void:
	if _editing_profile_id == -1 or not _profile_manager:
		return
	var pname: String = edit_name_input.text.strip_edges()
	if pname.is_empty():
		pname = "Joueur"
	_profile_manager.update_profile(_editing_profile_id, {
		"name": pname,
		"avatar": _selected_avatar
	})
	_hide_edit_dialog()
	_refresh_profiles_display()
	_show_feedback("Profil mis à jour !", Color(0, 0.9, 1))


func _on_delete_request() -> void:
	if _editing_profile_id == -1 or not _profile_manager:
		return
	var profile: Dictionary = _profile_manager.get_profile(_editing_profile_id)
	confirmation_message.text = "Supprimer \"%s\" ?\nToutes les données seront perdues !" % profile.get("name", "ce profil")
	_profile_to_delete = _editing_profile_id
	_hide_edit_dialog()
	confirmation_dialog.show()


func _on_confirm_delete() -> void:
	if _profile_to_delete > 0 and _profile_manager:
		_profile_manager.delete_profile(_profile_to_delete)
	_profile_to_delete = -1
	_hide_confirmation()


func _hide_confirmation() -> void:
	confirmation_dialog.hide()
	_profile_to_delete = -1


func _on_back_pressed() -> void:
	if _profile_manager and _profile_manager.get_profile_count() > 0:
		_change_scene_with_fade(MAIN_MENU)


func _show_feedback(text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(get_viewport().size.x / 2.0 - 100.0, get_viewport().size.y / 2.0 - 50.0)
	lbl.z_index = 200
	add_child(lbl)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 60.0, 0.8)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tween.tween_callback(lbl.queue_free).set_delay(0.8)


func _change_scene_with_fade(scene_path: String) -> void:
	if not FileAccess.file_exists(scene_path):
		push_error("Scene not found: " + scene_path)
		return
	var fade := ColorRect.new()
	fade.anchors_preset = Control.PRESET_FULL_RECT
	fade.color = Color(0, 0, 0, 0)
	fade.z_index = 100
	add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.4)
	tween.tween_callback(_load_scene.bind(scene_path))


func _load_scene(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
