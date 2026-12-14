extends Node2D

# Icono de un efecto activo con un borde luminoso que se consume en sentido horario

const SIZE := 60.0

var kind := 0
var remaining := 1.0   # 1.0 = recién activado, 0.0 = se acaba
var total := 1.0
var last_t := 0.0
var font: Font = ThemeDB.fallback_font

func _draw() -> void:
	var s := SIZE
	draw_rect(Rect2(0, 0, s, s), Color(0.06, 0.08, 0.16, 0.85))
	var inner := Rect2(7, 7, s - 14, s - 14)
	var tex: Texture2D = PowerUp.icon_of(kind)
	if tex != null:
		draw_texture_rect(tex, inner, false)
	else:
		draw_rect(inner, PowerUp.color_of(kind))
		draw_string(font, Vector2(7, s / 2.0 + 8.0), PowerUp.text_of(kind),
				HORIZONTAL_ALIGNMENT_CENTER, s - 14, 20, Color.BLACK)

	var col: Color = PowerUp.color_of(kind).lightened(0.25)
	# Borde tenue completo
	var all := _perimeter(0.0, 1.0)
	draw_polyline(all, Color(col.r, col.g, col.b, 0.18), 3.0)
	# Parte que queda: empieza arriba y se va consumiendo en sentido horario
	var pts := _perimeter(1.0 - remaining, 1.0)
	if pts.size() >= 2:
		var a := 1.0
		if remaining < 0.25:
			a = 0.65 + 0.35 * sin(Time.get_ticks_msec() / 80.0)   # parpadea al acabarse
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.12 * a), 14.0, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.28 * a), 9.0, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, a), 4.0, true)

# Puntos del contorno entre las fracciones s0 y s1, en sentido horario desde el centro superior
func _perimeter(s0: float, s1: float) -> PackedVector2Array:
	var l := SIZE
	var verts := [Vector2(l / 2.0, 0), Vector2(l, 0), Vector2(l, l), Vector2(0, l), Vector2(0, 0), Vector2(l / 2.0, 0)]
	var a: float = s0 * 4.0 * l
	var b: float = s1 * 4.0 * l
	var pts := PackedVector2Array()
	var acc := 0.0
	for i in 5:
		var p0: Vector2 = verts[i]
		var p1: Vector2 = verts[i + 1]
		var seg: float = p0.distance_to(p1)
		var lo: float = maxf(a, acc)
		var hi: float = minf(b, acc + seg)
		if hi > lo:
			var q0: Vector2 = p0.lerp(p1, (lo - acc) / seg)
			var q1: Vector2 = p0.lerp(p1, (hi - acc) / seg)
			if pts.is_empty() or pts[pts.size() - 1].distance_to(q0) > 0.01:
				pts.append(q0)
			pts.append(q1)
		acc += seg
	return pts
