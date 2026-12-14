class_name Effects
extends Node2D

const MAX_PARTICLES := 500
const MAX_RINGS := 20
const MAX_TEXTS := 15

var parts: Array = []
var rings: Array = []
var texts: Array = []
var font: Font = ThemeDB.fallback_font

# Chispas que salen en todas direcciones
func burst(pos: Vector2, color: Color, count: int = 10, speed: float = 260.0, life: float = 0.6) -> void:
	for i in count:
		if parts.size() >= MAX_PARTICLES:
			return
		var ang: float = randf() * TAU
		var spd: float = randf_range(0.3, 1.0) * speed
		parts.append({
			"p": pos,
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"c": color,
			"life": life * randf_range(0.6, 1.0),
			"max": life,
			"s": randf_range(4.0, 9.0),
		})

# Onda expansiva
func ring(pos: Vector2, color: Color, radius: float = 90.0) -> void:
	if rings.size() >= MAX_RINGS:
		return
	rings.append({"p": pos, "c": color, "t": 0.0, "dur": 0.4, "r": radius})

# Texto flotante (puntos obtenidos)
func popup(pos: Vector2, text: String, color: Color, font_size: int = 30) -> void:
	if texts.size() >= MAX_TEXTS:
		texts.remove_at(0)
	texts.append({"p": pos, "text": text, "c": color, "t": 0.0, "dur": 0.9, "size": font_size})

func clear_all() -> void:
	parts.clear()
	rings.clear()
	texts.clear()
	queue_redraw()

func _process(delta: float) -> void:
	if parts.is_empty() and rings.is_empty() and texts.is_empty():
		return

	var i: int = parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q["life"] = float(q["life"]) - delta
		if float(q["life"]) <= 0.0:
			parts.remove_at(i)
		else:
			var v: Vector2 = q["v"]
			v.y += 700.0 * delta
			q["v"] = v
			var p: Vector2 = q["p"]
			q["p"] = p + v * delta
		i -= 1

	i = rings.size() - 1
	while i >= 0:
		var q: Dictionary = rings[i]
		q["t"] = float(q["t"]) + delta
		if float(q["t"]) >= float(q["dur"]):
			rings.remove_at(i)
		i -= 1

	i = texts.size() - 1
	while i >= 0:
		var q: Dictionary = texts[i]
		q["t"] = float(q["t"]) + delta
		var p: Vector2 = q["p"]
		p.y -= 60.0 * delta
		q["p"] = p
		if float(q["t"]) >= float(q["dur"]):
			texts.remove_at(i)
		i -= 1

	queue_redraw()

func _draw() -> void:
	for q in parts:
		var a: float = float(q["life"]) / float(q["max"])
		var c: Color = q["c"]
		c.a = a
		var s: float = float(q["s"]) * (0.5 + 0.5 * a)
		var p: Vector2 = q["p"]
		draw_rect(Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), c)

	for q in rings:
		var k: float = float(q["t"]) / float(q["dur"])
		var c: Color = q["c"]
		c.a = 1.0 - k
		var p: Vector2 = q["p"]
		draw_arc(p, float(q["r"]) * k, 0.0, TAU, 40, c, 1.0 + 4.0 * (1.0 - k))

	for q in texts:
		var k: float = float(q["t"]) / float(q["dur"])
		var c: Color = q["c"]
		c.a = 1.0 - k * k
		var p: Vector2 = q["p"]
		draw_string(font, Vector2(p.x - 150.0, p.y), str(q["text"]),
				HORIZONTAL_ALIGNMENT_CENTER, 300, int(q["size"]), c)
