class_name LevelData
extends RefCounted

# 10 columnas por fila. 0 = vacío, 1 = normal, 2 = granito, 3 = explosivo
const LEVELS := [
	[
		"1111111111",
		"1111111111",
		"1111111111",
		"1111111111",
	],
	[
		"2222222222",
		"1111331111",
		"1011111101",
		"1111111111",
		"0110000110",
	],
	[
		"0000110000",
		"0001111000",
		"0011221100",
		"0131111310",
		"1112332111",
		"1111111111",
	],
	[
		"1111111111",
		"1311111131",
		"1111221111",
		"2233113322",
		"1111111111",
		"1131111311",
	],
]

static func count() -> int:
	return LEVELS.size()

# Devuelve el nivel a jugar:
# - Modo aleatorio: todos los niveles son generados.
# - Campaña: primero los niveles fijos y luego aleatorios que siguen creciendo.
static func for_game(level: int, random_mode: bool, difficulty: int) -> Array:
	if random_mode:
		return generate(level, difficulty)
	if level < LEVELS.size():
		return LEVELS[level]
	return generate(level, difficulty)

# difficulty: 0 = fácil, 1 = normal, 2 = difícil.
# Más dificultad = más filas, más densidad, más granito y más explosivos.
static func generate(level: int, difficulty: int) -> Array:
	var d: int = clampi(difficulty, 0, 2)
	var rows_n: int = clampi(4 + d + floori(level / 2.0), 4, 9)
	var density: float = 0.6 + 0.1 * d
	var p_gran: float = minf(0.08 + 0.10 * d + 0.01 * level, 0.45)
	var p_expl: float = 0.05 + 0.02 * d

	var result: Array = []
	for r in rows_n:
		var cells: Array = []
		for c in 5:
			var t: String = "0"
			if randf() < density:
				var roll: float = randf()
				if roll < p_expl:
					t = "3"
				elif roll < p_expl + p_gran:
					t = "2"
				else:
					t = "1"
			cells.append(t)
		if cells.count("0") == 5:
			cells[2] = "1"  # nunca una fila vacía
		var half: String = "".join(cells)
		result.append(half + _reverse(half))  # simetría izquierda/derecha
	return result

static func _reverse(s: String) -> String:
	var out: String = ""
	for i in range(s.length() - 1, -1, -1):
		out += s[i]
	return out

# Niveles para salas circulares: bloques curvos en anillos concéntricos.
# En la dona se añade un anillo interior que abraza el obstáculo central.
# Devuelve diccionarios {a: ángulo medio desde "arriba" (rad), w: semiancho angular,
# r: radio, t: tipo, ring: anillo}
static func generate_polar(level: int, difficulty: int, donut: bool = false) -> Array:
	var d: int = clampi(difficulty, 0, 2)
	var rings: int = polar_rings(level, difficulty)
	var density: float = 0.72 + 0.07 * d
	var p_gran: float = minf(0.08 + 0.10 * d + 0.01 * level, 0.45)
	var p_expl: float = 0.06 + 0.02 * d

	var radii: Array = []
	for k in rings:
		radii.append(280.0 - 32.0 * k)
	if donut:
		radii.append(150.0)

	var out: Array = []
	for k in radii.size():
		var r: float = radii[k]
		var n: int = floori(TAU * r / 46.0)
		var step: float = TAU / n
		var half_w: float = step / 2.0 - (4.0 / r)   # ~4 px de separación entre bloques
		var types: Array = []
		types.resize(n)
		types.fill(0)
		for i in range(ceili(n / 2.0)):
			var t: int = 0
			if randf() < density:
				var roll: float = randf()
				if roll < p_expl:
					t = 3
				elif roll < p_expl + p_gran:
					t = 2
				else:
					t = 1
			types[i] = t
			types[n - 1 - i] = t  # simetría izquierda/derecha
		for i in n:
			if int(types[i]) > 0:
				out.append({"a": step * (i + 0.5), "w": half_w, "r": r, "t": int(types[i]), "ring": k})
	return out

# Cantidad de anillos de bloques fijos en las salas circulares
static func polar_rings(level: int, difficulty: int) -> int:
	return clampi(2 + clampi(difficulty, 0, 2) + floori(level / 3.0), 2, 4)

# Bloques móviles: aparecen en los niveles pares (índice impar: nivel 2, 4, 6...)
static func mover_count(level: int, difficulty: int) -> int:
	if level % 2 == 0:
		return 0
	return 2 if difficulty == 0 else 3
