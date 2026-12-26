extends Node
## Звук игры (автозагрузка "Sfx"). Всё синтезируется кодом в фоновом потоке, файлов нет.
## Рецепты звуков — sfx_dsp.gd, партитуры — sfx_score.gd, проигрыватель темы — sfx_deck.gd.
## Эффекты готовятся сразу, музыка и воздух — когда понадобятся.

const Dsp := preload("res://scripts/audio/sfx_dsp.gd")
const Score := preload("res://scripts/audio/sfx_score.gd")
const Deck := preload("res://scripts/audio/sfx_deck.gd")
const VOICES := 22
## Редкие звуки поверх воздуха: [звук, пауза от, до, громкость]
const EXTRA := {"air0": ["chirp", 5.0, 14.0, 0.45], "air1": ["gust", 9.0, 22.0, 0.5], "air2": ["lavapop", 4.0, 13.0, 0.4], "air3": ["spore", 6.0, 15.0, 0.4],
	"air4": ["thunder", 9.0, 24.0, 0.6], "air5": ["whalefar", 14.0, 34.0, 0.4], "air6": ["gulp", 6.0, 16.0, 0.4], "airb": ["drip", 4.0, 15.0, 0.4], "air_ship": ["creak", 14.0, 36.0, 0.22]}

var bank := {}               # имя -> AudioStreamWAV
var pool: Array = []
var last := {}               # имя -> когда звучало (чтобы не сливалось в кашу)
var ready_ := false          # эффекты готовы (музыка досинтезируется сама)
var air: AudioStreamPlayer   # фон планеты: ветер, гул, споры
var air_old: AudioStreamPlayer   # прежний фон, уходит
var air_kind := ""
var air_vol := 0.0
var air_on := 0.0            # 0..1, нарастание нового фона
var air_t := 8.0             # до редкого звука поверх фона
## Что играть: menu, ship, launch, 0..6 — планеты; night, bunker, boss, bossrage — с номером планеты
## или без него (тогда берётся последняя планета)
var mood := "menu"
var world := 0               # последняя планета
var decks: Array = []
var rng := RandomNumberGenerator.new()

# фоновый синтез
var thread: Thread
var lock := Mutex.new()
var bell := Semaphore.new()
var queue: Array = []        # имена на синтез, срочные впереди
var quit := false
var asked := {}              # что уже заказано
var wanted := ["menu", ""]   # тема и воздух, которых ждём: заказываем один раз


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in [["Music", "Master"], ["Sfx", "Master"], ["MusicA", "Music"], ["MusicB", "Music"]]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b[0])
		AudioServer.set_bus_send(i, b[1])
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
	for b in ["MusicA", "MusicB"]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(b), AudioEffectLowPassFilter.new())
		var k := Deck.new()
		add_child(k)
		k.setup(b, bank)
		decks.append(k)
	air = _player("Sfx")
	air_old = _player("Sfx")
	_want(Dsp.UI + Score.voices("menu") + Dsp.GAME, false)
	thread = Thread.new()
	thread.start(_work, Thread.PRIORITY_LOW)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _exit_tree() -> void:
	if thread:
		lock.lock()
		quit = true
		lock.unlock()
		bell.post()
		thread.wait_to_finish()
		thread = null


# ------------------------------------------------------------------ фоновый синтез

## Заказать звуки. Срочные встают в начало очереди
func _want(ids: Array, urgent: bool) -> void:
	lock.lock()
	var add := []
	for id in ids:
		if bank.has(id):
			continue
		if not asked.has(id):
			asked[id] = true
			add.append(id)
		elif urgent and queue.has(id):
			queue.erase(id)
			add.append(id)
	queue = add + queue if urgent else queue + add
	lock.unlock()
	if not add.is_empty():
		bell.post()


func _work() -> void:
	var dsp := Dsp.new()
	while true:
		bell.wait()
		while true:
			lock.lock()
			var stop := quit
			var id: String = "" if queue.is_empty() else queue.pop_front()
			lock.unlock()
			if stop:
				return
			if id == "":
				break
			_got.call_deferred(id, dsp.make(id))


func _got(id: String, w: AudioStreamWAV) -> void:
	if w:
		bank[id] = w
	if not ready_:
		ready_ = (Dsp.UI + Dsp.GAME).all(func(q): return bank.has(q))


## Отладка: синтезировать вообще всё (выгрузка в файлы, проверки)
func build_all() -> void:
	_want(Dsp.names(), false)
	while not Dsp.names().all(func(q): return bank.has(q)):
		await get_tree().process_frame


## Сменилась планета: чужие голоса и воздух больше не держим в памяти
func _forget() -> void:
	var keep := Dsp.UI + Dsp.GAME + ["rocket", "airb", "air_ship", "drip", "creak", "air%d" % world, EXTRA["air%d" % world][0], air_kind]
	for k in ["menu", "ship", "launch"] + _near(world):
		keep += Score.voices(k)
	for d in decks:
		if d.key != "":
			keep += Score.voices(d.key)
	lock.lock()
	for id in bank.keys() + queue:
		if not keep.has(id):
			bank.erase(id)
			queue.erase(id)
			asked.erase(id)
	lock.unlock()
	wanted = ["", ""]


static func _near(pl: int) -> Array:
	return [str(pl), "night%d" % pl, "bunker%d" % pl, "boss%d" % pl]


# ------------------------------------------------------------------ воспроизведение

## Проиграть звук. vol — 0..1, gap — минимальная пауза между повторами
func play(snd: String, vol := 1.0, pitch := 1.0, gap := 0.04) -> void:
	if vol < 0.02:
		return
	if not bank.has(snd):
		if not asked.has(snd) and Dsp.names().has(snd):
			_want([snd], true)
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


## Звуки по событиям симуляции
func event(e: Dictionary, cam: Vector2, zone: int, mine: bool) -> void:
	if int(e.get("z", zone)) != zone:
		return
	var d := Vector2(e.get("x", cam.x), e.get("y", cam.y)).distance_to(cam)
	var v := clampf(1.0 - d / 26.0, 0.0, 1.0)
	v *= v
	# большое слышно издалека
	var far := clampf(1.0 - d / 48.0, 0.0, 1.0)
	match e.type:
		"flash": _gun(clampi(int(e.get("w", 0)), 0, 20), v * 0.55)
		"zap": play("zap", v * 0.40, 1.0, 0.04)
		"shout": play("wave", v * 0.7, 1.5, 0.05)
		"acid": play("bubble", v * 0.8, 0.8, 0.08)
		"rope": play("tug", v * 0.6, 1.4, 0.05)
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
		"snd":
			# любой звук банка по имени: s — имя, v — громкость, p — высота, far — слышно издалека
			play(str(e.get("s", "")), (far if e.get("far", false) else v) * float(e.get("v", 0.8)), float(e.get("p", 1.0)))
		"roar": play("roar%d" % posmod(int(e.get("k", 0)), 4), far * 0.9, 1.0, 0.5)
		"bolt", "treefall", "wallbreak", "split", "dive", "emerge": play(e.type, far * 0.85, 1.0, 0.08)
		"beat": play("beat", far * 0.7, 1.0, 0.3)
		"jelly": play("jelly", v * 0.5, 1.0, 0.8)
		"chip": play("chop", v * 0.55, 1.0, 0.09)
		"fell":
			if int(e.get("k", 0)) == 1:
				play("wallbreak", far * 0.6, 1.2, 0.08)
			else:
				play("treefall", far * 0.8, 1.0, 0.08)
		"gnaw": play("gnaw", v * 0.55, 1.0, 0.10)
		"chop", "repair", "bubble", "totem", "tug", "module", "door", "terminal", "lever", "vent": play(e.type, v * 0.8, 1.0, 0.06)


## Голос каждой пушки: [звук, высота, громкость]
func _gun(w: int, v: float) -> void:
	var q: Array = [["blaster", 1.0, 1.0], ["rifle", 1.0, 1.0], ["shotgun", 1.0, 1.0], ["flame", 1.0, 1.0], ["laser", 1.0, 1.0], ["rail", 1.0, 1.0],
		["shotgun", 1.5, 0.9], ["dust", 1.6, 1.4], ["zap", 1.0, 0.8], ["rail", 1.45, 0.9], ["saw", 1.0, 0.8], ["flame", 1.7, 0.7], ["dash", 1.2, 0.9], ["rifle", 1.25, 0.8],
		["saw", 1.5, 0.7], ["rail", 1.8, 0.7], ["tug", 0.7, 1.0], ["bubble", 0.7, 1.2], ["blaster", 1.6, 0.9], ["dust", 1.2, 1.2], ["wave", 1.4, 0.9]][w]
	play(q[0], v * q[2], q[1], 0.05)


## Фон места. Зовётся каждый кадр; при смене старый фон уходит, новый нарастает
func set_air(kind: String, vol: float) -> void:
	air_vol = vol
	if kind.length() == 4 and kind[3].is_valid_int():
		_go(int(kind[3]))
	if kind == air_kind:
		return
	if not bank.has(kind):
		if wanted[1] != kind and Dsp.AIR.has(kind):
			wanted[1] = kind
			_want([kind], ready_)
		return
	air_kind = kind
	air_t = rng.randf_range(4.0, 10.0)
	var p := air_old
	air_old = air
	air = p
	air.stream = bank[kind]
	air.volume_db = -80.0
	air.play()
	air_on = 0.0
	if EXTRA.has(kind):
		_want([EXTRA[kind][0]], false)


func _air_step(dt: float) -> void:
	if air_kind == "":
		return
	air_on = minf(1.0, air_on + dt / 1.8)
	air.volume_db = lerpf(air.volume_db, linear_to_db(maxf(0.001, air_vol * sin(air_on * PI * 0.5))), 1.0 - exp(-dt * 6.0))
	if air_old.playing:
		air_old.volume_db -= dt * 22.0
		if air_old.volume_db < -60.0:
			air_old.stop()
	if EXTRA.has(air_kind):
		air_t -= dt
		if air_t <= 0.0:
			var q: Array = EXTRA[air_kind]
			air_t = rng.randf_range(q[1], q[2])
			play(q[0], q[3] * rng.randf_range(0.5, 1.0) * clampf(air_vol * 2.0, 0.0, 1.0), rng.randf_range(0.8, 1.2))


# ------------------------------------------------------------------ музыка

## Запомнить планету: от неё зависят безымянные night, bunker, boss
func _go(pl: int) -> void:
	if pl != world and pl >= 0 and pl <= 6:
		world = pl
		_forget()


## Настроение -> [тема, ярость]
func _theme(m: String) -> Array:
	if m.is_valid_int():
		_go(int(m))
	var hard := m.begins_with("bossrage")
	if hard:
		m = "boss" + m.substr(8)
	if m == "night" or m == "bunker" or m == "boss":
		m += str(world)
	return [m if Score.SONGS.has(m) else "menu", hard]


func _process(dt: float) -> void:
	_air_step(dt)
	_music(dt)


func _music(dt: float) -> void:
	var w := _theme(mood)
	var on: Node = null
	var free: Node = null
	for d in decks:
		if d.key == w[0]:
			on = d
		elif d.key == "":
			free = d
	if on == null:
		# новая тема вступает, когда готовы её голоса и свободна дека; до тех пор играет прежняя
		var need := Score.voices(w[0])
		if not need.all(func(q): return bank.has(q)):
			if wanted[0] != w[0]:
				wanted[0] = w[0]
				_want(need, true)
		else:
			for d in decks:
				d.target = 0.0
			if free:
				on = free
				on.start(w[0], w[1])
				if w[0].right(1).is_valid_int():
					# заранее, не спеша: ночь, бункер и босс этой же планеты
					for k in _near(int(w[0].right(1))):
						_want(Score.voices(k), false)
	if on:
		on.rage = w[1]
		for d in decks:
			d.target = 1.0 if d == on else 0.0
	for d in decks:
		d.tick(dt)
