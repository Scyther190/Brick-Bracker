class_name VsSide
extends Node2D

# Una mitad de la pantalla del modo VS. Trabaja en coordenadas locales como una
# sala normal (paleta abajo, muro central arriba). El jugador de arriba usa la
# misma clase rotada 180°, así que cada uno ve su zona "de pie".

signal cleared(side: VsSide)
signal out_of_lives(side: VsSide)

const W := 720.0
const HALF_H := 640.0
const WALL := 20.0
const CEIL := 20.0              # el techo local es el muro central
const CELL_W := 68.0
const CELL_H := 32.0
const BRICK_TOP := 64.0
const PADDLE_Y := 560.0
const PADDLE_W := 150.0
const BIG_BONUS := 100.0
const BASE_SPEED := 700.0
const START_LIVES := 3
const DROP_CHANCE := 0.2
const BIG_TIME := 12.0
const STICKY_TIME := 12.0
const FIRE_TIME := 8.0
const MULTI_ANGLE := 25.0
const MAX_BALLS := 15
const LOST_Y := 680.0
const CLEAR_BONUS := 100

# Penalizaciones permanentes. La primera aplica el efecto completo (1.0 unidad)
# y cada repetición suma solo 0.5 unidades, así crece de forma gradual.
const PEN_FAST_STEP := 0.15     # +15% de velocidad por unidad
const PEN_SPEED_CAP := 1.8      # tope: x1.8
const PEN_SHRINK_STEP := 30.0   # -30 px de paleta por unidad
const PEN_MIN_WIDTH := 50.0

var idx := 0
var brick_material: ShaderMaterial
var lives := START_LIVES
var score := 0
var active := true

var paddle: Paddle
var balls: Array[Ball] = []
var balls_node: Node2D
var bricks_node: Node2D
var powerups_node: Node2D
var effects: Effects
var grid := {}
var bricks_left := 0
var move_time := 0.0

var big_time := 0.0
var sticky_time := 0.0
var fire_time := 0.0
var fast_units := 0.0
var shrink_units := 0.0

var score_label: Label
var lives_label: Label
var info_label: Label
var message_label: Label

func _ready() -> void:
	if idx == 1:
		position = Vector2(W, HALF_H)
		rotation = PI
	else:
		position = Vector2(0.0, HALF_H)

	bricks_node = Node2D.new()
	add_child(bricks_node)
	powerups_node = Node2D.new()
	add_child(powerups_node)

	paddle = Paddle.new()
	paddle.position = Vector2(W / 2.0, PADDLE_Y)
	paddle.min_x = WALL
	paddle.max_x = W - WALL
	paddle.target_x = W / 2.0
	paddle.color = Color(0.3, 0.8, 1.0) if idx == 0 else Color(1.0, 0.5, 0.4)
	add_child(paddle)

	balls_node = Node2D.new()
	add_child(balls_node)
	effects = Effects.new()
	add_child(effects)

	score_label = _label(Vector2(24, 598), Vector2(260, 40), HORIZONTAL_ALIGNMENT_LEFT, 28)
	lives_label = _label(Vector2(436, 598), Vector2(260, 40), HORIZONTAL_ALIGNMENT_RIGHT, 28)
	info_label = _label(Vector2(230, 604), Vector2(260, 36), HORIZONTAL_ALIGNMENT_CENTER, 18)
	message_label = _label(Vector2(0, 230), Vector2(W, 150), HORIZONTAL_ALIGNMENT_CENTER, 60)

	reset_all()

func _label(pos: Vector2, sz: Vector2, align: HorizontalAlignment, fs: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	add_child(l)
	return l

# ---------- Estado ----------

func reset_all() -> void:
	lives = START_LIVES
	score = 0
	active = true
	fast_units = 0.0
	shrink_units = 0.0
	big_time = 0.0
	sticky_time = 0.0
	fire_time = 0.0
	for p in powerups_node.get_children():
		powerups_node.remove_child(p)
		p.queue_free()
	effects.clear_all()
	message_label.text = ""
	_reset_balls()
	_refresh_paddle()
	_update_labels()

func freeze() -> void:
	active = false
	for b in balls:
		b.set_physics_process(false)

func set_message(t: String) -> void:
	message_label.text = t

func popup_text(t: String, c: Color) -> void:
	effects.popup(Vector2(W / 2.0, 380.0), t, c, 34)

func add_score(v: int) -> void:
	score += v
	_update_labels()

# Penalización permanente: kind 0 = pelota más rápida, 1 = paleta más chica
func add_penalty(kind: int) -> void:
	if kind == 0:
		fast_units += 1.0 if fast_units == 0.0 else 0.5
		popup_text("¡Pelota más rápida!", Color(1.0, 0.35, 0.35))
	else:
		shrink_units += 1.0 if shrink_units == 0.0 else 0.5
		popup_text("¡Paleta más chica!", Color(1.0, 0.35, 0.35))
	AudioManager.play("hard")
	_refresh_paddle()
	_update_labels()

func _target_speed() -> float:
	return minf(BASE_SPEED * (1.0 + PEN_FAST_STEP * fast_units), BASE_SPEED * PEN_SPEED_CAP)

func _refresh_paddle() -> void:
	var w: float = maxf(PADDLE_W - PEN_SHRINK_STEP * shrink_units, PEN_MIN_WIDTH)
	if big_time > 0.0:
		w += BIG_BONUS
	if not is_equal_approx(paddle.size.x, w):
		paddle.set_width(w)

func _update_labels() -> void:
	score_label.text = "Puntos: %d" % score
	lives_label.text = "Vidas: %d" % lives
	if fast_units > 0.0 or shrink_units > 0.0:
		info_label.text = "Pelota x%.2f  Paleta %d" % [_target_speed() / BASE_SPEED, int(paddle.size.x)]
	else:
		info_label.text = ""

# ---------- Entrada ----------

func set_target_world_x(x: float) -> void:
	if not active:
		return
	paddle.target_x = x if idx == 0 else W - x   # la mitad de arriba está rotada

func nudge(dx_local: float) -> void:
	if active:
		paddle.target_x = clampf(paddle.target_x + dx_local, 0.0, W)

func launch() -> void:
	if not active:
		return
	for b in balls:
		b.launch()

# ---------- Pelotas ----------

func _new_ball() -> Ball:
	var nb := Ball.new()
	nb.paddle = paddle
	nb.bricks_node = bricks_node
	nb.bounds = Rect2(WALL, CEIL, W - 2.0 * WALL, HALF_H)
	nb.lost_y = LOST_Y
	nb.lost.connect(_on_ball_lost)
	nb.brick_hit.connect(_on_brick_hit)
	balls_node.add_child(nb)
	balls.append(nb)
	return nb

func _reset_balls() -> void:
	for b in balls:
		b.discard()
	balls.clear()
	var nb := _new_ball()
	nb.speed = _target_speed()
	nb.reset_to_paddle()

func _on_ball_lost(b: Ball) -> void:
	balls.erase(b)
	b.discard()
	if not balls.is_empty() or not active:
		return
	lives -= 1
	AudioManager.play("lose")
	big_time = 0.0
	sticky_time = 0.0
	fire_time = 0.0
	_refresh_paddle()
	_update_labels()
	if lives <= 0:
		active = false
		out_of_lives.emit(self)
	else:
		_reset_balls()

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

func _activate_multiball() -> void:
	var current := balls.duplicate()
	for src in current:
		for ang in [-MULTI_ANGLE, MULTI_ANGLE]:
			if balls.size() >= MAX_BALLS:
				return
			_spawn_ball_from(src, ang)

# ---------- Niveles ----------

# entry = {"rows": Array[String], "movers": int}; la misma entrada se usa en ambos lados
func load_level(entry: Dictionary) -> void:
	for c in bricks_node.get_children():
		bricks_node.remove_child(c)
		c.queue_free()
	grid.clear()
	bricks_left = 0
	move_time = 0.0

	var rows: Array = entry["rows"]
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

	var n: int = int(entry["movers"])
	if n > 0:
		var y: float = BRICK_TOP + CELL_H * (rows.size() + 1.5)
		for i in n:
			var m := Brick.new()
			m.setup(4, Vector2(CELL_W - 4.0, CELL_H - 4.0), i)
			m.material = brick_material
			m.position = Vector2(W / 2.0 + (i - (n - 1) / 2.0) * 180.0, y)
			m.setup_mover_h(120.0, 1.3)
			bricks_node.add_child(m)
			bricks_left += 1

func _update_movers() -> void:
	for b in bricks_node.get_children():
		if b.mover != 0:
			b.update_move(move_time)

func _on_brick_hit(b: Brick, src: Ball) -> void:
	if not active or b.get_parent() == null:
		return
	var destroyed: bool = src.fire or b.hit()
	if not destroyed:
		AudioManager.play("hard")
		effects.burst(b.position, Color(0.8, 0.8, 0.9), 4, 160.0, 0.3)
		return
	AudioManager.play("explode" if b.type == 3 else "brick")
	_destroy_brick(b)
	_update_labels()
	if bricks_left <= 0:
		cleared.emit(self)

func _destroy_brick(b: Brick) -> void:
	var queue: Array = [b]
	while not queue.is_empty():
		var cur: Brick = queue.pop_back()
		if not is_instance_valid(cur) or cur.get_parent() == null:
			continue
		score += cur.points
		bricks_left -= 1
		grid.erase(cur.cell)
		effects.burst(cur.position, cur.color, 10)
		if cur.type == 3:
			effects.ring(cur.position, Color(1.0, 0.6, 0.2), 130.0)
			effects.burst(cur.position, Color(1.0, 0.75, 0.2), 24, 420.0, 0.7)
		_maybe_drop(cur)
		bricks_node.remove_child(cur)
		cur.queue_free()
		if cur.type == 3:
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nc: Vector2i = cur.cell + Vector2i(dx, dy)
					if grid.has(nc):
						queue.append(grid[nc])

# ---------- Power-ups (sin power-downs en VS) ----------

func _maybe_drop(b: Brick) -> void:
	if randf() > DROP_CHANCE:
		return
	var p := PowerUp.new()
	p.kind = randi_range(PowerUp.Kind.MULTI, PowerUp.Kind.FIRE)
	p.position = b.position
	powerups_node.add_child(p)   # cae hacia la paleta de este jugador

func _apply_powerup(kind: int) -> void:
	AudioManager.play("powerup")
	match kind:
		PowerUp.Kind.MULTI:
			_activate_multiball()
		PowerUp.Kind.BIG:
			big_time = BIG_TIME
		PowerUp.Kind.STICKY:
			sticky_time = STICKY_TIME
		PowerUp.Kind.FIRE:
			fire_time = FIRE_TIME
	_refresh_paddle()

func _process(delta: float) -> void:
	if not active:
		return
	move_time += delta
	_update_movers()
	_update_powerups(delta)
	_update_effects(delta)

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
		elif p.position.y > HALF_H + 50.0:
			powerups_node.remove_child(p)
			p.queue_free()

func _update_effects(delta: float) -> void:
	big_time = maxf(big_time - delta, 0.0)
	sticky_time = maxf(sticky_time - delta, 0.0)
	fire_time = maxf(fire_time - delta, 0.0)
	_refresh_paddle()
	var target: float = _target_speed()
	for b in balls:
		b.sticky = sticky_time > 0.0
		b.fire = fire_time > 0.0
		if absf(b.speed - target) > 0.5:
			b.speed = target
			if not b.stuck and b.velocity.length() > 0.0:
				b.velocity = b.velocity.normalized() * target

func _draw() -> void:
	var wall_color := Color(0.5, 0.5, 0.6)
	var tint := Color(0.2, 0.45, 1.0, 0.10) if idx == 0 else Color(1.0, 0.3, 0.25, 0.10)
	draw_rect(Rect2(WALL, CEIL, W - 2.0 * WALL, HALF_H - CEIL), tint)
	draw_rect(Rect2(0, 0, W, CEIL), wall_color)
	draw_rect(Rect2(0, 0, WALL, HALF_H), wall_color)
	draw_rect(Rect2(W - WALL, 0, WALL, HALF_H), wall_color)
