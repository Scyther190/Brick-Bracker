extends Node2D

# Modo VS: dos jugadores en la misma pantalla, separados por un muro central.
# Abajo: jugador 1. Arriba: jugador 2 (su mitad está rotada 180°).

const W := 720.0
const H := 1280.0
const MID := 640.0
const KEY_SPEED := 900.0     # teclado, solo para probar en PC

var sides: Array[VsSide] = []
var sequence: Array = []     # niveles compartidos: la misma secuencia para ambos
var seq_pos := [0, 0]        # nivel actual de cada jugador dentro de la secuencia
var game_over := false
var touch_side := {}         # índice de dedo -> lado
var mouse_side := -1
var brick_material: ShaderMaterial
var over_layer: CanvasLayer

func _ready() -> void:
	_build_background()
	var shine: Shader = load("res://shaders/brick_shine.gdshader")
	brick_material = ShaderMaterial.new()
	brick_material.shader = shine

	for i in 2:
		var s := VsSide.new()
		s.idx = i
		s.brick_material = brick_material
		add_child(s)
		s.cleared.connect(_on_side_cleared)
		s.out_of_lives.connect(_on_side_out)
		sides.append(s)

	_build_overlay()
	_start_match()

func _build_background() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	var bg := ColorRect.new()
	bg.size = Vector2(W, H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = load("res://shaders/background.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	bg.material = mat
	layer.add_child(bg)

func _build_overlay() -> void:
	over_layer = CanvasLayer.new()
	over_layer.layer = 10
	over_layer.visible = false
	add_child(over_layer)
	var rematch := Button.new()
	rematch.text = "Revancha"
	rematch.position = Vector2(40, 590)
	rematch.size = Vector2(300, 100)
	rematch.add_theme_font_size_override("font_size", 36)
	rematch.pressed.connect(_start_match)
	over_layer.add_child(rematch)
	var menu := Button.new()
	menu.text = "Menú"
	menu.position = Vector2(380, 590)
	menu.size = Vector2(300, 100)
	menu.add_theme_font_size_override("font_size", 36)
	menu.pressed.connect(_go_menu)
	over_layer.add_child(menu)

# ---------- Partida ----------

func _start_match() -> void:
	game_over = false
	over_layer.visible = false
	sequence.clear()
	seq_pos = [0, 0]
	touch_side.clear()
	mouse_side = -1
	for s in sides:
		s.reset_all()
		s.load_level(_get_level(0))
	AudioManager.play("vs_start")

# Devuelve el nivel i de la secuencia; si aún no existe, lo genera.
# El primer jugador que lo pide lo crea y el otro recibe exactamente el mismo.
func _get_level(i: int) -> Dictionary:
	while sequence.size() <= i:
		sequence.append(_make_entry(sequence.size()))
	return sequence[i]

func _make_entry(n: int) -> Dictionary:
	var rows: Array = LevelData.generate(n, GameState.difficulty)
	if rows.size() > 6:
		rows = rows.slice(0, 6)   # cada mitad tiene menos alto que la sala normal
	return {"rows": rows, "movers": LevelData.mover_count(n, GameState.difficulty)}

func _on_side_cleared(side: VsSide) -> void:
	if game_over:
		return
	var i: int = side.idx
	seq_pos[i] += 1
	side.add_score(VsSide.CLEAR_BONUS)
	side.popup_text("¡Sector limpio!  +%d" % VsSide.CLEAR_BONUS, Color(1.0, 0.95, 0.3))
	side.load_level(_get_level(seq_pos[i]))      # nueva secuencia inmediata, sin pausa
	sides[1 - i].add_penalty(randi_range(0, 1))  # castigo permanente al rival

func _on_side_out(loser: VsSide) -> void:
	game_over = true
	var winner: VsSide = sides[1 - loser.idx]
	for s in sides:
		s.freeze()
	winner.set_message("¡GANASTE!\n%d pts" % winner.score)
	loser.set_message("PERDISTE\n%d pts" % loser.score)
	over_layer.visible = true

# ---------- Entrada ----------

func _side_at(y: float) -> int:
	return 1 if y < MID else 0

func _press(si: int, x: float) -> void:
	sides[si].set_target_world_x(x)
	sides[si].launch()

func _move(si: int, x: float) -> void:
	sides[si].set_target_world_x(x)

func _input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventScreenTouch:
		var idx: int = event.index
		if event.pressed:
			var si: int = _side_at(event.position.y)
			touch_side[idx] = si
			_press(si, event.position.x)
		else:
			touch_side.erase(idx)
	elif event is InputEventScreenDrag:
		var idx2: int = event.index
		if touch_side.has(idx2):
			_move(touch_side[idx2], event.position.x)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_side = _side_at(event.position.y)
				_press(mouse_side, event.position.x)
			else:
				mouse_side = -1
	elif event is InputEventMouseMotion:
		if mouse_side >= 0:
			_move(mouse_side, event.position.x)

# Teclado para probar en PC: J1 = flechas ← → y ↑ para lanzar; J2 = A / D y W para lanzar
func _process(delta: float) -> void:
	if game_over:
		return
	var d1 := 0.0
	if Input.is_key_pressed(KEY_LEFT):
		d1 -= 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		d1 += 1.0
	if d1 != 0.0:
		sides[0].nudge(d1 * KEY_SPEED * delta)
	var d2 := 0.0
	if Input.is_key_pressed(KEY_A):
		d2 -= 1.0
	if Input.is_key_pressed(KEY_D):
		d2 += 1.0
	if d2 != 0.0:
		sides[1].nudge(-d2 * KEY_SPEED * delta)   # la mitad de arriba está rotada
	if Input.is_key_pressed(KEY_UP):
		sides[0].launch()
	if Input.is_key_pressed(KEY_W):
		sides[1].launch()

func _go_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_menu()
