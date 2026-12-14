extends Node2D

enum State { PLAYING, LEVEL_DONE, GAME_OVER }

const W := 720.0
const H := 1280.0
const WALL := 20.0
const TOP := 100.0
const CELL_W := 68.0
const CELL_H := 32.0
const BRICK_TOP := 180.0
const START_LIVES := 3

# Power-ups
const PADDLE_W := 150.0
const BIG_PADDLE_W := 250.0
const DROP_CHANCE := 0.1      # probabilidad de soltar power-up (pon 1.0 para probar)
const MAX_BALLS := 27         # tope de pelotas simultáneas
const MULTI_ANGLE := 25.0     # desvío de las pelotas nuevas
const BIG_TIME := 12.0
const STICKY_TIME := 12.0
const FIRE_TIME := 8.0

# Power-downs
const FAST_TIME := 10.0
const SMALL_TIME := 10.0
const SLOWPAD_TIME := 10.0
const FAST_MULT := 1.4              # la pelota rápida va 40% más veloz
const SMALL_PADDLE_W := 90.0
const SLOW_PADDLE_SPEED := 350.0    # px/s de la paleta lenta
const NORMAL_PADDLE_SPEED := 4000.0
const ARC_THICK := 26.0             # grosor de los bloques curvos

# Acelerómetro
const TILT_SIGN := 1.0
const TILT_SENS := 180.0
const TILT_DEADZONE := 0.6
const KEY_SPEED := 900.0      # flechas del teclado (solo para probar en PC)

# Combo: ladrillos rotos entre dos toques de paleta
const COMBO_TARGET := 15
const COMBO_BONUS := 150

# Se carga directo (no depende de que el editor haya registrado la clase)
const CollectibleScript = preload("res://scripts/collectible.gd")

# Salas no triviales
const ROOM_RECT := 0
const ROOM_ROUND := 1
const ROOM_DONUT := 2
const ARENA_C := Vector2(360.0, 600.0)   # centro de la cúpula
const ARENA_R := 335.0                    # radio de la cúpula
const DONUT_R := 100.0                    # radio del obstáculo central (dona)
const POLAR_BRICK := Vector2(40.0, 24.0)
const BLAST_RADIUS := 75.0                # alcance de las bombas en salas circulares

var paddle: Paddle
var balls: Array[Ball] = []
var balls_node: Node2D
var bricks_node: Node2D
var powerups_node: Node2D
var effects: Effects
var brick_material: ShaderMaterial
var grid := {}   # Vector2i -> Brick
var state := State.PLAYING
var score := 0
var lives := START_LIVES
var level := 0
var bricks_left := 0
var lock_until := 0
var ball_speed := 700.0
var combo := 0
var shake_time := 0.0

var big_time := 0.0
var sticky_time := 0.0
var fire_time := 0.0
var fast_time := 0.0
var small_time := 0.0
var slowpad_time := 0.0
var move_time := 0.0
var collect_timer := 6.0
var collectibles_node: Node2D

var score_label: Label
var lives_label: Label
var level_label: Label
var message_label: Label
var record_label: Label
var effects_label: Label
var menu_button: Button
var tutorial: Tutorial = null

func _ready() -> void:
	_build_background()

	var shine: Shader = load("res://shaders/brick_shine.gdshader")
	brick_material = ShaderMaterial.new()
	brick_material.shader = shine

	bricks_node = Node2D.new()
	add_child(bricks_node)

	powerups_node = Node2D.new()
	add_child(powerups_node)

	collectibles_node = Node2D.new()
	add_child(collectibles_node)

	paddle = Paddle.new()
	paddle.position = Vector2(W / 2.0, 1120.0)
	paddle.min_x = _room_left()
	paddle.max_x = _room_right()
	paddle.target_x = W / 2.0
	add_child(paddle)

	balls_node = Node2D.new()
	add_child(balls_node)

	effects = Effects.new()
	add_child(effects)

	_build_hud()
	add_child(preload("res://scripts/effect_hud.gd").new())
	_new_game(GameState.debug_level)
	GameState.debug_level = 0
	if not GameState.tutorial_seen:
		_show_tutorial()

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

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	score_label = _make_label(layer, Vector2(30, 20), Vector2(300, 50), HORIZONTAL_ALIGNMENT_LEFT, 32)
	level_label = _make_label(layer, Vector2(260, 20), Vector2(200, 50), HORIZONTAL_ALIGNMENT_CENTER, 32)
	lives_label = _make_label(layer, Vector2(400, 20), Vector2(290, 50), HORIZONTAL_ALIGNMENT_RIGHT, 32)
	message_label = _make_label(layer, Vector2(0, 560), Vector2(W, 200), HORIZONTAL_ALIGNMENT_CENTER, 44)
	record_label = _make_label(layer, Vector2(30, 62), Vector2(400, 30), HORIZONTAL_ALIGNMENT_LEFT, 22)
	effects_label = _make_label(layer, Vector2(24, 1210), Vector2(672, 40), HORIZONTAL_ALIGNMENT_LEFT, 24)

	menu_button = Button.new()
	menu_button.text = "Menú"
	menu_button.position = Vector2(260, 800)
	menu_button.size = Vector2(200, 80)
	menu_button.add_theme_font_size_override("font_size", 36)
	menu_button.visible = false
	menu_button.pressed.connect(_go_menu)
	layer.add_child(menu_button)

func _make_label(parent: Node, pos: Vector2, sz: Vector2, align: HorizontalAlignment, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l

func _new_game(start_level: int = 0) -> void:
	score = 0
	lives = START_LIVES
	level = start_level
	_start_level()

func _start_level() -> void:
	for c in bricks_node.get_children():
		bricks_node.remove_child(c)
		c.queue_free()
	grid.clear()
	effects.clear_all()
	combo = 0
	move_time = 0.0
	collect_timer = 6.0

	bricks_left = 0
	if _is_round():
		_build_round_level()
	else:
		_build_rect_level()

	ball_speed = minf(700.0 + level * 40.0 + GameState.difficulty * 60.0, 1100.0)
	_clear_effects()
	_reset_balls()
	state = State.PLAYING
	message_label.text = ""
	menu_button.visible = false
	_update_hud()

func _build_rect_level() -> void:
	var rows: Array = LevelData.for_game(level, GameState.random_mode, GameState.difficulty)
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			var t := int(row[c])
			if t == 0:
				continue
			var b := Brick.new()
			b.setup(t, Vector2(CELL_W - 4.0, CELL_H - 4.0), r)
			b.material = brick_material
			b.position = Vector2(WALL + CELL_W * (c + 0.5), BRICK_TOP + CELL_H * (r + 0.5))
			bricks_node.add_child(b)
			b.cell = Vector2i(c, r)
			grid[b.cell] = b
			bricks_left += 1
	_add_rect_movers(rows.size())

func _build_round_level() -> void:
	var list: Array = LevelData.generate_polar(level, GameState.difficulty, GameState.room == ROOM_DONUT)
	for d in list:
		var a: float = float(d["a"])
		var r: float = float(d["r"])
		var mid: Vector2 = ARENA_C + Vector2(sin(a), -cos(a)) * r
		if mid.y > ARENA_C.y + 110.0:
			continue  # deja libre la parte baja
		var b := Brick.new()
		b.setup_arc(int(d["t"]), int(d["ring"]), ARENA_C, r, a, float(d["w"]), ARC_THICK)
		b.material = brick_material
		bricks_node.add_child(b)
		bricks_left += 1
	_add_round_movers()
	if bricks_left == 0:  # por seguridad
		var b2 := Brick.new()
		b2.setup_arc(1, 0, ARENA_C, 280.0, 0.0, 0.08, ARC_THICK)
		b2.material = brick_material
		bricks_node.add_child(b2)
		bricks_left = 1

# ---------- Pelotas ----------

func _new_ball() -> Ball:
	var nb := Ball.new()
	nb.paddle = paddle
	nb.bricks_node = bricks_node
	nb.bounds = Rect2(WALL, TOP, W - 2.0 * WALL, H)
	nb.room = GameState.room
	nb.center = ARENA_C
	nb.arena_r = ARENA_R
	nb.obstacle_r = DONUT_R if GameState.room == ROOM_DONUT else 0.0
	nb.lost.connect(_on_ball_lost)
	nb.brick_hit.connect(_on_brick_hit)
	nb.paddle_hit.connect(_on_paddle_hit)
	balls_node.add_child(nb)
	balls.append(nb)
	return nb

# Borra todas las pelotas y deja una sola pegada a la paleta
func _reset_balls() -> void:
	for b in balls:
		b.discard()
	balls.clear()
	var nb := _new_ball()
	nb.speed = ball_speed
	nb.reset_to_paddle()

func _on_paddle_hit() -> void:
	combo = 0

func _on_ball_lost(b: Ball) -> void:
	# La pelota que salió de pantalla se elimina del todo
	balls.erase(b)
	b.discard()
	if not balls.is_empty():
		return  # quedan pelotas: no se pierde vida

	AudioManager.play("lose")
	lives -= 1
	_clear_effects()
	if lives <= 0:
		state = State.GAME_OVER
		_reset_balls()
		var is_record: bool = GameState.submit_score(score)
		var extra: String = "¡NUEVO RÉCORD!" if is_record else ""
		message_label.text = "GAME OVER\nPuntos: %d\n%s\nToca para reiniciar" % [score, extra]
		menu_button.visible = true
	else:
		_reset_balls()
	_update_hud()

func _spawn_ball_from(src: Ball, angle_deg: float) -> void:
	var nb := _new_ball()
	nb.speed = src.speed
	nb.position = src.position
	nb.sticky = src.sticky
	nb.fire = src.fire
	if src.stuck:
		nb.stuck = true
		nb.stuck_offset = src.stuck_offset + signf(angle_deg) * 30.0
		nb.follow_paddle()
	else:
		nb.stuck = false
		nb.velocity = src.velocity.rotated(deg_to_rad(angle_deg))

# Cada pelota se convierte en 3 (la original + 2 copias), hasta MAX_BALLS
func _activate_multiball() -> void:
	var current := balls.duplicate()
	for src in current:
		for ang in [-MULTI_ANGLE, MULTI_ANGLE]:
			if balls.size() >= MAX_BALLS:
				return
			_spawn_ball_from(src, ang)

# ---------- Ladrillos ----------

func _update_hud() -> void:
	score_label.text = "Puntos: %d" % score
	level_label.text = "Nivel %d" % (level + 1)
	lives_label.text = "Vidas: %d" % lives
	record_label.text = "Récord: %d" % maxi(GameState.high_score, score)

func _on_brick_hit(b: Brick, src: Ball) -> void:
	if b.get_parent() == null:
		return
	var destroyed: bool = src.fire or b.hit()
	if not destroyed:
		AudioManager.play("hard")
		effects.burst(b.position, Color(0.8, 0.8, 0.9), 4, 160.0, 0.3)
		return
	AudioManager.play("explode" if b.type == 3 else "brick")
	_destroy_brick(b)
	_update_hud()
	if bricks_left <= 0 and state == State.PLAYING:
		state = State.LEVEL_DONE
		AudioManager.play("level")
		_clear_effects()
		_reset_balls()
		message_label.text = "¡Nivel completado!\nToca para continuar"

# Destruye un ladrillo; si es explosivo, arrastra a sus vecinos (con cadena)
func _destroy_brick(b: Brick) -> void:
	var last_pos: Vector2 = b.position
	var queue: Array = [b]
	while not queue.is_empty():
		var cur: Brick = queue.pop_back()
		if not is_instance_valid(cur) or cur.get_parent() == null:
			continue
		last_pos = cur.position
		score += cur.points
		bricks_left -= 1
		combo += 1
		grid.erase(cur.cell)
		_brick_effects(cur)
		_maybe_drop(cur)
		bricks_node.remove_child(cur)
		cur.queue_free()
		if cur.type == 3:
			for nb in _blast_neighbors(cur):
				queue.append(nb)
	if combo >= COMBO_TARGET:
		_combo_blast(last_pos)

# ---------- Efectos visuales ----------

func _brick_effects(cur: Brick) -> void:
	effects.burst(cur.position, cur.color, 10)
	if cur.type == 3:
		effects.ring(cur.position, Color(1.0, 0.6, 0.2), 130.0)
		effects.burst(cur.position, Color(1.0, 0.75, 0.2), 24, 420.0, 0.7)
		shake_time = maxf(shake_time, 0.3)
	if cur.type == 2:
		effects.popup(cur.position, "+%d" % cur.points, Color(0.85, 0.85, 1.0), 30)
	elif cur.type == 3:
		effects.popup(cur.position, "+%d" % cur.points, Color(1.0, 0.7, 0.2), 34)

func _combo_blast(pos: Vector2) -> void:
	combo = 0
	score += COMBO_BONUS
	AudioManager.play("powerup")
	shake_time = 0.5
	var p := Vector2(clampf(pos.x, 120.0, W - 120.0), maxf(pos.y, 200.0))
	effects.ring(p, Color(1.0, 1.0, 0.4), 260.0)
	effects.ring(p, Color(1.0, 0.5, 0.2), 180.0)
	effects.burst(p, Color(1.0, 0.9, 0.3), 60, 520.0, 0.9)
	effects.popup(p + Vector2(0, -30), "¡COMBO x%d!  +%d" % [COMBO_TARGET, COMBO_BONUS],
			Color(1.0, 0.95, 0.3), 40)
	_update_hud()

# ---------- Power-ups ----------

func _maybe_drop(b: Brick) -> void:
	if randf() > DROP_CHANCE:
		return
	var p := PowerUp.new()
	p.kind = _random_drop_kind()
	p.position = b.position
	powerups_node.add_child(p)

func _random_drop_kind() -> int:
	# Fácil: solo power-ups (como siempre). Normal: power-ups + "?". Difícil: solo "?".
	if GameState.difficulty == 0:
		return randi_range(PowerUp.Kind.MULTI, PowerUp.Kind.FIRE)
	if GameState.difficulty == 1:
		var k: int = randi_range(0, 4)
		if k == 4:
			return PowerUp.Kind.MYSTERY
		return k
	return PowerUp.Kind.MYSTERY

# El "?" se convierte en un power-up o un power-down al azar (50/50)
func _resolve_mystery() -> int:
	if randf() < 0.5:
		return randi_range(PowerUp.Kind.MULTI, PowerUp.Kind.FIRE)
	return randi_range(PowerUp.Kind.FAST, PowerUp.Kind.SLOWPAD)

func _kind_name(k: int) -> String:
	match k:
		PowerUp.Kind.MULTI:
			return "¡Multipelota!"
		PowerUp.Kind.BIG:
			return "Paleta grande"
		PowerUp.Kind.STICKY:
			return "Pegajosa"
		PowerUp.Kind.FIRE:
			return "¡Fuego!"
		PowerUp.Kind.FAST:
			return "Pelota rápida"
		PowerUp.Kind.SHRINK:
			return "Paleta chica"
		PowerUp.Kind.SLOWPAD:
			return "Paleta lenta"
	return ""

func _apply_powerup(kind_in: int) -> void:
	var kind: int = kind_in
	if kind == PowerUp.Kind.MYSTERY:
		kind = _resolve_mystery()
	var down: bool = PowerUp.is_down(kind)
	AudioManager.play("hard" if down else "powerup")
	effects.popup(paddle.position + Vector2(0.0, -50.0), _kind_name(kind),
			Color(1.0, 0.35, 0.35) if down else Color.WHITE, 28)
	match kind:
		PowerUp.Kind.MULTI:
			_activate_multiball()
		PowerUp.Kind.BIG:
			big_time = BIG_TIME
			small_time = 0.0
		PowerUp.Kind.STICKY:
			sticky_time = STICKY_TIME
		PowerUp.Kind.FIRE:
			fire_time = FIRE_TIME
		PowerUp.Kind.FAST:
			fast_time = FAST_TIME
		PowerUp.Kind.SHRINK:
			small_time = SMALL_TIME
			big_time = 0.0
		PowerUp.Kind.SLOWPAD:
			slowpad_time = SLOWPAD_TIME
	_refresh_paddle()

# Ancho y velocidad de la paleta según los efectos activos
func _refresh_paddle() -> void:
	var w: float = PADDLE_W
	if big_time > 0.0:
		w = BIG_PADDLE_W
	elif small_time > 0.0:
		w = SMALL_PADDLE_W
	if not is_equal_approx(paddle.size.x, w):
		paddle.set_width(w)
	paddle.move_speed = SLOW_PADDLE_SPEED if slowpad_time > 0.0 else NORMAL_PADDLE_SPEED

func _clear_powerups() -> void:
	for p in powerups_node.get_children():
		powerups_node.remove_child(p)
		p.queue_free()

func _clear_effects() -> void:
	big_time = 0.0
	sticky_time = 0.0
	fire_time = 0.0
	fast_time = 0.0
	small_time = 0.0
	slowpad_time = 0.0
	_refresh_paddle()
	for b in balls:
		b.sticky = false
		b.fire = false
		b.speed = ball_speed
	_clear_powerups()
	_clear_collectibles()
	effects_label.text = ""

func _process(delta: float) -> void:
	if shake_time > 0.0:
		shake_time -= delta
		if shake_time <= 0.0:
			position = Vector2.ZERO
		else:
			position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * minf(shake_time, 0.4) * 30.0
	if state != State.PLAYING or tutorial != null:
		return
	_update_tilt(delta)
	_update_powerups(delta)
	_update_effects(delta)
	move_time += delta
	_update_movers()
	_update_collectibles(delta)

func _update_powerups(delta: float) -> void:
	var prect := Rect2(paddle.position - paddle.size / 2.0, paddle.size)
	for p in powerups_node.get_children():
		p.position += Vector2(0.0, PowerUp.FALL_SPEED * delta)
		if p.get_rect().intersects(prect):
			effects.ring(p.position, p._get_color(), 90.0)
			effects.burst(p.position, p._get_color(), 14, 300.0, 0.5)
			_apply_powerup(p.kind)
			powerups_node.remove_child(p)
			p.queue_free()
		elif p.position.y > H + 50.0:
			powerups_node.remove_child(p)
			p.queue_free()

func _update_effects(delta: float) -> void:
	big_time = maxf(big_time - delta, 0.0)
	small_time = maxf(small_time - delta, 0.0)
	sticky_time = maxf(sticky_time - delta, 0.0)
	fire_time = maxf(fire_time - delta, 0.0)
	fast_time = maxf(fast_time - delta, 0.0)
	slowpad_time = maxf(slowpad_time - delta, 0.0)
	_refresh_paddle()

	# Velocidad objetivo de las pelotas (pelota rápida = power-down)
	var target: float = ball_speed
	if fast_time > 0.0:
		target = minf(ball_speed * FAST_MULT, 1400.0)
	var trail := 0
	for b in balls:
		b.sticky = sticky_time > 0.0
		b.fire = fire_time > 0.0
		if absf(b.speed - target) > 0.5:
			b.speed = target
			if not b.stuck and b.velocity.length() > 0.0:
				b.velocity = b.velocity.normalized() * target
		if b.fire and not b.stuck and trail < 6:
			effects.burst(b.position, Color(1.0, 0.5, 0.1), 1, 60.0, 0.35)
			trail += 1

	var parts := PackedStringArray()
	if balls.size() > 1:
		parts.append("Pelotas: %d" % balls.size())
	if big_time > 0.0:
		parts.append("Paleta grande %ds" % ceili(big_time))
	if sticky_time > 0.0:
		parts.append("Pegajosa %ds" % ceili(sticky_time))
	if fire_time > 0.0:
		parts.append("Fuego %ds" % ceili(fire_time))
	if fast_time > 0.0:
		parts.append("Pelota rápida %ds" % ceili(fast_time))
	if small_time > 0.0:
		parts.append("Paleta chica %ds" % ceili(small_time))
	if slowpad_time > 0.0:
		parts.append("Paleta lenta %ds" % ceili(slowpad_time))
	effects_label.text = "   ".join(parts)

# ---------- Entrada ----------

func _input(event: InputEvent) -> void:
	if tutorial != null:
		return
	var touch_mode: bool = GameState.control_mode == GameState.CONTROL_TOUCH
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventMouseButton and event.pressed)
	if pressed:
		if Time.get_ticks_msec() < lock_until:
			return
		if state == State.GAME_OVER and menu_button.get_global_rect().has_point(event.position):
			return
		match state:
			State.PLAYING:
				if touch_mode:
					paddle.target_x = event.position.x
				for b in balls:
					b.launch()
			State.LEVEL_DONE:
				level += 1
				lock_until = Time.get_ticks_msec() + 300
				_start_level()
			State.GAME_OVER:
				lock_until = Time.get_ticks_msec() + 300
				_new_game()
	elif event is InputEventScreenDrag and touch_mode:
		paddle.target_x = event.position.x
	elif event is InputEventMouseMotion and touch_mode and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		paddle.target_x = event.position.x

func _update_tilt(delta: float) -> void:
	if GameState.control_mode != GameState.CONTROL_TILT:
		return
	var tilt: float = Input.get_accelerometer().x * TILT_SIGN
	if absf(tilt) < TILT_DEADZONE:
		tilt = 0.0
	var dx: float = tilt * TILT_SENS * delta
	if Input.is_key_pressed(KEY_LEFT):
		dx -= KEY_SPEED * delta
	if Input.is_key_pressed(KEY_RIGHT):
		dx += KEY_SPEED * delta
	var half := paddle.size.x / 2.0
	paddle.target_x = clampf(paddle.target_x + dx, _room_left() + half, _room_right() - half)

# ---------- Tutorial y navegación ----------

func _show_tutorial() -> void:
	if tutorial != null:
		return
	tutorial = Tutorial.new()
	tutorial.closed.connect(_on_tutorial_closed)
	add_child(tutorial)

func _on_tutorial_closed() -> void:
	tutorial = null
	GameState.tutorial_seen = true
	GameState.save_data()
	lock_until = Time.get_ticks_msec() + 300

func _go_menu() -> void:
	GameState.submit_score(score)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if tutorial != null:
			tutorial.close()
		else:
			_go_menu()

# ---------- Bloques móviles ----------

func _update_movers() -> void:
	for b in bricks_node.get_children():
		if b.mover != 0:
			b.update_move(move_time)

# Sala rectangular: una fila libre bajo los ladrillos por donde se deslizan
func _add_rect_movers(rows_n: int) -> void:
	var n: int = LevelData.mover_count(level, GameState.difficulty)
	if n <= 0:
		return
	var y: float = BRICK_TOP + CELL_H * (rows_n + 1.5)
	var omega: float = 1.2 + 0.4 * GameState.difficulty
	for i in n:
		var b := Brick.new()
		b.setup(4, Vector2(CELL_W - 4.0, CELL_H - 4.0), i)
		b.material = brick_material
		b.position = Vector2(W / 2.0 + (i - (n - 1) / 2.0) * 180.0, y)
		b.setup_mover_h(120.0, omega)
		bricks_node.add_child(b)
		bricks_left += 1

# Salas circulares: un anillo extra de bloques curvos que oscilan como péndulo
func _add_round_movers() -> void:
	var n: int = LevelData.mover_count(level, GameState.difficulty)
	if n <= 0:
		return
	var rings: int = LevelData.polar_rings(level, GameState.difficulty)
	var r: float = 280.0 - 32.0 * rings
	if GameState.room == ROOM_DONUT and r < 170.0:
		return  # no hay hueco libre junto al anillo interior de la dona
	var omega: float = 0.9 + 0.3 * GameState.difficulty
	for i in n:
		var b := Brick.new()
		b.setup_arc(4, i, ARENA_C, r, (i - (n - 1) / 2.0) * 1.2, 0.18, ARC_THICK)
		b.setup_mover_arc(0.5, omega)
		b.material = brick_material
		bricks_node.add_child(b)
		bricks_left += 1

# ---------- Coleccionables ----------

func _update_collectibles(delta: float) -> void:
	var launched := false
	for b in balls:
		if not b.stuck:
			launched = true
	if launched:
		collect_timer -= delta
		if collect_timer <= 0.0:
			if collectibles_node.get_child_count() < 2:
				_spawn_collectible()
			collect_timer = randf_range(6.0, 11.0)
	for c in collectibles_node.get_children():
		if c.is_expired():
			collectibles_node.remove_child(c)
			c.queue_free()
			continue
		for b in balls:
			if b.position.distance_to(c.position) < b.radius + CollectibleScript.RADIUS:
				_collect(c)
				break

func _spawn_collectible() -> void:
	var c: Node2D = CollectibleScript.new()
	c.position = Vector2(randf_range(80.0, W - 80.0), randf_range(740.0, 960.0))
	collectibles_node.add_child(c)

func _collect(c: Node2D) -> void:
	score += c.points
	AudioManager.play("collect")
	effects.burst(c.position, Color(1.0, 0.85, 0.2), 14, 300.0, 0.5)
	effects.popup(c.position, "+%d" % c.points, Color(1.0, 0.95, 0.4), 32)
	collectibles_node.remove_child(c)
	c.queue_free()
	_update_hud()

func _clear_collectibles() -> void:
	for c in collectibles_node.get_children():
		collectibles_node.remove_child(c)
		c.queue_free()

# ---------- Sala ----------

func _is_round() -> bool:
	return GameState.room != ROOM_RECT

func _room_left() -> float:
	return ARENA_C.x - ARENA_R if _is_round() else WALL

func _room_right() -> float:
	return ARENA_C.x + ARENA_R if _is_round() else W - WALL

# Ladrillos que caen con una bomba: vecinos de la cuadrícula o, en salas
# circulares, todos los que estén dentro de BLAST_RADIUS
func _blast_neighbors(cur: Brick) -> Array:
	var res: Array = []
	if _is_round():
		for o in bricks_node.get_children():
			if o != cur and o.position.distance_to(cur.position) <= BLAST_RADIUS:
				res.append(o)
	else:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nc: Vector2i = cur.cell + Vector2i(dx, dy)
				if grid.has(nc):
					res.append(grid[nc])
	return res

func _draw() -> void:
	# El fondo lo dibuja el shader (background.gdshader)
	var wall_color := Color(0.5, 0.5, 0.6)
	if not _is_round():
		draw_rect(Rect2(0, TOP - WALL, W, WALL), wall_color)
		draw_rect(Rect2(0, TOP - WALL, WALL, H), wall_color)
		draw_rect(Rect2(W - WALL, TOP - WALL, WALL, H), wall_color)
		return

	var c := ARENA_C
	# Interior de la sala (cúpula + corredor), un poco más oscuro
	var pts := PackedVector2Array()
	for i in range(0, 65):
		var ang: float = PI + PI * i / 64.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * ARENA_R)
	pts.append(Vector2(c.x + ARENA_R, H))
	pts.append(Vector2(c.x - ARENA_R, H))
	draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.28))
	# Paredes
	draw_arc(c, ARENA_R + 10.0, PI, TAU, 96, wall_color, 20.0)
	draw_line(Vector2(c.x - ARENA_R - 10.0, c.y), Vector2(c.x - ARENA_R - 10.0, H), wall_color, 20.0)
	draw_line(Vector2(c.x + ARENA_R + 10.0, c.y), Vector2(c.x + ARENA_R + 10.0, H), wall_color, 20.0)
	# Obstáculo central (dona)
	if GameState.room == ROOM_DONUT:
		draw_circle(c, DONUT_R, Color(0.30, 0.30, 0.45))
		draw_arc(c, DONUT_R, 0.0, TAU, 64, wall_color.lightened(0.3), 5.0)
