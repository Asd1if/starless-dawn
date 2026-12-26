extends Node
## Проигрыватель одной темы. Их два: пока старая тема уходит, новая нарастает.
## Ноты запускаются с поправкой на кадр, поэтому ритм не плавает от просадок.

const Score := preload("res://scripts/audio/sfx_score.gd")
const PRE := 0.16        # тишина в начале записей (sfx_dsp.PRE)
const AHEAD := 0.06      # на столько всё звучит позже кадра: запас на поправку
const RAGE := 1.14       # во сколько раз быстрее в ярости

var bank := {}           # общий с Sfx
var bus := 0
var key := ""
var rage := false        # что просят
var hot := false         # что играет: меняется на границе такта
var level := 0.0         # 0..1, громкость деки
var target := 0.0
var song := {}
var bars: Array = []
var step := 0
var time := 0.0         # часы деки
var ends := {}           # проигрыватель -> когда нота отзвучит
var clock := 0.0
var shots: Array = []    # отдельные ноты
var drums: Array = []    # такты ударных: свои проигрыватели, чтобы ритм не выпадал
var pads: Array = []     # петли: [проигрыватель, громкость, цель]
var rng := RandomNumberGenerator.new()
var tap := Callable()    # отладка: сюда уходит каждая нота


func setup(bus_name: String, bank_: Dictionary) -> void:
	bank = bank_
	bus = AudioServer.get_bus_index(bus_name)
	for i in 30:
		var p := AudioStreamPlayer.new()
		p.bus = bus_name
		add_child(p)
		if i < 18:
			shots.append(p)
		elif i < 20:
			drums.append(p)
		else:
			pads.append([p, 0.0, 0.0])


func start(k: String, hard: bool) -> void:
	stop()
	key = k
	song = Score.SONGS[k]
	bars = Score.bars(song)
	step = 0
	clock = 0.05
	rage = hard
	hot = hard
	target = 1.0
	var f: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0)
	AudioServer.set_bus_effect_enabled(bus, 0, song.has("cut"))
	f.cutoff_hz = song.get("cut", 10000.0)


func stop() -> void:
	key = ""
	level = 0.0
	target = 0.0
	for p in shots + drums:
		p.stop()
	for q in pads:
		q[0].stop()
		q[1] = 0.0
		q[2] = 0.0


func tick(dt: float) -> void:
	if key == "":
		return
	level = move_toward(level, target, dt / (1.6 if target > 0.0 else 2.6))
	if level <= 0.0 and target <= 0.0:
		stop()
		return
	# синус: на середине перехода громкость не проваливается
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, sin(level * PI * 0.5))) + float(Score.GAIN[key]))
	for q in pads:
		if q[0].playing:
			q[1] = move_toward(q[1], q[2], dt * 0.13)
			if q[1] <= 0.0 and q[2] <= 0.0:
				q[0].stop()
			else:
				q[0].volume_db = linear_to_db(maxf(0.0001, q[1]))
	time += dt
	clock -= dt
	if clock < -0.3:
		clock = 0.0    # игра подвисла: не догоняем пропущенное очередью
	while clock <= 0.0:
		var late := -clock
		_step(late)
		clock += float(song.t) / (RAGE if hot else 1.0)


func _step(late: float) -> void:
	var n: int = song.n
	var s := step % n
	var bar: Dictionary = bars[(step / n) % bars.size()]
	if s == 0:
		hot = rage
		for q in pads:
			q[2] = 0.0
	for t in song.tr:
		var on: bool = hot if t[4] == "R" else t[4].contains(bar.l)
		if not on:
			continue
		var o: Dictionary = t[5] if t.size() > 5 else {}
		var v: String = t[1]
		if t[0] == "pad":
			if s == 0:
				for x in bar.n:
					_pad(v, x, t[3])
			continue
		if t[0] == "drum":
			if s == 0:
				_shot("dr_" + v + ("_f" if bar.last else ""), RAGE if hot else 1.0, t[3], late)
			continue
		var line: String = Score.MELODY[key][bar.l][bar.i] if t[0] == "mel" else (t[2][bar.i % t[2].size()] if t[2] is Array else t[2])
		var i := s % line.length()
		if t[0] == "mel":
			# запись мелодии растянута на весь такт
			var every := n / line.length()
			if s % every != 0:
				continue
			i = s / every
		var c := line[i]
		if c == ".":
			continue
		var at := 12 * int(o.get("oct", 0))
		var vol: float = t[3] * rng.randf_range(0.86, 1.06)
		match t[0]:
			"mel":
				_play(v, at + Score.degree(song, "0123456789abc".find(c)), vol, late)
			"bass":
				_play(v, at + int(bar.b) + int({"r": 0, "b": 1, "t": 3, "f": 7, "o": 12}[c]), vol, late)
			"arp":
				if o.has("all"):
					for x in bar.n:
						_play(v, at + x, vol, late)
				else:
					var q := c.to_int()
					_play(v, at + int(bar.n[q % bar.n.size()]) + 12 * (q / bar.n.size()), vol, late)
			"rnd":
				if rng.randf() < o.pr:
					# чаще звук аккорда, иногда ступень лада
					var x: int = bar.n[rng.randi() % bar.n.size()] + 12
					if rng.randf() < 0.3 and song.mode != "loc" and not key.begins_with("n"):
						x = Score.degree(song, rng.randi_range(2, 8))
					_play(v, at + x, vol * rng.randf_range(0.6, 1.0), late)
	step += 1


func _play(v: String, semis: int, vol: float, late: float) -> void:
	_shot(v, pow(2.0, (semis - int(Score.VOICE[v])) / 12.0), vol, late)


func _shot(v: String, pitch: float, vol: float, late: float) -> void:
	if tap.is_valid():
		tap.call(v, pitch, vol, late, false)
	if not bank.has(v):
		return
	var from := drums if v.begins_with("dr_") else shots
	# если свободных нет, замолкает та нота, которой осталось меньше всех
	var p: AudioStreamPlayer = from[0]
	for q in from:
		if not q.playing:
			p = q
			break
		if ends.get(q, 0.0) < ends.get(p, 0.0):
			p = q
	ends[p] = time + bank[v].get_length() / pitch
	p.stream = bank[v]
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch
	# пропускаем часть тишины в начале: чем позже кадр, тем больше
	p.play(clampf(PRE - (AHEAD - late - clampf(AudioServer.get_time_to_next_mix(), 0.0, AHEAD)) * pitch, 0.0, PRE))


func _pad(v: String, semis: int, vol: float) -> void:
	var pitch := pow(2.0, (semis - int(Score.VOICE[v])) / 12.0)
	if tap.is_valid():
		tap.call(v, pitch, vol, 0.0, true)
	if not bank.has(v):
		return
	for q in pads:
		# та же нота ещё тянется с прошлого аккорда — просто держим её
		if q[0].playing and q[0].stream == bank[v] and is_equal_approx(q[0].pitch_scale, pitch):
			q[2] = vol
			return
	for q in pads:
		if not q[0].playing:
			q[0].stream = bank[v]
			q[0].pitch_scale = pitch
			q[0].volume_db = -80.0
			q[1] = 0.0
			q[2] = vol
			# петли начинаются вразнобой, чтобы биения не совпадали
			q[0].play(rng.randf_range(0.0, 3.5))
			return
