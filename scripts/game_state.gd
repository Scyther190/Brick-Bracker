extends Node

const SAVE_PATH := "user://brickbreaker.cfg"
const CONTROL_TOUCH := 0
const CONTROL_TILT := 1
const DIFFICULTY_NAMES := ["Fácil", "Normal", "Difícil"]
const ROOM_NAMES := ["Rectangular", "Circular", "Dona"]

var high_score: int = 0
var control_mode: int = CONTROL_TOUCH
var sound_on: bool = true
var tutorial_seen: bool = false
var random_mode: bool = false
var difficulty: int = 1
var room: int = 0   # 0 = rectangular, 1 = circular, 2 = dona
var debug_level: int = 0   # nivel inicial pedido desde el menú debug (no se guarda)

func _ready() -> void:
	load_data()

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		high_score = int(cfg.get_value("scores", "high_score", 0))
		control_mode = int(cfg.get_value("settings", "control_mode", CONTROL_TOUCH))
		sound_on = bool(cfg.get_value("settings", "sound_on", true))
		tutorial_seen = bool(cfg.get_value("settings", "tutorial_seen", false))
		random_mode = bool(cfg.get_value("settings", "random_mode", false))
		difficulty = clampi(int(cfg.get_value("settings", "difficulty", 1)), 0, 2)
		room = clampi(int(cfg.get_value("settings", "room", 0)), 0, 2)

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "high_score", high_score)
	cfg.set_value("settings", "control_mode", control_mode)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.set_value("settings", "tutorial_seen", tutorial_seen)
	cfg.set_value("settings", "random_mode", random_mode)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "room", room)
	cfg.save(SAVE_PATH)

# Devuelve true si se superó el récord
func submit_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		save_data()
		return true
	return false

func reset_high_score() -> void:
	high_score = 0
	save_data()
