extends CanvasLayer

# Muestra los efectos temporales como iconos con borde luminoso (en vez de texto con segundos).
# Se añade desde game.gd con una sola línea y lee los temporizadores del juego.

const IconScript = preload("res://scripts/effect_icon.gd")
const BASE_Y := 1196.0
const STEP := 76.0

# [tipo de efecto (PowerUp.Kind), nombre de la variable de tiempo en game.gd]
const SPEC := [
	[1, "big_time"],      # BIG
	[2, "sticky_time"],   # STICKY
	[3, "fire_time"],     # FIRE
	[4, "fast_time"],     # FAST
	[5, "small_time"],    # SHRINK
	[6, "slowpad_time"],  # SLOWPAD
]

var game: Node
var icons := {}

func _ready() -> void:
	game = get_parent()
	game.effects_label.position = Vector2(24, 1150)   # solo queda el contador de pelotas
	for spec in SPEC:
		var icon: Node2D = IconScript.new()
		icon.kind = spec[0]
		icon.visible = false
		add_child(icon)
		icons[spec[0]] = icon

func _process(_delta: float) -> void:
	var x := 24.0
	for spec in SPEC:
		var icon: Node2D = icons[spec[0]]
		var t: float = float(game.get(spec[1]))
		if t > 0.0:
			if t > icon.last_t + 0.05:
				icon.total = t          # efecto recién recogido o renovado
			icon.last_t = t
			icon.remaining = clampf(t / icon.total, 0.0, 1.0)
			icon.position = Vector2(x, BASE_Y)
			icon.visible = true
			icon.queue_redraw()
			x += STEP
		else:
			icon.visible = false
			icon.last_t = 0.0
	var n: int = game.balls.size()
	if n > 1:
		game.effects_label.text = "Pelotas: %d" % n
	else:
		game.effects_label.text = ""
