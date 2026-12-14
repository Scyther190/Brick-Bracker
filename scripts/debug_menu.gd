extends Control

const MAX_LEVEL := 30

@onready var info_label: Label = %InfoLabel
@onready var room_btn: Button = %RoomButton
@onready var mode_btn: Button = %ModeButton
@onready var diff_btn: Button = %DifficultyButton
@onready var level_label: Label = %LevelLabel
@onready var play_btn: Button = %PlayButton
@onready var reset_btn: Button = %ResetButton

var selected_level := 1
var reset_armed := false

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	info_label.text = "Récord actual: %d" % GameState.high_score
	room_btn.text = "Sala: %s" % GameState.ROOM_NAMES[GameState.room]
	mode_btn.text = "Modo: Aleatorio" if GameState.random_mode else "Modo: Campaña"
	diff_btn.text = "Dificultad: %s" % GameState.DIFFICULTY_NAMES[GameState.difficulty]
	level_label.text = "Nivel %d" % selected_level
	play_btn.text = "Jugar desde el nivel %d" % selected_level
	reset_btn.text = "¿Seguro? Toca otra vez" if reset_armed else "Reiniciar récord"

func _set_level(v: int) -> void:
	selected_level = clampi(v, 1, MAX_LEVEL)
	reset_armed = false
	_refresh()

func _on_minus5_pressed() -> void:
	_set_level(selected_level - 5)

func _on_minus_pressed() -> void:
	_set_level(selected_level - 1)

func _on_plus_pressed() -> void:
	_set_level(selected_level + 1)

func _on_plus5_pressed() -> void:
	_set_level(selected_level + 5)

func _on_room_pressed() -> void:
	GameState.room = (GameState.room + 1) % 3
	GameState.save_data()
	reset_armed = false
	_refresh()

func _on_mode_pressed() -> void:
	GameState.random_mode = not GameState.random_mode
	GameState.save_data()
	reset_armed = false
	_refresh()

func _on_difficulty_pressed() -> void:
	GameState.difficulty = (GameState.difficulty + 1) % 3
	GameState.save_data()
	reset_armed = false
	_refresh()

func _on_play_pressed() -> void:
	GameState.debug_level = selected_level - 1   # el juego usa niveles base 0
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _on_tutorial_pressed() -> void:
	GameState.tutorial_seen = false
	GameState.save_data()
	info_label.text = "El tutorial saldrá al jugar"

func _on_reset_pressed() -> void:
	if not reset_armed:
		reset_armed = true   # primer toque: pide confirmación
		_refresh()
		return
	GameState.reset_high_score()
	reset_armed = false
	_refresh()

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_pressed()
