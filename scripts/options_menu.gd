extends Control

@onready var room_btn: Button = %RoomButton
@onready var mode_btn: Button = %ModeButton
@onready var diff_btn: Button = %DifficultyButton
@onready var control_btn: Button = %ControlButton
@onready var sound_btn: Button = %SoundButton

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	room_btn.text = "Sala: %s" % GameState.ROOM_NAMES[GameState.room]
	mode_btn.text = "Modo: Aleatorio" if GameState.random_mode else "Modo: Campaña"
	diff_btn.text = "Dificultad: %s" % GameState.DIFFICULTY_NAMES[GameState.difficulty]
	if GameState.control_mode == GameState.CONTROL_TOUCH:
		control_btn.text = "Control: Táctil"
	else:
		control_btn.text = "Control: Inclinación"
	sound_btn.text = "Sonido: Sí" if GameState.sound_on else "Sonido: No"

func _on_room_pressed() -> void:
	GameState.room = (GameState.room + 1) % 3
	GameState.save_data()
	_refresh()

func _on_mode_pressed() -> void:
	GameState.random_mode = not GameState.random_mode
	GameState.save_data()
	_refresh()

func _on_difficulty_pressed() -> void:
	GameState.difficulty = (GameState.difficulty + 1) % 3
	GameState.save_data()
	_refresh()

func _on_control_pressed() -> void:
	if GameState.control_mode == GameState.CONTROL_TOUCH:
		GameState.control_mode = GameState.CONTROL_TILT
	else:
		GameState.control_mode = GameState.CONTROL_TOUCH
	GameState.save_data()
	_refresh()

func _on_sound_pressed() -> void:
	AudioManager.set_sound(not GameState.sound_on)
	_refresh()

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_pressed()
