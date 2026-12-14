extends Node

# Si existen tus archivos en res://audio/ se usan; si no, se usan los sonidos
# generados por código. Nombres esperados (extensión .ogg, .wav o .mp3):
#   res://audio/music_menu.mp3            -> menú principal y opciones
#   res://audio/music_debug.mp3           -> menú debug
#   res://audio/music_game.mp3            -> partida de un jugador
#   res://audio/music_vs.mp3              -> partida VS (2 jugadores)
#   res://audio/music.mp3                 -> (opcional) música general para las que falten
#   res://audio/sfx/paddle.ogg            -> pelota golpea la paleta
#   res://audio/sfx/brick.ogg             -> ladrillo roto
#   res://audio/sfx/hard.ogg              -> golpe a granito / power-down
#   res://audio/sfx/explode.ogg           -> explosión
#   res://audio/sfx/powerup.ogg           -> recoger power-up
#   res://audio/sfx/lose.ogg              -> perder vida
#   res://audio/sfx/level.ogg             -> nivel completado
#   res://audio/sfx/collect.ogg           -> coleccionable (estrella)

const SFX_RATE := 22050
const POOL := 16
# Sonidos importantes: tienen su propio reproductor para que otros efectos no los corten
const PRIORITY := ["lose", "level", "vs_start"]
const SFX_NAMES := ["paddle", "brick", "hard", "explode", "powerup", "lose", "level", "collect", "vs_start"]
const EXTS := ["ogg", "wav", "mp3"]
const SFX_DIR := "res://audio/sfx/"
const MUSIC_BASE := "res://audio/music"
const CONTEXTS := ["menu", "debug", "game", "vs"]
# nombre de la escena -> música que le toca
const MUSIC_BY_SCENE := {
	"main_menu": "menu",
	"options_menu": "menu",
	"debug_menu": "debug",
	"game": "game",
	"versus": "vs",
}

var sfx := {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var last_play := {}
var music_player: AudioStreamPlayer
var prio_players := {}
var tracks := {}               # contexto -> AudioStream
var generated_music: AudioStreamWAV = null
var last_scene_path := ""

func _ready() -> void:
	# Sonidos generados por código (respaldo)
	sfx["paddle"] = _tone(300.0, 220.0, 0.08, 0.5, 1)
	sfx["brick"] = _tone(660.0, 880.0, 0.07, 0.4, 1)
	sfx["hard"] = _tone(220.0, 180.0, 0.08, 0.5, 1)
	sfx["explode"] = _tone(200.0, 40.0, 0.35, 0.7, 2)
	sfx["powerup"] = _tone(440.0, 1100.0, 0.2, 0.4, 0)
	sfx["lose"] = _tone(400.0, 100.0, 0.5, 0.5, 1)
	sfx["level"] = _tone(500.0, 1000.0, 0.5, 0.4, 0)
	sfx["collect"] = _tone(880.0, 1320.0, 0.12, 0.4, 0)

	# Tus archivos reemplazan a los generados
	for n in SFX_NAMES:
		var s: AudioStream = _find(SFX_DIR + n)
		if s != null:
			sfx[n] = s

	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		players.append(p)

	for n in PRIORITY:
		var pp := AudioStreamPlayer.new()
		pp.volume_db = -6.0
		add_child(pp)
		prio_players[n] = pp

	# Música por contexto: music_<contexto>, si no music, si no la generada
	var generic: AudioStream = _find(MUSIC_BASE)
	for ctx in CONTEXTS:
		var s: AudioStream = _find(MUSIC_BASE + "_" + ctx)
		if s == null:
			s = generic
		if s == null:
			if generated_music == null:
				generated_music = _build_music()
			s = generated_music
		_enable_loop(s)
		tracks[ctx] = s

	music_player = AudioStreamPlayer.new()
	music_player.stream = tracks["menu"]
	music_player.volume_db = -10.0
	add_child(music_player)
	_apply_enabled()

# Cambia la música según la escena actual (sin tocar los demás scripts)
func _process(_delta: float) -> void:
	var sc: Node = get_tree().current_scene
	if sc == null:
		return
	var path: String = sc.scene_file_path
	if path == last_scene_path:
		return
	last_scene_path = path
	var ctx: String = MUSIC_BY_SCENE.get(path.get_file().get_basename(), "menu")
	_play_context(ctx)

func _play_context(ctx: String) -> void:
	var s: AudioStream = tracks[ctx]
	if music_player.stream == s:
		return   # misma pista (p. ej. menú -> opciones): que siga sonando
	music_player.stream = s
	if GameState.sound_on:
		music_player.play()

# Busca base.ogg / base.wav / base.mp3
func _find(base: String) -> AudioStream:
	for e in EXTS:
		var path: String = "%s.%s" % [base, e]
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is AudioStream:
				return res
	return null

func _enable_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamMP3:
		s.loop = true

func play(sound: String) -> void:
	if not GameState.sound_on or not sfx.has(sound):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(sound, -1000)) < 40:
		return  # evita saturar con muchas pelotas
	last_play[sound] = now
	if prio_players.has(sound):
		var pp: AudioStreamPlayer = prio_players[sound]
		pp.stream = sfx[sound]
		pp.play()
		return
	var p := players[next_player]
	next_player = (next_player + 1) % POOL
	p.stream = sfx[sound]
	p.play()

func set_sound(on: bool) -> void:
	GameState.sound_on = on
	GameState.save_data()
	_apply_enabled()

func _apply_enabled() -> void:
	if GameState.sound_on:
		if not music_player.playing:
			music_player.play()
	else:
		music_player.stop()

# ---------- Generación de sonidos (respaldo) ----------

# wave: 0 = seno, 1 = cuadrada, 2 = ruido
func _tone(f0: float, f1: float, dur: float, vol: float = 0.4, wave: int = 0) -> AudioStreamWAV:
	var n := int(SFX_RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += lerpf(f0, f1, t) / SFX_RATE
		var v: float
		match wave:
			1:
				v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			2:
				v = randf_range(-1.0, 1.0)
			_:
				v = sin(TAU * phase)
		s[i] = v * vol * (1.0 - t)
	return _make_wav(s, SFX_RATE, false)

func _build_music() -> AudioStreamWAV:
	var rate := 11025
	var note_len := 0.18
	var chords := [
		[220.0, 261.63, 329.63],
		[174.61, 220.0, 261.63],
		[261.63, 329.63, 392.0],
		[196.0, 246.94, 293.66],
	]
	var pattern := [0, 1, 2, 1, 0, 1, 2, 1]
	var per_note := int(rate * note_len)
	var s := PackedFloat32Array()
	s.resize(per_note * pattern.size() * chords.size())
	var idx := 0
	for chord in chords:
		for p in pattern:
			var f: float = chord[p] * 2.0
			var phase := 0.0
			for i in per_note:
				phase += f / rate
				var env := 1.0 - float(i) / per_note * 0.7
				var v := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				s[idx] = v * 0.12 * env
				idx += 1
	return _make_wav(s, rate, true)

func _make_wav(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w
