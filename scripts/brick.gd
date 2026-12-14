class_name Brick
extends Node2D

const PALETTE := [
	Color(0.95, 0.3, 0.3), Color(0.98, 0.6, 0.2), Color(0.98, 0.9, 0.3),
	Color(0.4, 0.85, 0.4), Color(0.3, 0.7, 0.95), Color(0.7, 0.45, 0.95),
]

var size := Vector2(64, 28)
var type := 1          # 1 normal, 2 granito, 3 explosivo, 4 móvil
var hp := 1
var max_hp := 1
var points := 10
var color := Color.WHITE
var cell := Vector2i.ZERO

# Bloque curvo (sector de anillo) para las salas circulares y la dona
var is_arc := false
var arc_center := Vector2.ZERO
var r_in := 0.0
var r_out := 0.0
var a0 := 0.0
var a1 := 0.0
var bound_r := 0.0

# Movimiento: 0 = fijo, 1 = horizontal, 2 = péndulo alrededor del centro (curvo)
var mover := 0
var base_x := 0.0
var a_base := 0.0
var amp := 0.0
var omega := 1.0

func setup(t: int, s: Vector2, row: int) -> void:
	type = t
	size = s
	if t == 2:
		hp = 2
		points = 20
		color = Color(0.55, 0.55, 0.62)
	elif t == 3:
		hp = 1
		points = 15
		color = Color(0.85, 0.12, 0.12)
	elif t == 4:
		hp = 2
		points = 30
		color = Color(0.1, 0.72, 0.78)
		cell = Vector2i(-99, -99)   # fuera de la cuadrícula de explosiones
	else:
		hp = 1
		points = 10
		color = PALETTE[row % PALETTE.size()]
	max_hp = hp

func setup_arc(t: int, row: int, ctr: Vector2, r: float, a_mid: float, half_a: float, thick: float) -> void:
	setup(t, Vector2(thick, thick), row)
	is_arc = true
	arc_center = ctr
	r_in = r - thick / 2.0
	r_out = r + thick / 2.0
	a0 = a_mid - half_a
	a1 = a_mid + half_a
	position = ctr + _dir(a_mid) * r
	var far := 0.0
	far = maxf(far, (ctr + _dir(a0) * r_in).distance_to(position))
	far = maxf(far, (ctr + _dir(a0) * r_out).distance_to(position))
	far = maxf(far, (ctr + _dir(a1) * r_in).distance_to(position))
	far = maxf(far, (ctr + _dir(a1) * r_out).distance_to(position))
	bound_r = far + 1.0

# Bloque móvil horizontal (la posición actual es el centro del recorrido)
func setup_mover_h(amplitude: float, speed: float) -> void:
	mover = 1
	base_x = position.x
	amp = amplitude
	omega = speed

# Bloque móvil curvo: oscila (péndulo) alrededor de su ángulo actual
func setup_mover_arc(amplitude: float, speed: float) -> void:
	mover = 2
	a_base = (a0 + a1) / 2.0
	amp = amplitude
	omega = speed

func update_move(t: float) -> void:
	if mover == 1:
		position.x = base_x + amp * sin(t * omega)
	elif mover == 2:
		_move_arc_to(a_base + amp * sin(t * omega))

func _move_arc_to(a_mid: float) -> void:
	var half := (a1 - a0) / 2.0
	var r := (r_in + r_out) / 2.0
	a0 = a_mid - half
	a1 = a_mid + half
	position = arc_center + _dir(a_mid) * r
	queue_redraw()

func _dir(a: float) -> Vector2:
	return Vector2(sin(a), -cos(a))

func get_rect() -> Rect2:
	return Rect2(position - size / 2.0, size)

# Devuelve true si el ladrillo se destruyó
func hit() -> bool:
	hp -= 1
	queue_redraw()
	return hp <= 0

func _draw() -> void:
	if is_arc:
		_draw_arc_shape()
	else:
		var r := Rect2(-size / 2.0, size)
		draw_rect(r, color)
		draw_rect(r, color.lightened(0.4), false, 2.0)
	if type == 3:  # símbolo de bomba
		draw_circle(Vector2.ZERO, size.y * 0.28, Color(0.1, 0.1, 0.1))
		draw_circle(Vector2(-3, -3), size.y * 0.08, Color(1, 1, 1, 0.8))
		draw_line(Vector2(0, -size.y * 0.28), Vector2(size.y * 0.22, -size.y * 0.45), Color(1.0, 0.85, 0.2), 2.0)
	elif type == 4:  # flechas de bloque móvil
		var dark := Color(0.0, 0.2, 0.25)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-5, -6), Vector2(-5, 6)]), dark)
		draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(5, -6), Vector2(5, 6)]), dark)
	if hp < max_hp:  # grieta visual cuando está dañado
		draw_line(Vector2(-size.x * 0.2, -size.y / 2.0), Vector2(size.x * 0.1, size.y / 2.0), Color.BLACK, 2.0)

func _draw_arc_shape() -> void:
	var off := arc_center - position
	var segs := 6
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a := lerpf(a0, a1, float(i) / segs)
		pts.append(off + _dir(a) * r_out)
	for i in range(segs, -1, -1):
		var a2 := lerpf(a0, a1, float(i) / segs)
		pts.append(off + _dir(a2) * r_in)
	draw_colored_polygon(pts, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, color.lightened(0.4), 2.0)
