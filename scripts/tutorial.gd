class_name Tutorial
extends CanvasLayer

signal closed

func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.08, 0.96)
	bg.size = Vector2(720, 1280)
	add_child(bg)

	_text(self, "CÓMO JUGAR", Vector2(0, 50), Vector2(720, 80), 56, true)

	var control_text := "Arrastra el dedo por la pantalla para mover la paleta."
	if GameState.control_mode == GameState.CONTROL_TILT:
		control_text = "Inclina el celular a izquierda y derecha para mover la paleta."
	_text(self, control_text + "\nToca la pantalla para lanzar la pelota.",
			Vector2(40, 150), Vector2(640, 170), 32, false)

	_text(self, "Rompe todos los ladrillos. Los grises aguantan 2 golpes y las bombas rojas destruyen los ladrillos vecinos. Si caen todas tus pelotas, pierdes una vida.",
			Vector2(40, 330), Vector2(640, 200), 28, false)

	var items := [
		[Color(0.3, 0.9, 0.4), "x3", "Multipelota: cada pelota se divide en 3."],
		[Color(0.3, 0.7, 1.0), "<->", "Paleta grande durante unos segundos."],
		[Color(0.98, 0.9, 0.3), "S", "Pegajosa: la pelota se pega; toca para soltarla."],
		[Color(1.0, 0.5, 0.1), "F", "Fuego: la pelota atraviesa los ladrillos."],
		[Color(0.72, 0.72, 0.8), "?", "Misterio: puede ser una ayuda o un castigo (Normal y Difícil)."],
		[Color(0.9, 0.2, 0.2), "!", "Castigos: pelota rápida, paleta chica o paleta lenta."],
	]
	var y := 550.0
	for it in items:
		var sw := ColorRect.new()
		sw.color = it[0]
		sw.position = Vector2(40, y)
		sw.size = Vector2(70, 44)
		add_child(sw)
		var l := _text(sw, it[1], Vector2(0, 6), Vector2(70, 30), 24, true)
		l.add_theme_color_override("font_color", Color.BLACK)
		_text(self, it[2], Vector2(130, y - 6), Vector2(550, 70), 26, false)
		y += 78.0

	var b := Button.new()
	b.text = "¡Entendido!"
	b.position = Vector2(180, 1090)
	b.size = Vector2(360, 100)
	b.add_theme_font_size_override("font_size", 38)
	b.pressed.connect(close)
	add_child(b)

func _text(parent: Node, text: String, pos: Vector2, sz: Vector2, font_size: int, center: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l

func close() -> void:
	closed.emit()
	queue_free()
