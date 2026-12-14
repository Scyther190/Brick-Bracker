extends Control

const COMBO_WINDOW_MS := 1000   # esquina derecha -> esquina izquierda en 1 s o menos

@onready var main_box: Control = %MainBox
@onready var record_box: Control = %RecordBox
@onready var record_value: Label = %RecordValue

var tutorial: Tutorial = null
var right_corner_msec := -100000

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _on_versus_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/versus.tscn")

func _on_record_pressed() -> void:
	record_value.text = str(GameState.high_score)
	main_box.visible = false
	record_box.visible = true

func _on_record_back_pressed() -> void:
	record_box.visible = false
	main_box.visible = true

func _on_options_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/options_menu.tscn")

func _on_howto_pressed() -> void:
	if tutorial != null:
		return
	tutorial = Tutorial.new()
	tutorial.closed.connect(_on_tutorial_closed)
	add_child(tutorial)

func _on_tutorial_closed() -> void:
	tutorial = null
	GameState.tutorial_seen = true
	GameState.save_data()

func _on_quit_pressed() -> void:
	get_tree().quit()

# ---- Acceso oculto al menú debug: esquina superior derecha y luego izquierda ----
func _on_corner_right_pressed() -> void:
	right_corner_msec = Time.get_ticks_msec()

func _on_corner_left_pressed() -> void:
	if Time.get_ticks_msec() - right_corner_msec <= COMBO_WINDOW_MS:
		right_corner_msec = -100000
		get_tree().change_scene_to_file("res://scenes/debug_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if tutorial != null:
			tutorial.close()
		elif record_box.visible:
			_on_record_back_pressed()
		else:
			get_tree().quit()
