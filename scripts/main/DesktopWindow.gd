extends Node2D

@onready var pets_root: Node2D = $Pets
@onready var save_load_manager: SaveLoadManager = $SaveLoadManager
@onready var pet_manager: PetManager = $PetManager
@onready var config_ui: ConfigUI = $UI/ConfigUI


func _ready() -> void:
	_configure_desktop_window()
	pet_manager.setup(save_load_manager, pets_root)
	config_ui.setup(pet_manager, save_load_manager)
	pet_manager.pet_config_requested.connect(config_ui.open_for_pet)

	var saved_config: Dictionary = save_load_manager.load_config()
	if not pet_manager.restore_from_config(saved_config):
		pet_manager.add_pet({})
	config_ui.refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		pet_manager.save_all()
		get_tree().quit()


func _configure_desktop_window() -> void:
	get_viewport().transparent_bg = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, true)

	var screen_id: int = DisplayServer.window_get_current_screen()
	var screen_position: Vector2i = DisplayServer.screen_get_position(screen_id)
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen_id)
	DisplayServer.window_set_position(screen_position)
	DisplayServer.window_set_size(screen_size)
