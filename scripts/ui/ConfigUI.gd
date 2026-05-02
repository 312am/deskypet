extends Control
class_name ConfigUI

const STATES: Array[String] = ["idle", "walk", "run", "click", "drag", "sleep"]
const AREA_MODES: Array[String] = ["auto", "manual", "multiple"]

var _pet_manager: PetManager
var _save_load_manager: SaveLoadManager
var _selected_pet_id: String = ""
var _selected_sprite_state: String = "idle"
var _current_atlas_path: String = ""
var _loading: bool = false

var _panel: PanelContainer
var _pet_list: OptionButton
var _name_edit: LineEdit
var _pos_x: SpinBox
var _pos_y: SpinBox
var _ground_offset: SpinBox
var _sprite_scale: SpinBox
var _decision_interval: SpinBox
var _prob_idle: SpinBox
var _prob_walk: SpinBox
var _prob_run: SpinBox
var _area_mode: OptionButton
var _area_list: OptionButton
var _area_pet_selector: OptionButton
var _area_summary: Label
var _rect_x: SpinBox
var _rect_y: SpinBox
var _rect_w: SpinBox
var _rect_h: SpinBox
var _multi_rects: LineEdit
var _state_selector: OptionButton
var _manual_state: OptionButton
var _atlas_path_label: Label
var _atlas_preview: TextureRect
var _frame_preview: TextureRect
var _crop_info: Label
var _frame_w: SpinBox
var _frame_h: SpinBox
var _offset_x: SpinBox
var _offset_y: SpinBox
var _crop_inset: SpinBox
var _draw_offset_x: SpinBox
var _draw_offset_y: SpinBox
var _anim_row: SpinBox
var _anim_start_col: SpinBox
var _anim_frame_count: SpinBox
var _preview_frame: SpinBox
var _anim_fps: SpinBox
var _anim_durations: Array = []
var _animation_status: Label
var _state_map_label: Label
var _pet_status: Label
var _area_pick_hint: Label
var _file_dialog: FileDialog
var _area_picking: bool = false
var _area_dragging: bool = false
var _area_pick_start: Vector2 = Vector2.ZERO
var _area_pick_end: Vector2 = Vector2.ZERO
var _selected_area_id: String = "desktop"


func setup(pet_manager: PetManager, save_load_manager: SaveLoadManager) -> void:
	_pet_manager = pet_manager
	_save_load_manager = save_load_manager
	_pet_manager.pets_changed.connect(refresh)
	_pet_manager.areas_changed.connect(refresh)


func _ready() -> void:
	_build_ui()


func _input(event: InputEvent) -> void:
	if not _area_picking:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_cancel_area_pick()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not _area_picking:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_area_dragging = true
			_area_pick_start = event.position
			_area_pick_end = event.position
			queue_redraw()
		else:
			_area_pick_end = event.position
			_finish_area_pick()
		get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion and _area_dragging:
		_area_pick_end = event.position
		queue_redraw()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not _area_picking:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.22), true)
	if _area_dragging:
		var rect: Rect2 = _get_picked_area_rect()
		draw_rect(rect, Color(0.16, 0.8, 0.65, 0.22), true)
		draw_rect(rect, Color(0.16, 0.95, 0.75, 1.0), false, 3.0)


func refresh() -> void:
	if _pet_manager == null:
		return

	_loading = true
	_pet_list.clear()
	var pets: Array[Pet] = _pet_manager.get_pets()
	for index in range(pets.size()):
		var pet: Pet = pets[index]
		_pet_list.add_item("%s (%s)" % [pet.display_name, pet.pet_id])
		_pet_list.set_item_metadata(index, pet.pet_id)

	if pets.is_empty():
		_selected_pet_id = ""
		_loading = false
		return

	if _selected_pet_id.is_empty() or _pet_manager.get_pet_by_id(_selected_pet_id) == null:
		_selected_pet_id = pets.front().pet_id

	for index in range(_pet_list.get_item_count()):
		if str(_pet_list.get_item_metadata(index)) == _selected_pet_id:
			_pet_list.select(index)
			break

	_refresh_area_controls()
	_populate_fields()
	_loading = false


func open_for_pet(pet_id: String) -> void:
	_selected_pet_id = pet_id
	_panel.visible = true
	refresh()


func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	top_bar.offset_left = -300
	top_bar.offset_top = -52
	top_bar.offset_right = -12
	top_bar.offset_bottom = -12
	add_child(top_bar)

	var config_button: Button = Button.new()
	config_button.text = "Cfg"
	config_button.tooltip_text = "Abrir configuracion"
	config_button.pressed.connect(_toggle_panel)
	top_bar.add_child(config_button)

	var pick_area_button: Button = Button.new()
	pick_area_button.text = "Area"
	pick_area_button.tooltip_text = "Designar area caminable"
	pick_area_button.pressed.connect(_on_pick_area_pressed)
	top_bar.add_child(pick_area_button)

	var exit_button: Button = Button.new()
	exit_button.text = "Salir"
	exit_button.tooltip_text = "Salir de la app"
	exit_button.pressed.connect(_on_exit_pressed)
	top_bar.add_child(exit_button)

	_area_pick_hint = Label.new()
	_area_pick_hint.visible = false
	_area_pick_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area_pick_hint.position = Vector2(24, 24)
	_area_pick_hint.text = "Arrastra para definir el area caminable. Esc cancela."
	_area_pick_hint.add_theme_color_override("font_color", Color.WHITE)
	_area_pick_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_area_pick_hint.add_theme_constant_override("outline_size", 4)
	add_child(_area_pick_hint)

	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.position = Vector2(12, 56)
	_panel.custom_minimum_size = Vector2(560, 660)
	add_child(_panel)

	var panel_root: VBoxContainer = VBoxContainer.new()
	panel_root.add_theme_constant_override("separation", 8)
	_panel.add_child(panel_root)

	var title: Label = Label.new()
	title.text = "DeskyPet"
	panel_root.add_child(title)

	panel_root.add_child(_help_text("Flujo: mascota -> PNG -> corte -> probar."))

	var tabs: TabContainer = TabContainer.new()
	tabs.custom_minimum_size = Vector2(500, 540)
	panel_root.add_child(tabs)

	var pet_root: VBoxContainer = _tab_page(tabs, "Mascota")
	var animation_root: VBoxContainer = _tab_page(tabs, "Sprite")
	var behavior_root: VBoxContainer = _tab_page(tabs, "Movimiento")
	var area_root: VBoxContainer = _tab_page(tabs, "Area")

	pet_root.add_child(_help_text("Crea, nombra y ubica."))
	_pet_list = OptionButton.new()
	_pet_list.item_selected.connect(_on_pet_selected)
	pet_root.add_child(_labeled("Mascota seleccionada", _pet_list))

	var pet_buttons: HBoxContainer = HBoxContainer.new()
	pet_root.add_child(pet_buttons)
	pet_buttons.add_child(_button("+ Mascota", _on_add_pet_pressed))
	pet_buttons.add_child(_button("Eliminar", _on_delete_pet_pressed))
	pet_buttons.add_child(_button("Centrar", _on_center_pet_pressed))

	_name_edit = LineEdit.new()
	pet_root.add_child(_labeled("Nombre", _name_edit))

	_pos_x = _number_box(-10000, 10000, 1)
	_pos_y = _number_box(-10000, 10000, 1)
	pet_root.add_child(_two_fields("Posicion X/Y", _pos_x, _pos_y))

	_ground_offset = _number_box(-500, 500, 1)
	pet_root.add_child(_labeled("Offset Y suelo", _ground_offset))

	_sprite_scale = _number_box(0.25, 8, 0.25)
	pet_root.add_child(_labeled("Escala", _sprite_scale))

	_manual_state = OptionButton.new()
	for state in STATES:
		_manual_state.add_item(state)
	pet_root.add_child(_labeled("Estado", _manual_state))
	pet_root.add_child(_button("Probar", _on_test_manual_state_pressed))
	_pet_status = Label.new()
	_pet_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pet_root.add_child(_pet_status)

	behavior_root.add_child(_help_text("Decision automatica."))
	_decision_interval = _number_box(0.2, 120, 0.1)
	behavior_root.add_child(_labeled("Cada seg.", _decision_interval))

	_prob_idle = _number_box(0, 100, 1)
	_prob_walk = _number_box(0, 100, 1)
	_prob_run = _number_box(0, 100, 1)
	behavior_root.add_child(_three_fields("Idle / Walk / Run", _prob_idle, _prob_walk, _prob_run))

	area_root.add_child(_help_text("Limites y suelo. Usa Dibujar para marcarlo con el mouse."))
	area_root.add_child(_section_title("Areas designadas"))
	_area_list = OptionButton.new()
	_area_list.item_selected.connect(_on_area_selected)
	area_root.add_child(_labeled("Area", _area_list))

	_area_summary = Label.new()
	_area_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	area_root.add_child(_area_summary)

	_area_pet_selector = OptionButton.new()
	area_root.add_child(_labeled("Mascota para agregar", _area_pet_selector))

	var area_buttons: HBoxContainer = HBoxContainer.new()
	area_root.add_child(area_buttons)
	area_buttons.add_child(_button("Agregar mascota", _on_assign_pet_to_area_pressed))
	area_buttons.add_child(_button("Borrar area", _on_delete_area_pressed))
	area_buttons.add_child(_button("Dibujar area", _on_pick_area_pressed))

	area_root.add_child(_section_title("Ajuste manual"))
	_area_mode = OptionButton.new()
	for mode in AREA_MODES:
		_area_mode.add_item(mode)
	area_root.add_child(_labeled("Modo", _area_mode))

	_rect_x = _number_box(-10000, 10000, 1)
	_rect_y = _number_box(-10000, 10000, 1)
	_rect_w = _number_box(1, 10000, 1)
	_rect_h = _number_box(1, 10000, 1)
	area_root.add_child(_four_fields("Rect X/Y/W/H", _rect_x, _rect_y, _rect_w, _rect_h))

	_multi_rects = LineEdit.new()
	_multi_rects.placeholder_text = "x,y,w,h;x,y,w,h"
	area_root.add_child(_labeled("Rectangulos multiples", _multi_rects))

	animation_root.add_child(_help_text("Pasos: 1 Estado, 2 Cargar PNG, 3 Auto XML, 4 Fila/Col, 5 Aplicar."))
	animation_root.add_child(_section_title("1 Estado + PNG"))
	_state_selector = OptionButton.new()
	for state in STATES:
		_state_selector.add_item(state)
	_state_selector.item_selected.connect(_on_sprite_state_selected)
	animation_root.add_child(_labeled("Estado", _state_selector))
	_state_map_label = Label.new()
	_state_map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animation_root.add_child(_state_map_label)
	_atlas_path_label = Label.new()
	_atlas_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animation_root.add_child(_labeled("PNG", _atlas_path_label))
	var atlas_buttons: HBoxContainer = HBoxContainer.new()
	animation_root.add_child(atlas_buttons)
	atlas_buttons.add_child(_button("Cargar PNG", _on_load_atlas_pressed))
	atlas_buttons.add_child(_button("Auto desde XML", _on_auto_animdata_pressed))

	animation_root.add_child(_section_title("2 Vista"))
	_atlas_preview = TextureRect.new()
	_atlas_preview.custom_minimum_size = Vector2(360, 160)
	_atlas_preview.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_atlas_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	animation_root.add_child(_labeled("Atlas", _atlas_preview))

	_frame_preview = TextureRect.new()
	_frame_preview.custom_minimum_size = Vector2(120, 120)
	_frame_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	animation_root.add_child(_labeled("Frame", _frame_preview))

	_crop_info = Label.new()
	_crop_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animation_root.add_child(_crop_info)

	animation_root.add_child(_section_title("3 Corte"))
	_frame_w = _number_box(1, 1024, 1)
	_frame_h = _number_box(1, 1024, 1)
	animation_root.add_child(_two_fields("Frame W/H", _frame_w, _frame_h))
	_connect_animation_spinboxes(_frame_w, _frame_h)

	_offset_x = _number_box(0, 10000, 1)
	_offset_y = _number_box(0, 10000, 1)
	animation_root.add_child(_two_fields("Inicio X/Y", _offset_x, _offset_y))
	_connect_animation_spinboxes(_offset_x, _offset_y)

	_crop_inset = _number_box(0, 16, 1)
	animation_root.add_child(_labeled("Borde limpio", _crop_inset))
	_crop_inset.value_changed.connect(_on_animation_number_changed)

	_draw_offset_x = _number_box(-256, 256, 1)
	_draw_offset_y = _number_box(-256, 256, 1)
	animation_root.add_child(_two_fields("Mover X/Y", _draw_offset_x, _draw_offset_y))

	_anim_row = _number_box(0, 512, 1)
	_anim_start_col = _number_box(0, 512, 1)
	animation_root.add_child(_two_fields("Fila / Col", _anim_row, _anim_start_col))
	_connect_animation_spinboxes(_anim_row, _anim_start_col)

	_anim_frame_count = _number_box(1, 512, 1)
	_anim_fps = _number_box(0.1, 60, 0.1)
	animation_root.add_child(_two_fields("Frames / FPS", _anim_frame_count, _anim_fps))
	_connect_animation_spinboxes(_anim_frame_count, _anim_fps)

	_preview_frame = _number_box(0, 511, 1)
	animation_root.add_child(_labeled("Ver frame", _preview_frame))
	_preview_frame.value_changed.connect(_on_animation_number_changed)

	animation_root.add_child(_section_title("4 OK"))
	var animation_buttons: HBoxContainer = HBoxContainer.new()
	animation_root.add_child(animation_buttons)
	animation_buttons.add_child(_button("Aplicar", _on_apply_animation_pressed))
	animation_buttons.add_child(_button("Probar", _on_test_selected_animation_pressed))
	_animation_status = Label.new()
	_animation_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animation_root.add_child(_animation_status)

	var action_buttons: HBoxContainer = HBoxContainer.new()
	panel_root.add_child(action_buttons)
	action_buttons.add_child(_button("Aplicar cambios", _on_apply_pressed))
	action_buttons.add_child(_button("Guardar", _on_save_pressed))
	action_buttons.add_child(_button("Salir app", _on_exit_pressed))

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.png ; PNG", "*.jpg, *.jpeg ; JPEG", "*.webp ; WebP"])
	_file_dialog.file_selected.connect(_on_sprite_file_selected)
	add_child(_file_dialog)


func _populate_fields() -> void:
	var pet: Pet = _pet_manager.get_pet_by_id(_selected_pet_id)
	if pet == null:
		return

	var config: Dictionary = pet.get_config()
	_name_edit.text = str(config.get("name", "Mascota"))
	var position_data: Dictionary = config.get("position", {}) as Dictionary
	var probabilities: Dictionary = config.get("probabilities", {}) as Dictionary
	_pos_x.value = float(position_data.get("x", 0.0))
	_pos_y.value = float(position_data.get("y", 0.0))
	_ground_offset.value = float(config.get("ground_offset_y", 0.0))
	_sprite_scale.value = float(config.get("sprite_scale", 2.0))
	_decision_interval.value = float(config.get("decision_interval", 5.0))
	_prob_idle.value = float(probabilities.get("idle", 60.0))
	_prob_walk.value = float(probabilities.get("walk", 30.0))
	_prob_run.value = float(probabilities.get("run", 10.0))

	var walk_area: Dictionary = config.get("walk_area", {}) as Dictionary
	_select_option_by_text(_area_mode, str(walk_area.get("mode", "manual")))
	var manual_rect: Dictionary = walk_area.get("manual_rect", {}) as Dictionary
	_rect_x.value = float(manual_rect.get("x", 0.0))
	_rect_y.value = float(manual_rect.get("y", 0.0))
	_rect_w.value = float(manual_rect.get("w", 100.0))
	_rect_h.value = float(manual_rect.get("h", 100.0))
	_multi_rects.text = _rects_to_text(walk_area.get("rects", []))

	_select_option_by_text(_manual_state, str(config.get("active_state", "idle")))
	_pet_status.text = "Estado activo: %s | Posicion: %.0f, %.0f" % [str(config.get("active_state", "idle")), float(position_data.get("x", 0.0)), float(position_data.get("y", 0.0))]
	_update_atlas_fields(pet, config)


func _collect_patch() -> Dictionary:
	return {
		"name": _name_edit.text,
		"position": {"x": _pos_x.value, "y": _pos_y.value},
		"ground_offset_y": _ground_offset.value,
		"sprite_scale": _sprite_scale.value,
		"decision_interval": _decision_interval.value,
		"probabilities": {
			"idle": _prob_idle.value,
			"walk": _prob_walk.value,
			"run": _prob_run.value,
		},
		"active_state": _manual_state.get_item_text(_manual_state.selected),
		"walk_area": {
			"mode": _area_mode.get_item_text(_area_mode.selected),
			"manual_rect": {"x": _rect_x.value, "y": _rect_y.value, "w": _rect_w.value, "h": _rect_h.value},
			"rects": _text_to_rects(_multi_rects.text),
		},
	}


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		refresh()


func _on_pet_selected(index: int) -> void:
	if _loading:
		return
	_selected_pet_id = str(_pet_list.get_item_metadata(index))
	refresh()


func _on_add_pet_pressed() -> void:
	var pet: Pet = _pet_manager.add_pet({})
	_selected_pet_id = pet.pet_id
	refresh()


func _on_delete_pet_pressed() -> void:
	if not _selected_pet_id.is_empty():
		_pet_manager.remove_pet(_selected_pet_id)
		_selected_pet_id = ""
		refresh()


func _on_center_pet_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	_pet_manager.center_pet(_selected_pet_id)
	refresh()


func _on_pick_area_pressed() -> void:
	_area_picking = true
	_area_dragging = false
	_area_pick_start = Vector2.ZERO
	_area_pick_end = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	_area_pick_hint.visible = true
	_area_pick_hint.text = "Arrastra para definir el area caminable. Esc cancela."
	move_to_front()
	queue_redraw()


func _on_area_selected(index: int) -> void:
	if _loading:
		return
	_selected_area_id = str(_area_list.get_item_metadata(index))
	_update_area_summary()


func _on_assign_pet_to_area_pressed() -> void:
	if _area_pet_selector.get_item_count() == 0:
		return
	var pet_id: String = str(_area_pet_selector.get_item_metadata(_area_pet_selector.selected))
	_pet_manager.assign_pet_to_area(pet_id, _selected_area_id)
	_selected_pet_id = pet_id
	refresh()


func _on_delete_area_pressed() -> void:
	if _selected_area_id == "desktop":
		_update_area_summary()
		return
	_pet_manager.remove_area(_selected_area_id)
	_selected_area_id = "desktop"
	refresh()


func _on_apply_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	_pet_manager.update_pet_config(_selected_pet_id, _collect_patch())
	refresh()


func _on_test_manual_state_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	var state_name: String = _manual_state.get_item_text(_manual_state.selected)
	_pet_manager.center_pet(_selected_pet_id)
	if _pet_manager.set_pet_state(_selected_pet_id, state_name):
		_pet_status.text = "Probando estado: %s" % state_name
	else:
		_pet_status.text = "No existe animacion para el estado: %s" % state_name
	refresh()


func _on_save_pressed() -> void:
	_on_apply_pressed()
	_pet_manager.save_all()


func _on_exit_pressed() -> void:
	if _pet_manager != null:
		_pet_manager.save_all()
	get_tree().quit()


func _on_sprite_state_selected(index: int) -> void:
	_selected_sprite_state = _state_selector.get_item_text(index)
	var pet: Pet = _pet_manager.get_pet_by_id(_selected_pet_id)
	if pet != null:
		_update_atlas_fields(pet, pet.get_config())


func _on_animation_number_changed(_value: float) -> void:
	if _loading:
		return
	_update_frame_preview()


func _on_load_atlas_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	_file_dialog.popup_centered(Vector2i(800, 520))


func _on_sprite_file_selected(path: String) -> void:
	_current_atlas_path = path
	_atlas_path_label.text = path
	_update_atlas_preview(path)
	_update_frame_preview()
	_try_fill_fields_from_animdata(path)
	_animation_status.text = "PNG vinculado temporalmente a '%s'. Presiona Aplicar para guardarlo." % _selected_sprite_state


func _on_apply_animation_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	var animation: Dictionary = {
		"atlas_path": _current_atlas_path,
		"frame_w": int(_frame_w.value),
		"frame_h": int(_frame_h.value),
		"offset_x": int(_offset_x.value),
		"offset_y": int(_offset_y.value),
		"crop_inset": int(_crop_inset.value),
		"draw_offset_x": int(_draw_offset_x.value),
		"draw_offset_y": int(_draw_offset_y.value),
		"row": int(_anim_row.value),
		"start_col": int(_anim_start_col.value),
		"frame_count": int(_anim_frame_count.value),
		"fps": float(_anim_fps.value),
	}
	if _anim_durations.size() == int(_anim_frame_count.value):
		animation["durations"] = _anim_durations.duplicate(true)
	var applied: bool = _pet_manager.set_pet_state_animation(_selected_pet_id, _selected_sprite_state, animation)
	if applied:
		_pet_manager.center_pet(_selected_pet_id)
		_pet_manager.set_pet_state(_selected_pet_id, _selected_sprite_state)
	else:
		_animation_status.text = "No se aplico: revisa atlas, offset, tamano, fila, columna y cantidad de frames."
	refresh()
	if applied:
		_animation_status.text = "Animacion aplicada. Si no se ve, revisa que la mascota tenga este estado forzado o que el comportamiento pueda elegirlo."


func _on_test_selected_animation_pressed() -> void:
	if _selected_pet_id.is_empty():
		return
	_pet_manager.center_pet(_selected_pet_id)
	if _pet_manager.set_pet_state(_selected_pet_id, _selected_sprite_state):
		_animation_status.text = "Probando estado: %s. La mascota fue centrada." % _selected_sprite_state
	else:
		_animation_status.text = "No existe animacion aplicada para: %s" % _selected_sprite_state
	refresh()


func _on_auto_animdata_pressed() -> void:
	var pet: Pet = _pet_manager.get_pet_by_id(_selected_pet_id)
	if pet == null:
		return
	var atlas_path: String = _current_atlas_path
	if not _try_fill_fields_from_animdata(atlas_path):
		_animation_status.text = "No pude encontrar datos compatibles en AnimData.xml para este atlas/estado."


func _update_atlas_fields(pet: Pet, config: Dictionary) -> void:
	var animation: Dictionary = pet.get_state_animation(_selected_sprite_state)
	var atlas_path: String = str(animation.get("atlas_path", config.get("atlas_path", "")))
	_current_atlas_path = atlas_path
	_atlas_path_label.text = atlas_path if not atlas_path.is_empty() else "(sin atlas cargado)"
	_update_atlas_preview(atlas_path)
	_update_state_map_label(config)

	var frame_size: Vector2 = Vector2(32, 32)
	if animation.has("frame_size"):
		frame_size = animation["frame_size"] as Vector2
	_frame_w.value = float(animation.get("frame_w", frame_size.x))
	_frame_h.value = float(animation.get("frame_h", frame_size.y))
	_offset_x.value = float(animation.get("offset_x", 0))
	_offset_y.value = float(animation.get("offset_y", 0))
	_crop_inset.value = float(animation.get("crop_inset", 0))
	_draw_offset_x.value = float(animation.get("draw_offset_x", 0))
	_draw_offset_y.value = float(animation.get("draw_offset_y", 0))
	_anim_row.value = float(animation.get("row", 0))
	_anim_start_col.value = float(animation.get("start_col", 0))
	_anim_frame_count.value = float(animation.get("frame_count", 1))
	_anim_fps.value = float(animation.get("fps", 8.0))
	_anim_durations = (animation.get("durations", []) as Array).duplicate(true)
	_preview_frame.value = 0
	_update_frame_preview()


func _update_state_map_label(config: Dictionary) -> void:
	var animations: Dictionary = config.get("animations", {}) as Dictionary
	var parts: Array[String] = []
	for state in STATES:
		if not animations.has(state):
			continue
		var animation: Dictionary = animations[state] as Dictionary
		var path: String = str(animation.get("atlas_path", config.get("atlas_path", "")))
		var file_name: String = path.get_file() if not path.is_empty() else "(sin PNG)"
		parts.append("%s -> %s" % [state, file_name])
	if parts.is_empty():
		_state_map_label.text = "Estados configurados: ninguno aun."
	else:
		_state_map_label.text = "Estados configurados: " + " | ".join(parts)


func _update_atlas_preview(atlas_path: String) -> void:
	_atlas_preview.texture = null
	if atlas_path.is_empty() or not FileAccess.file_exists(atlas_path):
		return

	var image: Image = Image.new()
	var error: Error = image.load(atlas_path)
	if error != OK:
		return
	_atlas_preview.texture = ImageTexture.create_from_image(image)


func _update_frame_preview() -> void:
	_frame_preview.texture = null
	_crop_info.text = ""

	var pet: Pet = _pet_manager.get_pet_by_id(_selected_pet_id)
	if pet == null:
		return

	var atlas_path: String = _current_atlas_path
	if atlas_path.is_empty() or not FileAccess.file_exists(atlas_path):
		_crop_info.text = "Carga un atlas para ver el frame seleccionado."
		return

	var frame_w: int = maxi(1, int(_frame_w.value))
	var frame_h: int = maxi(1, int(_frame_h.value))
	var offset_x: int = maxi(0, int(_offset_x.value))
	var offset_y: int = maxi(0, int(_offset_y.value))
	var crop_inset: int = maxi(0, int(_crop_inset.value))
	var start_col: int = maxi(0, int(_anim_start_col.value))
	var preview_frame: int = clampi(int(_preview_frame.value), 0, maxi(0, int(_anim_frame_count.value) - 1))
	var row: int = maxi(0, int(_anim_row.value))
	var crop_rect: Rect2i = Rect2i(
		offset_x + (start_col + preview_frame) * frame_w + crop_inset,
		offset_y + row * frame_h + crop_inset,
		maxi(1, frame_w - crop_inset * 2),
		maxi(1, frame_h - crop_inset * 2)
	)

	var image: Image = Image.new()
	var error: Error = image.load(atlas_path)
	if error != OK:
		_crop_info.text = "No se pudo cargar el atlas para preview."
		return

	var image_rect: Rect2i = Rect2i(Vector2i.ZERO, image.get_size())
	if not image_rect.encloses(crop_rect):
		_crop_info.text = "Preview fuera del atlas: x=%s y=%s w=%s h=%s" % [crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y]
		return

	var frame_image: Image = Image.create(crop_rect.size.x + 2, crop_rect.size.y + 2, false, Image.FORMAT_RGBA8)
	frame_image.fill(Color(0, 0, 0, 0))
	frame_image.blit_rect(image, crop_rect, Vector2i(1, 1))
	_draw_preview_border(frame_image, Color(1.0, 0.24, 0.12, 1.0))
	_frame_preview.texture = ImageTexture.create_from_image(frame_image)
	_crop_info.text = "Frame %s | Recorte: x=%s y=%s w=%s h=%s" % [preview_frame, crop_rect.position.x, crop_rect.position.y, crop_rect.size.x, crop_rect.size.y]


func _refresh_area_controls() -> void:
	if _pet_manager == null or _area_list == null:
		return

	_area_list.clear()
	var areas: Array[Dictionary] = _pet_manager.get_areas()
	if areas.is_empty():
		_selected_area_id = "desktop"
	for index in range(areas.size()):
		var area: Dictionary = areas[index]
		var area_id: String = str(area.get("id", ""))
		_area_list.add_item(_area_label(area))
		_area_list.set_item_metadata(index, area_id)
		if area_id == _selected_area_id:
			_area_list.select(index)

	if _area_list.get_item_count() > 0 and _area_list.selected < 0:
		_area_list.select(0)
		_selected_area_id = str(_area_list.get_item_metadata(0))

	_area_pet_selector.clear()
	var pets: Array[Pet] = _pet_manager.get_pets()
	for index in range(pets.size()):
		var pet: Pet = pets[index]
		_area_pet_selector.add_item(pet.display_name)
		_area_pet_selector.set_item_metadata(index, pet.pet_id)
		if pet.pet_id == _selected_pet_id:
			_area_pet_selector.select(index)

	_update_area_summary()


func _area_label(area: Dictionary) -> String:
	var name: String = str(area.get("name", "Area"))
	if bool(area.get("desktop", false)):
		return "Desktop principal"
	var rect: Dictionary = area.get("rect", {}) as Dictionary
	return "%s (%sx%s)" % [name, int(rect.get("w", 0)), int(rect.get("h", 0))]


func _update_area_summary() -> void:
	if _area_summary == null or _pet_manager == null:
		return
	var area: Dictionary = _pet_manager.get_area_by_id(_selected_area_id)
	if area.is_empty():
		_area_summary.text = "Area designada: ninguna."
		return

	var rect: Dictionary = area.get("rect", {}) as Dictionary
	var assigned_names: Array[String] = []
	for pet in _pet_manager.get_pets():
		if pet.assigned_area_id == _selected_area_id:
			assigned_names.append(pet.display_name)

	var assigned_text: String = ", ".join(assigned_names) if not assigned_names.is_empty() else "sin mascotas"
	var delete_text: String = "No borrable" if bool(area.get("desktop", false)) else "Borrable"
	_area_summary.text = "Area designada: %s | x:%s y:%s w:%s h:%s | %s | Mascotas: %s" % [
		str(area.get("name", "Area")),
		int(rect.get("x", 0)),
		int(rect.get("y", 0)),
		int(rect.get("w", 0)),
		int(rect.get("h", 0)),
		delete_text,
		assigned_text,
	]


func _finish_area_pick() -> void:
	_area_dragging = false
	var rect: Rect2 = _get_picked_area_rect()
	if rect.size.x < 24.0 or rect.size.y < 24.0:
		_cancel_area_pick()
		return

	_select_option_by_text(_area_mode, "manual")
	_rect_x.value = rect.position.x
	_rect_y.value = rect.position.y
	_rect_w.value = rect.size.x
	_rect_h.value = rect.size.y
	var area: Dictionary = _pet_manager.add_area(rect)
	_selected_area_id = str(area.get("id", "desktop"))
	_end_area_pick()
	refresh()


func _cancel_area_pick() -> void:
	_area_dragging = false
	_end_area_pick()


func _end_area_pick() -> void:
	_area_picking = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area_pick_hint.visible = false
	_panel.visible = true
	queue_redraw()


func _get_picked_area_rect() -> Rect2:
	var min_position: Vector2 = Vector2(
		minf(_area_pick_start.x, _area_pick_end.x),
		minf(_area_pick_start.y, _area_pick_end.y)
	)
	var max_position: Vector2 = Vector2(
		maxf(_area_pick_start.x, _area_pick_end.x),
		maxf(_area_pick_start.y, _area_pick_end.y)
	)
	return Rect2(min_position, max_position - min_position)


func _try_fill_fields_from_animdata(atlas_path: String) -> bool:
	if atlas_path.is_empty():
		return false

	var xml_path: String = atlas_path.get_base_dir().path_join("AnimData.xml")
	if not FileAccess.file_exists(xml_path):
		return false

	var xml_text: String = FileAccess.get_file_as_string(xml_path)
	var expected_names: Array[String] = _expected_anim_names(atlas_path)
	for block in _extract_xml_blocks(xml_text, "Anim"):
		var anim_name: String = _read_xml_tag(block, "Name")
		if anim_name.is_empty() or not expected_names.has(anim_name.to_lower()):
			continue

		var frame_w_text: String = _read_xml_tag(block, "FrameWidth")
		var frame_h_text: String = _read_xml_tag(block, "FrameHeight")
		if frame_w_text.is_empty() or frame_h_text.is_empty():
			continue

		var durations: Array = []
		for duration_text in _read_xml_tags(block, "Duration"):
			durations.append(maxi(1, int(duration_text)))

		_frame_w.value = float(maxi(1, int(frame_w_text)))
		_frame_h.value = float(maxi(1, int(frame_h_text)))
		if not durations.is_empty():
			_anim_frame_count.value = float(durations.size())
			_anim_fps.value = 60.0 / _average_duration(durations)
			_anim_durations = durations
		_update_frame_preview()
		_animation_status.text = "AnimData aplicado: %s, %sx%s, %s frames. Ajusta Fila/Columna y aplica." % [anim_name, int(_frame_w.value), int(_frame_h.value), int(_anim_frame_count.value)]
		return true
	return false


func _draw_preview_border(image: Image, color: Color) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	for x in range(width):
		image.set_pixel(x, 0, color)
		image.set_pixel(x, height - 1, color)
	for y in range(height):
		image.set_pixel(0, y, color)
		image.set_pixel(width - 1, y, color)


func _expected_anim_names(atlas_path: String) -> Array[String]:
	var names: Array[String] = []
	var file_name: String = atlas_path.get_file().get_basename()
	if file_name.ends_with("-Anim"):
		file_name = file_name.substr(0, file_name.length() - 5)
	if not file_name.is_empty():
		names.append(file_name.to_lower())

	names.append(_title_case(_selected_sprite_state).to_lower())
	if _selected_sprite_state == "run":
		names.append("walk")
	if _selected_sprite_state == "click":
		names.append("hurt")
	return names


func _extract_xml_blocks(xml_text: String, tag_name: String) -> Array[String]:
	var blocks: Array[String] = []
	var open_tag: String = "<%s>" % tag_name
	var close_tag: String = "</%s>" % tag_name
	var cursor: int = 0
	while true:
		var start: int = xml_text.find(open_tag, cursor)
		if start == -1:
			break
		var end: int = xml_text.find(close_tag, start)
		if end == -1:
			break
		end += close_tag.length()
		blocks.append(xml_text.substr(start, end - start))
		cursor = end
	return blocks


func _read_xml_tag(xml_text: String, tag_name: String) -> String:
	var values: Array[String] = _read_xml_tags(xml_text, tag_name)
	if values.is_empty():
		return ""
	return values.front()


func _read_xml_tags(xml_text: String, tag_name: String) -> Array[String]:
	var values: Array[String] = []
	var open_tag: String = "<%s>" % tag_name
	var close_tag: String = "</%s>" % tag_name
	var cursor: int = 0
	while true:
		var start: int = xml_text.find(open_tag, cursor)
		if start == -1:
			break
		start += open_tag.length()
		var end: int = xml_text.find(close_tag, start)
		if end == -1:
			break
		values.append(xml_text.substr(start, end - start).strip_edges())
		cursor = end + close_tag.length()
	return values


func _average_duration(durations: Array) -> float:
	var total: float = 0.0
	for duration in durations:
		total += float(duration)
	return maxf(1.0, total / float(durations.size()))


func _title_case(value: String) -> String:
	if value.is_empty():
		return value
	return value.substr(0, 1).to_upper() + value.substr(1).to_lower()


func _labeled(label_text: String, control: Control) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var label: Label = Label.new()
	label.text = label_text
	box.add_child(label)
	box.add_child(control)
	return box


func _section_title(text: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var separator: HSeparator = HSeparator.new()
	var label: Label = Label.new()
	label.text = text
	box.add_child(separator)
	box.add_child(label)
	return box


func _tab_page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = title
	scroll.custom_minimum_size = Vector2(480, 500)
	tabs.add_child(scroll)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	scroll.add_child(root)
	return root


func _help_text(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _two_fields(label_text: String, first: Control, second: Control) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var label: Label = Label.new()
	label.text = label_text
	box.add_child(label)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_child(first)
	row.add_child(second)
	box.add_child(row)
	return box


func _three_fields(label_text: String, first: Control, second: Control, third: Control) -> VBoxContainer:
	var box: VBoxContainer = _two_fields(label_text, first, second)
	var row: HBoxContainer = box.get_child(1) as HBoxContainer
	row.add_child(third)
	return box


func _four_fields(label_text: String, a: Control, b: Control, c: Control, d: Control) -> VBoxContainer:
	var box: VBoxContainer = _two_fields(label_text, a, b)
	var row: HBoxContainer = box.get_child(1) as HBoxContainer
	row.add_child(c)
	row.add_child(d)
	return box


func _button(text: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(callback)
	return button


func _number_box(min_value: float, max_value: float, step: float) -> SpinBox:
	var spin_box: SpinBox = SpinBox.new()
	spin_box.min_value = min_value
	spin_box.max_value = max_value
	spin_box.step = step
	spin_box.custom_minimum_size = Vector2(92, 0)
	return spin_box


func _connect_animation_spinboxes(first: SpinBox, second: SpinBox) -> void:
	first.value_changed.connect(_on_animation_number_changed)
	second.value_changed.connect(_on_animation_number_changed)


func _select_option_by_text(option: OptionButton, text: String) -> void:
	for index in range(option.get_item_count()):
		if option.get_item_text(index) == text:
			option.select(index)
			return


func _rects_to_text(rects: Array) -> String:
	var parts: Array[String] = []
	for rect in rects:
		if typeof(rect) == TYPE_DICTIONARY:
			parts.append("%s,%s,%s,%s" % [rect.get("x", 0), rect.get("y", 0), rect.get("w", 0), rect.get("h", 0)])
	return ";".join(parts)


func _text_to_rects(text: String) -> Array:
	var rects: Array = []
	for chunk in text.split(";", false):
		var values: PackedStringArray = chunk.split(",", false)
		if values.size() != 4:
			continue
		rects.append({
			"x": float(values[0]),
			"y": float(values[1]),
			"w": maxf(1.0, float(values[2])),
			"h": maxf(1.0, float(values[3])),
		})
	return rects
