class_name Campaign
extends RefCounted
## Сюжет забега: собрать детали ракеты и топливо, построить её за 5 дней под атаками, улететь.
## Здесь же климат планеты, станции инфраструктуры и погода. Работает только у хоста.

const PARTS := 5
const FUEL := 6
const BUILD_DAYS := 5.0
const LAUNCH_T := 40.0

enum { COLLECT, BUILD, READY, LAUNCH, FLOWN }

var sim: Sim
var planet := 0
var stage := COLLECT
var parts := 0
var fuel := 0
var prog := 0.0            # 0..1
var rhp := 1500.0
var rmax := 1500.0
var countdown := LAUNCH_T
var goals: Array = []      # {"kind", "id", "pos", "known", "done"}; kind: 0 деталь, 1 топливо, 2 площадка, 3 станция
var pad := Vector2.ZERO
var pad_zone: Dictionary   # цель для монстров, притворяется игроком
var weather := 0.0         # 0..1, сила бури
var weather_t := 60.0
var storming := false
var meteors: Array = []
var met_t := 20.0
var warn_t := 0.0
var scan_t := 0.0
var launched := false
var quest := Quest.new()


func setup(s: Sim, planet_: int) -> void:
	sim = s
	planet = planet_
	pad = Vector2(sim.world.pad) + Vector2(0.5, 0.5)
	pad_zone = {"id": -1, "pos": pad + Vector2(0, 2.6), "zone": 0, "inp": {"mv": Vector2.ZERO}, "state": 0, "rocket": true}
	if sim.mode != "coop":
		quest.setup(s, planet)
		return
	for c in sim.world.parts:
		_goal(0, 15, Vector2(c) + Vector2(0.5, 0.5), 0, Vector2(c))
		_guard(Vector2(c), 3)
	# остальные детали лежат в хранилищах бункеров; лишних на карте нет
	var far := range(mini(Quest.SEA, sim.hatches.size()))
	far.sort_custom(func(a, b): return sim.hatches[a].distance_to(Vector2i(sim.world.spawn)) > sim.hatches[b].distance_to(Vector2i(sim.world.spawn)))
	for i in mini(Loot.PARTS_MAP - sim.world.parts.size(), far.size()):
		var bi: int = far[i * 2 + 1] if i * 2 + 1 < far.size() else far[i]
		var d: Vector2i = sim.bunkers[bi].doors[0]
		_goal(0, 15, Vector2(d) + Vector2(0.5, -2.5), bi + 1, Vector2(sim.hatches[bi]))
	for c in sim.world.fuels:
		_goal(1, 16, Vector2(c) + Vector2(0.5, 0.5), 0, Vector2(c))
		_guard(Vector2(c), 1)
	goals.append({"kind": 2, "id": -1, "pos": pad, "known": false, "done": false})
	for c in sim.world.stations:
		goals.append({"kind": 3, "id": -1, "pos": Vector2(c) + Vector2(0.5, 0.5), "known": false, "done": false})
	quest.setup(s, planet)


func _goal(kind: int, item: int, pos: Vector2, zone: int, mark: Vector2) -> void:
	goals.append({"kind": kind, "id": sim.next_id, "pos": mark + Vector2(0.5, 0.5), "known": false, "done": false})
	sim._drop([item, 1], pos, zone, -1.0)


func _guard(c: Vector2, n: int) -> void:
	for i in n:
		var p := sim._spawn_point(c, 2.0, 5.0)
		sim.spawn_enemy([0, 2, 0, 1][i % 4], p, 0).asleep = true


func active() -> bool:
	return sim.mode == "coop"


# ------------------------------------------------------------------ цикл

func update(dt: float) -> void:
	if not active():
		return
	_scan(dt)
	quest.update(dt)
	_weather(dt)
	match stage:
		BUILD:
			if rhp > 0.0:
				prog = minf(1.0, prog + dt / (BUILD_DAYS * (Defs.DAY_LEN + Defs.NIGHT_LEN)))
			if prog >= 1.0:
				stage = READY
				sim._msg("РАКЕТА ГОТОВА! " + ("Заправь её: топлива %d из %d." % [fuel, FUEL] if fuel < FUEL else "Можно стартовать."), "aaff66")
		LAUNCH:
			var near := 0
			var alive := 0
			for p in sim.players.values():
				if p.state != 2:
					alive += 1
					if p.zone == 0 and p.pos.distance_to(pad) < 8.0:
						near += 1
			if near == alive:
				countdown -= dt
			else:
				warn_t -= dt
				if warn_t <= 0.0:
					warn_t = 6.0
					sim._msg("Отсчёт стоит: все должны быть у ракеты!", "ffaa55")
			if countdown <= 0.0:
				stage = FLOWN
				countdown = 6.0
				sim.enemies.clear()
				sim._ev({"type": "boom", "x": pad.x, "y": pad.y + 1.5, "z": 0, "r": 6.0})
				sim._msg("ВЗЛЁТ!", "ffe066")
		FLOWN:
			countdown -= dt
			if countdown <= 0.0:
				launched = true


## Радиус, в котором игроки замечают цели
func _scan(dt: float) -> void:
	scan_t -= dt
	if scan_t > 0.0:
		return
	scan_t = 0.4
	for g in goals:
		if g.known:
			continue
		for p in sim.players.values():
			if p.zone == 0 and p.state == 0 and p.pos.distance_to(g.pos) < 22.0 + 12.0 * sim.rk(p, "scan"):
				g.known = true
				if g.kind == 2:
					sim._msg("Найдена ракетная станция! Неси детали сюда.", "7dfff2")
				elif g.kind == 3:
					sim._msg("Рядом станция: %s. Запусти её (10 лома)." % Defs.PLANETS[planet].station, "7dfff2")


func picked(it: Dictionary, p: Dictionary) -> void:
	for g in goals:
		if g.id == it.id:
			g.done = true
			g.known = true
	if it.k == 15 and parts >= PARTS:
		p.scrap = mini(200, p.scrap + 25)
		sim._msg("Запасная деталь: разобрана на 25 лома", "ffe066", p.id)
	elif it.k == 16 and fuel >= FUEL:
		p.ammo.fuel = minf(sim.ammo_max(p, "fuel"), p.ammo.fuel + 100.0)
		sim._msg("Запасная канистра: +100 горючего для огнемёта", "ffb066", p.id)
	elif it.k == 15:
		parts += 1
		sim._msg("%s нашёл деталь ракеты: %s (%d/%d)" % [p.name, Defs.PART_NAMES[(parts - 1) % PARTS], parts, PARTS], "ffe066")
		if parts == PARTS:
			sim._msg("Все детали собраны! Неси их на ракетную станцию.", "aaff66")
	else:
		fuel += 1
		sim._msg("Топливо для ракеты: %d/%d" % [fuel, FUEL], "ffb066")


func use_station(p: Dictionary, c: Vector2i) -> void:
	if p.scrap < 10:
		sim._msg("Для запуска станции нужно 10 лома", "ffaa55", p.id)
		return
	p.scrap -= 10
	sim._set_tile(0, c.x, c.y, Defs.T.STATION_ON)
	var pos := Vector2(c) + Vector2(0.5, 0.5)
	sim._ev({"type": "wave", "x": pos.x, "y": pos.y, "z": 0})
	var left: Array = []
	for g in goals:
		if g.kind == 3 and g.pos.distance_to(pos) < 1.0:
			g.done = true
			g.known = true
		elif not g.known and g.kind != 3:
			left.append(g)
	left.sort_custom(func(a, b): return a.pos.distance_to(pos) < b.pos.distance_to(pos))
	for i in mini(4, left.size()):
		left[i].known = true
	sim._msg("%s работает! На карте отмечены ближайшие цели." % Defs.PLANETS[planet].station, "aaff66")


func use_rocket(p: Dictionary) -> void:
	match stage:
		COLLECT:
			if parts < PARTS:
				sim._msg("Не хватает деталей: %d из %d" % [parts, PARTS], "ffaa55", p.id)
				return
			stage = BUILD
			rmax = 1500.0 + 300.0 * _best("rocket")
			rhp = rmax
			sim._msg("Сборка началась! Нужно продержаться %d дней. Ночью монстры пойдут на ракету — строй оборону." % int(BUILD_DAYS), "ffe066")
		BUILD, READY:
			if rhp < rmax and p.scrap >= 3:
				p.scrap -= 3
				rhp = minf(rmax, rhp + 120.0 * (1.0 + 0.3 * sim.rk(p, "rocket")))
				sim._txt(p.pos, 0, "ремонт", "aaff66")
			elif rhp < rmax:
				sim._msg("Для ремонта нужно 3 лома", "ffaa55", p.id)
			elif stage == BUILD:
				sim._msg("Сборка: %d%%. Топливо: %d/%d" % [int(prog * 100.0), fuel, FUEL], "9fe8ff", p.id)
			elif fuel < FUEL:
				sim._msg("Не хватает топлива: %d из %d" % [fuel, FUEL], "ffaa55", p.id)
			elif not quest.done:
				sim._msg("Рано взлетать. " + quest.goal_text(), "ffaa55", p.id)
			else:
				stage = LAUNCH
				countdown = LAUNCH_T
				sim._msg("ПУСК ЧЕРЕЗ %d СЕКУНД! Рёв двигателей слышит вся планета!" % int(LAUNCH_T), "ff5555")
				for i in 5:
					raid_at_pad(3 + sim.threat() / 2)


func _best(skill: String) -> int:
	var b := 0
	for p in sim.players.values():
		b = maxi(b, sim.rk(p, skill))
	return b


## Монстры, которые идут ломать ракету
func raid_at_pad(n: int) -> void:
	var c := sim._spawn_point(pad, 27.0, 36.0)
	for i in n:
		var e := sim.spawn_enemy(sim._pick_type(sim.threat()), c + Vector2(sim.rng.randf_range(-1.5, 1.5), sim.rng.randf_range(-1.5, 1.5)), 0)
		if not sim.maps[0].walkable(floori(e.pos.x), floori(e.pos.y)):
			e.pos = c
		e.goal = true


func defended() -> bool:
	return stage == BUILD or stage == READY or stage == LAUNCH


func hurt_rocket(amt: float) -> void:
	if not defended() or rhp <= 0.0:
		return
	rhp -= amt
	warn_t -= amt * 0.05
	if warn_t <= 0.0:
		warn_t = 8.0
		sim._msg("Ракету атакуют! Прочность %d%%" % int(100.0 * maxf(0.0, rhp) / rmax), "ff5555")
	if rhp <= 0.0:
		prog = maxf(0.0, prog - 1.0 / BUILD_DAYS)
		rhp = rmax * 0.5
		if stage != BUILD:
			stage = BUILD
			prog = minf(prog, 0.9)
		sim._ev({"type": "boom", "x": pad.x, "y": pad.y, "z": 0, "r": 4.0})
		sim._msg("Ракета повреждена: потерян целый день работы!", "ff5555")


# ------------------------------------------------------------------ климат

## Рядом источник, который спасает от климата планеты?
func sheltered(p: Dictionary) -> bool:
	if p.pos.distance_to(sim.world.crash) < 6.0:
		return true
	for g in goals:
		if g.kind == 3 and g.done and p.pos.distance_to(g.pos) < 9.0:
			return true
	for s in sim.structs:
		if s.type == 2 and s.zone == 0 and p.pos.distance_to(s.pos) < 5.0:
			return planet != 2
	if planet == 2:
		# на вулканической планете холодят кристаллы
		var c := Vector2i(floori(p.pos.x), floori(p.pos.y))
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if sim.maps[0].at(c.x + dx, c.y + dy) == Defs.T.CRYSTAL:
					return true
	return false


func climate(p: Dictionary, dt: float) -> void:
	if planet == 0 or not active():
		p.temp = 100.0
		return
	if p.zone > 0:
		p.temp = minf(100.0, p.temp + 10.0 * dt)
		return
	p.shel_t -= dt
	if p.shel_t <= 0.0:
		p.shel_t = 0.3
		p.shel = sheltered(p)
	if p.shel:
		p.temp = minf(100.0, p.temp + 16.0 * dt)
		return
	var k := 0.85
	match planet:
		1: k = 1.35 if sim.night else 0.80
		2: k = 0.35 if sim.night else 1.05
		3: k = 0.72     # костров здесь нет, поэтому фильтра хватает дольше
	k *= 0.8 * (1.0 + weather)     # карта большая, до укрытия идти дольше
	p.temp = maxf(0.0, p.temp - k * (1.0 - 0.16 * sim.rk(p, "thermal")) * dt)
	if p.temp <= 0.0:
		sim._hurt_player(p, 4.0 * dt, true)


func _weather(dt: float) -> void:
	weather_t -= dt
	if weather_t <= 0.0:
		storming = not storming
		weather_t = sim.rng.randf_range(25.0, 40.0) if storming else sim.rng.randf_range(60.0, 110.0)
		if planet > 0:
			sim._msg(Defs.PLANETS[planet].storm if storming else "Буря стихает.", "ffaa55" if storming else "9fe8ff")
	weather = move_toward(weather, 1.0 if storming and planet > 0 else 0.0, dt * 0.25)
	# метеоритный дождь на вулканической планете
	if planet == 2:
		met_t -= dt * (1.0 + weather * 5.0)
		if met_t <= 0.0:
			met_t = sim.rng.randf_range(9.0, 16.0)
			var p = sim._random_alive(true)
			if p != null and p.zone == 0:
				var pos: Vector2 = p.pos + Vector2(sim.rng.randf_range(-5, 5), sim.rng.randf_range(-4, 4))
				meteors.append({"pos": pos, "t": 1.7})
				sim._ev({"type": "mark", "x": pos.x, "y": pos.y, "z": 0, "r": 2.6})
	var keep: Array = []
	for m in meteors:
		m.t -= dt
		if m.t <= 0.0:
			sim._explode(m.pos, 0, 2.6, 45.0)
		else:
			keep.append(m)
	meteors = keep


func snap() -> Dictionary:
	var mk := PackedFloat32Array()
	for g in goals:
		# лишние детали и канистры на карте не показываем, когда комплект собран
		if (g.kind == 0 and parts >= PARTS) or (g.kind == 1 and fuel >= FUEL):
			continue
		if g.known and (not g.done or g.kind == 3):
			mk.append_array([g.kind + (0.5 if g.done else 0.0), g.pos.x, g.pos.y])
	for q in quest.marks():
		mk.append_array([5.0, q.x, q.y])
	return {"q": quest.snap(), "st": stage, "pa": parts, "fu": fuel, "pr": prog, "hp": rhp / rmax, "cd": countdown, "pl": planet, "we": weather, "mk": mk}
