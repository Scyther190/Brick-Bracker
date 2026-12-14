class_name Collectible
extends Node2D

# Estrella coleccionable: la pelota la recoge al tocarla y da puntos extra
const LIFETIME := 9.0
const RADIUS := 16.0

var age := 0.0
var points := 50

func _process(delta: float) -> void:
	age += delta
	queue_redraw()

func is_expired() -> bool:
	return age >= LIFETIME

func _draw() -> void:
	# Parpadea durante los últimos segundos antes de desaparecer
	if LIFETIME - age < 2.5 and int(age * 8.0) % 2 == 0:
		return
	var pulse: float = 1.0 + 0.12 * sin(age * 6.0)
	var pts := PackedVector2Array()
	for i in 10:
		var rr: float = RADIUS * pulse
		if i % 2 == 1:
			rr = RADIUS * 0.45 * pulse
		var a: float = -PI / 2.0 + i * PI / 5.0
		pts.append(Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, Color(1.0, 0.85, 0.2))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(1.0, 1.0, 0.7), 2.0)
