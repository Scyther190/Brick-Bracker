class_name Ball
extends Node2D

signal lost(ball: Ball)
signal brick_hit(brick: Brick, ball: Ball)
signal paddle_hit

var radius := 12.0
var speed := 700.0
var velocity := Vector2.ZERO
var stuck := true
var stuck_offset := 0.0      # posición X relativa a la paleta mientras está pegada
var dead := false
var sticky := false          # power-up pegajoso activo
var fire := false:           # power-up de fuego activo
	set(v):
		if fire != v:
			fire = v
			queue_redraw()
var paddle: Paddle
var bricks_node: Node2D
var bounds: Rect2
var lost_y := 1300.0
# Sala no trivial (0 = rectangular, 1 = circular, 2 = dona)
var room := 0
var center := Vector2.ZERO
var arena_r := 0.0
var obstacle_r := 0.0

func follow_paddle() -> void:
	var half_w := paddle.size.x / 2.0
	stuck_offset = clampf(stuck_offset, -half_w, half_w)
	position = Vector2(paddle.position.x + stuck_offset,
			paddle.position.y - paddle.size.y / 2.0 - radius)

func launch() -> void:
	if not stuck:
		return
	stuck = false
	var half_w := paddle.size.x / 2.0
	var a := clampf(stuck_offset / half_w, -1.0, 1.0) * deg_to_rad(45.0) \
			+ deg_to_rad(randf_range(-10.0, 10.0))
	velocity = Vector2(sin(a), -cos(a)) * speed

func reset_to_paddle() -> void:
	stuck = true
	velocity = Vector2.ZERO
	stuck_offset = 0.0
	follow_paddle()

# Elimina la pelota por completo (no se puede reutilizar)
func discard() -> void:
	dead = true
	set_physics_process(false)
	queue_free()

func _physics_process(delta: float) -> void:
	if stuck:
		follow_paddle()
		return
	var steps := 4
	for i in steps:
		if stuck or dead:
			return
		_step(delta / steps)

func _step(dt: float) -> void:
	position += velocity * dt

	# Paredes
	if room == 0:
		_rect_walls()
	else:
		_round_walls()

	# Paleta
	var top := paddle.position.y - paddle.size.y / 2.0
	var half_w := paddle.size.x / 2.0
	if velocity.y > 0.0 \
			and position.y + radius >= top \
			and position.y - radius <= paddle.position.y \
			and abs(position.x - paddle.position.x) <= half_w + radius:
		position.y = top - radius
		AudioManager.play("paddle")
		paddle_hit.emit()
		if sticky:
			stuck = true
			stuck_offset = clampf(position.x - paddle.position.x, -half_w, half_w)
			velocity = Vector2.ZERO
			return
		var hit: float = clamp((position.x - paddle.position.x) / half_w, -1.0, 1.0)
		var a := hit * deg_to_rad(60.0)
		velocity = Vector2(sin(a), -cos(a)) * speed

	_check_bricks()
	if stuck or dead:
		return

	_fix_angle()

	# Pelota perdida
	if position.y - radius > lost_y:
		dead = true
		lost.emit(self)

# Evita trayectorias casi horizontales
func _fix_angle() -> void:
	var min_vy := speed * 0.25
	if abs(velocity.y) < min_vy:
		var sy := -1.0 if velocity.y == 0.0 else signf(velocity.y)
		var sx := 1.0 if velocity.x >= 0.0 else -1.0
		velocity = Vector2(sx * sqrt(speed * speed - min_vy * min_vy), sy * min_vy)

func _rect_walls() -> void:
	if position.x - radius < bounds.position.x:
		position.x = bounds.position.x + radius
		velocity.x = abs(velocity.x)
	elif position.x + radius > bounds.end.x:
		position.x = bounds.end.x - radius
		velocity.x = -abs(velocity.x)
	if position.y - radius < bounds.position.y:
		position.y = bounds.position.y + radius
		velocity.y = abs(velocity.y)

# Cúpula circular arriba, paredes rectas abajo (abierta por el fondo).
# Si obstacle_r > 0 hay un obstáculo circular indestructible en el centro (dona).
func _round_walls() -> void:
	var left := center.x - arena_r
	var right := center.x + arena_r
	if position.x - radius < left:
		position.x = left + radius
		velocity.x = abs(velocity.x)
	elif position.x + radius > right:
		position.x = right - radius
		velocity.x = -abs(velocity.x)

	if position.y < center.y:
		var d := position - center
		var max_d := arena_r - radius
		if d.length() > max_d:
			var dir := d.normalized()
			position = center + dir * max_d
			var inward := -dir
			if velocity.dot(inward) < 0.0:
				velocity = velocity.bounce(inward)

	if obstacle_r > 0.0:
		var od := position - center
		var min_d := obstacle_r + radius
		if od.length() < min_d:
			var out_n := Vector2.UP
			if od.length() > 0.001:
				out_n = od.normalized()
			position = center + out_n * min_d
			if velocity.dot(out_n) < 0.0:
				velocity = velocity.bounce(out_n)

func _check_bricks() -> void:
	for b in bricks_node.get_children():
		if b.get_parent() == null:
			continue
		var closest: Vector2
		var r := Rect2()
		if b.is_arc:
			# Descarte rápido por distancia
			if position.distance_to(b.position) > b.bound_r + radius:
				continue
			closest = _arc_closest(b)
		else:
			var hs: Vector2 = b.size / 2.0 + Vector2(radius, radius)
			if abs(position.x - b.position.x) > hs.x or abs(position.y - b.position.y) > hs.y:
				continue
			r = b.get_rect()
			closest = Vector2(
				clamp(position.x, r.position.x, r.end.x),
				clamp(position.y, r.position.y, r.end.y))
		var diff := position - closest
		if diff.length_squared() >= radius * radius:
			continue
		# Pelota de fuego: atraviesa y destruye sin rebotar
		if fire:
			brick_hit.emit(b, self)
			continue
		var n: Vector2
		if b.is_arc:
			# Bloque curvo: rebote con la normal real de la superficie
			if diff.length_squared() > 0.0001:
				n = diff.normalized()
				position = closest + n * radius
			else:
				n = position - b.arc_center
				if n.length() > 0.001:
					n = n.normalized()
				else:
					n = Vector2.UP
			if velocity.dot(n) < 0.0:
				velocity = velocity.bounce(n)
			brick_hit.emit(b, self)
			return
		if diff.length_squared() > 0.0001:
			n = diff.normalized()
			position = closest + n * radius
		else:
			n = (position - r.get_center()).normalized()
		if abs(n.x) > abs(n.y):
			velocity.x = abs(velocity.x) * signf(n.x)
		else:
			velocity.y = abs(velocity.y) * signf(n.y)
		brick_hit.emit(b, self)
		return

# Punto de un bloque curvo (sector de anillo) más cercano a la pelota
func _arc_closest(b: Brick) -> Vector2:
	var d := position - b.arc_center
	var dist := d.length()
	var ang := atan2(d.x, -d.y)
	var a_mid: float = (b.a0 + b.a1) / 2.0
	var half_a: float = (b.a1 - b.a0) / 2.0
	if absf(wrapf(ang - a_mid, -PI, PI)) <= half_a:
		var rr := clampf(dist, b.r_in, b.r_out)
		if dist > 0.0001:
			return b.arc_center + d / dist * rr
		return b.arc_center + Vector2.UP * rr
	var best := Vector2.ZERO
	var best_d := INF
	for i in 2:
		var a: float = b.a0 if i == 0 else b.a1
		var dir := Vector2(sin(a), -cos(a))
		var t := clampf(d.dot(dir), b.r_in, b.r_out)
		var p := b.arc_center + dir * t
		var dd := position.distance_squared_to(p)
		if dd < best_d:
			best_d = dd
			best = p
	return best

func _draw() -> void:
	if fire:
		draw_circle(Vector2.ZERO, radius * 1.7, Color(1.0, 0.4, 0.0, 0.35))
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.65, 0.15))
	else:
		draw_circle(Vector2.ZERO, radius, Color.WHITE)
