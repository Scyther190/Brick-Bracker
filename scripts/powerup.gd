class_name PowerUp
extends Node2D

# Power-ups: MULTI, BIG, STICKY, FIRE
# Power-downs: FAST (pelota rápida), SHRINK (paleta chica), SLOWPAD (paleta lenta)
# MYSTERY: el "?" se resuelve al recogerlo en un power-up o un power-down al azar
enum Kind { MULTI, BIG, STICKY, FIRE, FAST, SHRINK, SLOWPAD, MYSTERY }

const SIZE := Vector2(64, 32)
const FALL_SPEED := 280.0
# Imágenes opcionales: res://assets/powerups/<nombre>.png (o .webp / .jpg)
const ICON_DIR := "res://assets/powerups/"
const ICON_NAMES := ["multi", "big", "sticky", "fire", "fast", "shrink", "slowpad", "mystery"]

static var _icon_cache := {}

var kind: int = Kind.MULTI

static func is_down(k: int) -> bool:
	return k == Kind.FAST or k == Kind.SHRINK or k == Kind.SLOWPAD

# Devuelve la imagen del efecto o null si no existe el archivo
static func icon_of(k: int) -> Texture2D:
	if _icon_cache.has(k):
		return _icon_cache[k]
	var tex: Texture2D = null
	var base: String = ICON_DIR + ICON_NAMES[k]
	for e in ["png", "webp", "jpg"]:
		var path: String = "%s.%s" % [base, e]
		if ResourceLoader.exists(path):
			tex = load(path)
			break
	_icon_cache[k] = tex
	return tex

static func text_of(k: int) -> String:
	match k:
		Kind.MULTI:
			return "x3"
		Kind.BIG:
			return "<->"
		Kind.STICKY:
			return "S"
		Kind.FIRE:
			return "F"
		Kind.FAST:
			return "RÁP"
		Kind.SHRINK:
			return "MIN"
		Kind.SLOWPAD:
			return "LENT"
	return "?"

static func color_of(k: int) -> Color:
	match k:
		Kind.MULTI:
			return Color(0.3, 0.9, 0.4)
		Kind.BIG:
			return Color(0.3, 0.7, 1.0)
		Kind.STICKY:
			return Color(0.98, 0.9, 0.3)
		Kind.FIRE:
			return Color(1.0, 0.5, 0.1)
		Kind.FAST:
			return Color(0.9, 0.2, 0.2)
		Kind.SHRINK:
			return Color(0.75, 0.15, 0.5)
		Kind.SLOWPAD:
			return Color(0.55, 0.3, 0.8)
	return Color(0.72, 0.72, 0.8)

func get_rect() -> Rect2:
	return Rect2(position - SIZE / 2.0, SIZE)

func _get_text() -> String:
	return text_of(kind)

func _get_color() -> Color:
	return color_of(kind)

func _draw() -> void:
	var tex: Texture2D = icon_of(kind)
	if tex != null:
		var halo := Color(1.0, 0.2, 0.2, 0.30) if is_down(kind) else Color(1.0, 1.0, 1.0, 0.18)
		draw_circle(Vector2.ZERO, 34.0, halo)
		draw_texture_rect(tex, Rect2(-26, -26, 52, 52), false)
		return
	var r := Rect2(-SIZE / 2.0, SIZE)
	draw_rect(r, _get_color())
	if is_down(kind):
		draw_rect(r, Color(1.0, 0.15, 0.15), false, 3.0)
	else:
		draw_rect(r, Color.WHITE, false, 2.0)
	var fs := 18 if is_down(kind) else 22
	if kind == Kind.MYSTERY:
		fs = 26
	draw_string(ThemeDB.fallback_font, Vector2(-SIZE.x / 2.0, 8.0), _get_text(),
			HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, fs, Color.BLACK)
