extends Node
## Звук игры (автозагрузка "Sfx"). Всё синтезируется кодом при запуске: мягкие огибающие,
## приглушённые верха, пентатоника. Музыка собирается на ходу из нескольких нот-заготовок.

const RATE := 22050
const VOICES := 22

var bank := {}               # имя -> AudioStreamWAV
var pool: Array = []
var music_pool: Array = []
var last := {}               # имя -> когда звучало (чтобы не сливалось в кашу)
var ready_ := false
var thread: Thread
var air: AudioStreamPlayer   # фон планеты: ветер, гул, споры
var air_kind := ""
var mood := "menu"           # menu, 0..3 — планеты, night, bunker, launch
var beat_t := 1.0
var step := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in ["Music", "Sfx"]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.85
	rv.damping = 0.6
	rv.wet = 0.35
	rv.dry = 0.75
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), rv)
	var r2 := AudioEffectReverb.new()
	r2.room_size = 0.35
	r2.damping = 0.8
	r2.wet = 0.10
	r2.dry = 0.95
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), r2)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		pool.append(_player("Sfx"))
	for i in 12:
		music_pool.append(_player("Music"))
	air = _player("Sfx")
	thread = Thread.new()
	thread.start(_synth_all)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _exit_tree() -> void:
	if thread:
		thread.wait_to_finish()


# ------------------------------------------------------------------ воспроизведение

## Проиграть звук. vol — 0..1, gap — минимальная пауза между повторами
func play(snd: String, vol := 1.0, pitch := 1.0, gap := 0.04) -> void:
	if not ready_ or vol < 0.02 or not bank.has(snd):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last.get(snd, -9.0)) < gap:
		return
	last[snd] = now
	for p in pool:
		if not p.playing:
			p.stream = bank[snd]
			p.volume_db = linear_to_db(clampf(vol, 0.0, 1.0))
			p.pitch_scale = pitch * rng.randf_range(0.96, 1.04)
			p.play()
			return


func _note(snd: String, semis: float, vol: float) -> void:
	for p in music_pool:
		if not p.playing:
			p.stream = bank[snd]
			p.volume_db = linear_to_db(vol)
			p.pitch_scale = pow(2.0, semis / 12.0)
			p.play()
			return


## Звуки по событиям симуляции
func event(e: Dictionary, cam: Vector2, zone: int, mine: bool) -> void:
	if int(e.get("z", zone)) != zone:
		return
	var d := Vector2(e.get("x", cam.x), e.get("y", cam.y)).distance_to(cam)
	var v := clampf(1.0 - d / 26.0, 0.0, 1.0)
	v *= v
	match e.type:
		"flash": _gun(clampi(int(e.get("w", 0)), 0, 13), v * 0.55)
		"zap": play("zap", v * 0.40, 1.0, 0.04)
		"slash": play("saw", v * 0.42, 1.0, 0.04)
		"warn": play("fall", v * 0.35, 1.5)
		"craft": play("grow", v * 0.7)
		"forge":
			match str(e.get("s", "")):
				"put": play("hit", v, 0.6)
				"go": play("boom", v * 0.5, 1.6)
				"take": play("pick", v * 0.8)
				"plug": play("zap", v * 0.7, 0.8)
				"lava": play("flame", v * 0.9, 0.6)
				"cool": play("dash", v * 0.9, 0.6)
				"miss": play("fall", v * 0.8, 1.3)
				"done": play("level", v)
		"star": play("fall", v * 0.25, 1.8)
		"hit": play("hit", v * 0.35, 1.0, 0.05)
		"boom": play("boom", v * 0.9, 1.0 if e.r > 2.0 else 1.35, 0.09)
		"die": play("die", v * 0.40, 1.0, 0.06)
		"dash": play("dash", v * 0.6)
		"wave": play("wave", v * 0.7)
		"dust": play("dust", v * 0.6)
		"note": play("note%d" % int(e.k), v * 0.8)
		"mark": play("fall", v * 0.6)
		"txt":
			if d < 2.0:
				play("level" if str(e.text).begins_with("НОВЫЙ") else "pick", 0.55, 1.0, 0.08)


## Голос каждой пушки: [звук, высота, громкость]
func _gun(w: int, v: float) -> void:
	var q: Array = [["blaster", 1.0, 1.0], ["rifle", 1.0, 1.0], ["shotgun", 1.0, 1.0], ["flame", 1.0, 1.0], ["laser", 1.0, 1.0], ["rail", 1.0, 1.0],
		["shotgun", 1.5, 0.9], ["dust", 1.6, 1.4], ["zap", 1.0, 0.8], ["rail", 1.45, 0.9], ["saw", 1.0, 0.8], ["flame", 1.7, 0.7], ["dash", 1.2, 0.9], ["rifle", 1.25, 0.8]][w]
	play(q[0], v * q[2], q[1], 0.05)


func set_air(kind: String, vol: float) -> void:
	if not ready_:
		return
	if kind != air_kind:
		air_kind = kind
		air.stream = bank.get(kind)
		if air.stream:
			air.play()
	air.volume_db = lerpf(air.volume_db, linear_to_db(maxf(0.001, vol)), 0.05)


# ------------------------------------------------------------------ музыка

## Аккорды в полутонах от ля; каждый мир звучит в своём ладу
const CHORDS := {
	"menu": [[-12, 0, 7, 12], [-15, -3, 4, 12], [-17, -5, 2, 11], [-19, -7, 0, 9]],
	"0": [[-12, 0, 4, 7], [-17, -5, 4, 9], [-15, -3, 4, 7], [-10, 2, 5, 9]],
	"1": [[-12, 0, 7, 14], [-16, -4, 3, 10], [-14, -2, 5, 12], [-12, 3, 7, 10]],
	"2": [[-12, -5, 0, 3], [-13, -5, 1, 4], [-12, -5, 0, 7], [-16, -4, 0, 3]],
	"3": [[-12, 0, 6, 11], [-14, -2, 4, 9], [-11, 1, 6, 10], [-13, -1, 4, 8]],
	"night": [[-24, -12, 0, 3], [-23, -11, -4, 1], [-24, -12, -5, 0], [-26, -14, -2, 3]],
	"bunker": [[-24, -12, -5], [-24, -12, -4], [-26, -14, -5], [-24, -12, -2]],
	"launch": [[-12, 0, 4, 7], [-10, 2, 6, 9], [-8, 4, 8, 11], [-5, 7, 11, 14]],
}
const SCALE := [0, 3, 5, 7, 10, 12, 15, 17]


func _process(dt: float) -> void:
	if not ready_:
		return
	beat_t -= dt
	if beat_t > 0.0:
		return
	var ch: Array = CHORDS.get(mood, CHORDS["menu"])[(step / 8) % 4]
	var fast := mood == "night" or mood == "launch"
	beat_t = 0.62 if fast else 0.95
	if step % 8 == 0:
		for i in ch.size():
			_note("pad", ch[i], 0.20 if i > 0 else 0.26)
	if fast and step % 4 == 0:
		_note("bass", ch[0] + 12, 0.42)
	elif not fast and step % 8 == 4 and mood != "bunker":
		_note("bass", ch[0] + 12, 0.24)
	# редкие колокольчики: мелодия не повторяется
	if rng.randf() < {"menu": 0.42, "bunker": 0.12, "night": 0.20, "3": 0.45}.get(mood, 0.34):
		var n: int = SCALE[rng.randi() % SCALE.size()] if rng.randf() < 0.4 else ch[1 + rng.randi() % (ch.size() - 1)] + 12
		_note("bell", n, rng.randf_range(0.07, 0.17))
	step += 1


# ------------------------------------------------------------------ синтез

func _synth_all() -> void:
	var b := {}
	# интерфейс
	b["hover"] = _tone(0.10, [[523.0, 0.5], [784.0, 0.15]], 0.012, 0.05, 0.16)
	b["click"] = _seq([[392.0, 0.0], [587.0, 0.06]], 0.22, 0.28)
	b["back"] = _seq([[440.0, 0.0], [330.0, 0.07]], 0.22, 0.24)
	b["pick"] = _seq([[587.0, 0.0], [880.0, 0.07]], 0.34, 0.26)
	b["level"] = _seq([[392.0, 0.0], [494.0, 0.10], [587.0, 0.20], [784.0, 0.32]], 0.9, 0.30)
	b["grow"] = _seq([[294.0, 0.0], [440.0, 0.08], [587.0, 0.17]], 0.7, 0.30)
	b["alarm"] = _seq([[196.0, 0.0], [185.0, 0.45]], 1.5, 0.36)
	b["dawn"] = _seq([[294.0, 0.0], [370.0, 0.18], [440.0, 0.36], [587.0, 0.58]], 1.8, 0.30)
	# оружие: короткий мягкий хлопок с падающим тоном
	b["blaster"] = _shot(0.16, 560.0, 190.0, 0.18, 2400.0, 0.42)
	b["rifle"] = _shot(0.12, 260.0, 95.0, 0.55, 2000.0, 0.44)
	b["shotgun"] = _shot(0.32, 170.0, 52.0, 0.85, 1500.0, 0.62)
	b["flame"] = _shot(0.26, 90.0, 70.0, 1.0, 900.0, 0.30)
	b["zap"] = _shot(0.20, 1250.0, 210.0, 0.55, 5200.0, 0.30)
	b["saw"] = _shot(0.20, 330.0, 520.0, 0.30, 2600.0, 0.32)
	b["laser"] = _shot(0.11, 420.0, 330.0, 0.05, 1800.0, 0.22)
	b["rail"] = _shot(0.75, 330.0, 48.0, 0.30, 1700.0, 0.62)
	b["hit"] = _shot(0.07, 230.0, 130.0, 0.6, 1600.0, 0.34)
	b["die"] = _shot(0.24, 200.0, 62.0, 0.55, 900.0, 0.42)
	b["boom"] = _shot(1.1, 95.0, 30.0, 0.95, 620.0, 0.85)
	b["dash"] = _whoosh(0.30, 500.0, 1500.0, 0.42)
	b["wave"] = _whoosh(0.60, 900.0, 260.0, 0.45)
	b["fall"] = _whoosh(1.5, 1300.0, 200.0, 0.40)
	b["dust"] = _shot(0.30, 120.0, 60.0, 0.9, 700.0, 0.42)
	for i in 3:
		b["step%d" % i] = _shot(0.085, 105.0 + i * 14.0, 60.0, 0.75, 750.0 + i * 120.0, 0.30)
	b["heart"] = _shot(0.30, 68.0, 42.0, 0.05, 300.0, 0.60)
	b["rocket"] = _air(3.0, 210.0, 0.75, 0.5)
	b["lift"] = _lift(5.4)
	# музыка
	for i in 4:
		var f: float = [262.0, 330.0, 392.0, 523.0][i]
		b["note%d" % i] = _tone(1.1, [[f, 0.7], [f * 2.0, 0.25], [f * 3.01, 0.08]], 0.012, 0.35, 0.55)
	b["pad"] = _pad(7.5)
	b["bell"] = _bell(3.0)
	b["bass"] = _tone(2.4, [[110.0, 0.7], [220.0, 0.22], [330.0, 0.05]], 0.06, 0.9, 0.50)
	# воздух планет
	b["air0"] = _air(5.0, 420.0, 0.30, 0.35)
	b["air1"] = _air(5.0, 760.0, 0.42, 0.75)
	b["air2"] = _air(5.0, 150.0, 0.60, 0.35)
	b["air3"] = _air(5.0, 300.0, 0.36, 0.60)
	b["airb"] = _air(5.0, 110.0, 0.50, 0.15)
	call_deferred("_synth_done", b)


func _synth_done(b: Dictionary) -> void:
	bank = b
	ready_ = true


static func _wav(d: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	# снимаем постоянную составляющую и сглаживаем края, чтобы не щёлкало
	var n := d.size()
	var out := PackedByteArray()
	out.resize(n * 2)
	var edge := mini(220, n / 4)
	for i in n:
		var v := d[i]
		if not loop:
			v *= minf(1.0, float(i) / 40.0) * minf(1.0, float(n - 1 - i) / edge)
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


## Сумма синусов с мягкой атакой и экспоненциальным затуханием
static func _tone_data(dur: float, parts: Array, attack: float, decay: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := (1.0 - exp(-t / attack)) * exp(-t / decay)
		var v := 0.0
		for p in parts:
			v += sin(TAU * p[0] * t) * p[1]
		d[i] = v * env * amp
	return d


static func _tone(dur: float, parts: Array, attack: float, decay: float, amp: float) -> AudioStreamWAV:
	return _wav(_tone_data(dur, parts, attack, decay, amp))


## Несколько нот подряд: [частота, начало]
static func _seq(notes: Array, dur: float, amp: float) -> AudioStreamWAV:
	var total := PackedFloat32Array()
	total.resize(int((dur + notes[-1][1]) * RATE))
	for nt in notes:
		var one := _tone_data(dur, [[nt[0], 0.8], [nt[0] * 2.0, 0.14], [nt[0] * 3.0, 0.04]], 0.008, dur * 0.30, amp)
		var o := int(nt[1] * RATE)
		for i in one.size():
			if o + i < total.size():
				total[o + i] += one[i]
	return _wav(total)


## Хлопок: падающий тон + шум через двойной фильтр низких частот
static func _shot(dur: float, f0: float, f1: float, noise: float, cut: float, amp: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = int(f0 * 7.0 + dur * 1000.0)
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var ph := 0.0
	var a := 0.0
	var b := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / RATE
		ph += TAU * (f1 + (f0 - f1) * exp(-k * 5.0)) / RATE
		var c := 1.0 - exp(-TAU * cut * (1.0 - 0.75 * k) / RATE)
		a += (r.randf_range(-1, 1) - a) * c
		b += (a - b) * c
		var env := (1.0 - exp(-t / 0.003)) * exp(-k * 5.0)
		d[i] = (sin(ph) * (1.0 - noise * 0.5) + b * 2.2 * noise) * env * amp
	return _wav(d)


## Шорох с плавающей окраской
static func _whoosh(dur: float, c0: float, c1: float, amp: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = int(c0 + c1)
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var k := float(i) / n
		var c := 1.0 - exp(-TAU * lerpf(c0, c1, k) / RATE)
		a += (r.randf_range(-1, 1) - a) * c
		b += (a - b) * c
		d[i] = b * 2.6 * sin(PI * pow(k, 0.7)) * amp
	return _wav(d)


## Тёплый пэд: расстроенные синусы с медленным биением
static func _pad(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := smoothstep(0.0, 2.2, t) * smoothstep(dur, dur - 3.2, t)
		var v := sin(TAU * 220.0 * t) + sin(TAU * 220.9 * t + 0.6) * 0.8 + sin(TAU * 219.2 * t + 1.9) * 0.8
		v += sin(TAU * 440.7 * t) * 0.20 * (0.6 + 0.4 * sin(t * 1.3)) + sin(TAU * 110.2 * t) * 0.45 + sin(TAU * 661.0 * t) * 0.05
		d[i] = v * env * 0.22
	return _wav(d)


static func _bell(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := sin(TAU * 440.0 * t) * exp(-t / 0.95) + sin(TAU * 881.5 * t) * 0.28 * exp(-t / 0.45) + sin(TAU * 1323.0 * t) * 0.07 * exp(-t / 0.18)
		d[i] = v * (1.0 - exp(-t / 0.010)) * 0.55
	return _wav(d)


## Бесшовный фон: шум, приглушённый фильтром, дышит медленной волной
static func _air(dur: float, cut: float, amp: float, wave: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = int(cut * 3.0)
	var n := int(dur * RATE)
	var x := int(0.8 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + x)
	var a := 0.0
	var b := 0.0
	var c := 1.0 - exp(-TAU * cut / RATE)
	for i in n + x:
		a += (r.randf_range(-1, 1) - a) * c
		b += (a - b) * c
		raw[i] = b
	var gain := amp * 1.6 * sqrt(900.0 / cut)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var v := raw[i]
		if i < x:
			# перекрёстное затухание конца с началом
			var k := float(i) / x
			v = raw[i] * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
		var t := float(i) / n
		d[i] = v * gain * (1.0 - wave * 0.5 + wave * 0.5 * sin(TAU * t) + wave * 0.2 * sin(TAU * 3.0 * t))
	return _wav(d, true)


## Лифт: мягкий гул мотора, стук дверей в начале и в конце, тихий «динь» по приезде
static func _lift(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var a := 0.0
	for i in n:
		var t := float(i) / RATE
		a += (r.randf_range(-1, 1) - a) * 0.03
		var env := smoothstep(0.25, 0.7, t) * smoothstep(dur - 0.35, dur - 0.8, t)
		var v := (sin(TAU * 58.0 * t) * 0.5 + sin(TAU * 87.4 * t) * 0.25 + a * 1.4) * env * 0.42
		for q in [0.16, dur - 0.42]:
			var dt: float = t - q
			if dt > 0.0:
				v += sin(TAU * (90.0 - 35.0 * minf(1.0, dt * 6.0)) * dt) * exp(-dt * 16.0) * 0.55
		var b: float = t - (dur - 0.34)
		if b > 0.0:
			v += sin(TAU * 660.0 * b) * exp(-b * 9.0) * 0.16
		d[i] = v
	return _wav(d)
