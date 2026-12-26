class_name Bot
extends RefCounted
## Игрок-автомат для проверок и показа (--play): сам ходит, стреляет, собирает детали, лазит в бункеры,
## защищает ракету, строит корабль и летит дальше. Работает только у хоста и только в сборке разработчика.

var game
var sim: Sim
var p: Dictionary
var job := {}              # {"zone", "pos", "do", "r"}: дойти и что-то сделать
var far := PackedInt32Array()
var far_for := Vector3i(-1, -1, -1)
var tick := 0.0
var stuck := 0.0
var last := Vector2.ZERO
var side := Vector2.ZERO
var wait := 0.0
var skip := {}
var said := ""
var pace := 1.0            # во сколько раз быстрее строится ракета
var guns := 0.0
var jobs_done := 0
var brief := 99            # сколько целей собрать честно, остальное выдаётся


func _init(g) -> void:
	game = g
	sim = g.sim
	pace = float(Net.debug.get("pace", "1"))
	brief = int(Net.debug.get("brief", "99"))


func _say(t: String) -> void:
	if t != said:
		said = t
		print("БОТ %s %.0f: %s" % ["корабль" if sim.ship else Defs.PLANETS[sim.camp.planet].name, sim.time, t])


func step(dt: float) -> Dictionary:
	p = sim.players[game.my_id]
	# автомат не должен проиграть посреди показа
	if p.hp < p.maxhp * 0.35:
		p.hp = p.maxhp
	for k in p.ammo:
		p.ammo[k] = maxf(p.ammo[k], 60.0)
	p.o2 = maxf(p.o2, 40.0)
	p.temp = maxf(p.temp, 40.0)
	p.bat = maxf(p.bat, 40.0)
	if sim.camp.stage == Campaign.BUILD:
		sim.camp.prog = minf(1.0, sim.camp.prog + dt * (pace - 1.0) / (Campaign.BUILD_DAYS * (Defs.DAY_LEN + Defs.NIGHT_LEN)))
	sim.camp.rhp = maxf(sim.camp.rhp, sim.camp.rmax * 0.4)
	game.hack = {}
	var out := {"mv": Vector2.ZERO, "aim": p.pos + Vector2.RIGHT * 4.0, "fire": false, "use": false}
	if p.state != 0 or p.lift > 0.0:
		return out
	guns -= dt
	if guns <= 0.0:
		guns = 9.0
		var sl := sim.rng.randi() % Defs.SLOTS
		if p.slots[sl] >= 0:
			sim._select(p, sl)
		while p.sp > 0:
			p.sp -= 1
			var q: Dictionary = Defs.SKILLS[sim.rng.randi() % Defs.SKILLS.size()]
			p.sk[q.id] = mini(int(q.max), p.sk.get(q.id, 0) + 1)
	wait -= dt
	if job.is_empty() and wait <= 0.0:
		job = _ship_job() if sim.ship else _planet_job()
		stuck = 0.0
		tick = 0.0
	if not job.is_empty():
		_say(job.say)
		tick += dt
		var to := _road(job)
		if to.distance_to(p.pos) > (job.r if p.zone == job.zone else 0.35):
			out.mv = _walk(to)
		else:
			_arrive()
		if not job.is_empty() and tick > job.get("t", 70.0):
			_say("не вышло: " + job.say)
			skip[job.key] = true
			job = {}
	# рывок, если застрял
	if out.mv != Vector2.ZERO and p.pos.distance_to(last) < 0.02:
		stuck += dt
		if stuck > 0.5:
			side = Vector2.from_angle(sim.rng.randf() * TAU)
			stuck = -0.4
	else:
		stuck = minf(0.0, stuck + dt) if stuck < 0.0 else 0.0
	if stuck < 0.0 and out.mv != Vector2.ZERO:
		out.mv = side
	last = p.pos
	if out.mv != Vector2.ZERO:
		out.aim = p.pos + out.mv * 5.0
	var e = sim._nearest_enemy(p.zone, p.pos, 10.0)
	if e != null and not sim.ship and e.state != 1 and sim._los(p.zone, p.pos, e.pos):
		out.aim = e.pos
		out.fire = true
		if job.is_empty() or job.has("hold"):
			var d: Vector2 = e.pos - p.pos
			out.mv = (-d.normalized() if d.length() < 3.5 else d.normalized().orthogonal() * 0.6)
		if p.dash_cd <= 0.0 and e.pos.distance_to(p.pos) < 1.8:
			game.act("dash")
	return out


# ------------------------------------------------------------------ дорога

func _road(j: Dictionary) -> Vector2:
	if j.zone == p.zone:
		return j.pos
	var c: Vector2i = sim.bunkers[p.zone - 1].ladder if p.zone > 0 else sim.hatches[j.zone - 1]
	return Vector2(c) + Vector2(0.5, 0.45)


func _arrive() -> void:
	if p.zone != job.zone:
		if sim.in_cabin(p):
			game.act("interact")
			# внизу решаем заново: может, сначала нужен свет или взлом
			wait = 0.5
			job = {}
		return
	if job.has("hold"):
		if job.hold.call():
			return
	else:
		job.do.call()
	jobs_done += 1
	skip[job.key] = true
	wait = job.get("rest", 0.4)
	job = {}


## Расстояния от цели до всех клеток; бот спускается по ним
func _field(to: Vector2) -> void:
	var g: Grid = sim.maps[p.zone]
	var c := Vector2i(floori(to.x), floori(to.y))
	if far_for == Vector3i(c.x, c.y, p.zone):
		return
	far_for = Vector3i(c.x, c.y, p.zone)
	far = PackedInt32Array()
	far.resize(g.w * g.h)
	far.fill(1 << 20)
	var q := PackedInt32Array([c.y * g.w + c.x])
	far[q[0]] = 0
	var i := 0
	while i < q.size():
		var a := q[i]
		i += 1
		for d in [1, -1, g.w, -g.w]:
			var n: int = a + d
			if n >= 0 and n < far.size() and far[n] == 1 << 20 and g.walkable(n % g.w, n / g.w) and not sim.struct_map.has(Sim._k(p.zone, n % g.w, n / g.w)):
				far[n] = far[a] + 1
				q.append(n)


func _walk(to: Vector2) -> Vector2:
	if p.pos.distance_to(to) < 1.2:
		return (to - p.pos).normalized() * minf(1.0, p.pos.distance_to(to) * 3.0)
	_field(to)
	var g: Grid = sim.maps[p.zone]
	var c := Vector2i(floori(p.pos.x), floori(p.pos.y))
	var best := far[c.y * g.w + c.x]
	if best >= 1 << 20:
		# дороги нет: видимо, закрыта дверь
		tick += 0.5
	var go := c
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if not g.inb(n.x, n.y) or far[n.y * g.w + n.x] >= best:
				continue
			if dx != 0 and dy != 0 and (not g.walkable(c.x + dx, c.y) or not g.walkable(c.x, c.y + dy)):
				continue
			best = far[n.y * g.w + n.x]
			go = n
	return (Vector2(go) + Vector2(0.5, 0.5) - p.pos).normalized()


func _can(zone: int, pos: Vector2) -> bool:
	if zone == 0 or p.zone != zone:
		return true
	_field(pos)
	return far[floori(p.pos.y) * sim.maps[zone].w + floori(p.pos.x)] < 1 << 20


# ------------------------------------------------------------------ что делать

func _job(key: String, say: String, zone: int, pos: Vector2, r: float, do: Callable, more := {}) -> Dictionary:
	var j := {"key": key, "say": say, "zone": zone, "pos": pos, "r": r, "do": do}
	j.merge(more)
	return j


func _press() -> void:
	game.act("interact")


func _beside(zone: int, c: Vector2i) -> Vector2:
	for d in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, -1)]:
		if sim.maps[zone].walkable(c.x + d.x, c.y + d.y):
			return Vector2(c + d) + Vector2(0.5, 0.4)
	return Vector2(c) + Vector2(0.5, 1.5)


func _planet_job() -> Dictionary:
	var c: Campaign = sim.camp
	if c.stage == Campaign.COLLECT and c.parts < Campaign.PARTS or c.fuel < Campaign.FUEL:
		var best := {}
		var bd := 1e9
		for it in sim.items:
			if (it.k == 15 or it.k == 16) and not skip.has("it%d" % it.id):
				var d: float = Vector2(sim.hatches[it.zone - 1]).distance_to(p.pos) + 40.0 if it.zone > 0 and it.zone != p.zone else p.pos.distance_to(it.pos)
				if p.zone > 0 and it.zone != p.zone:
					d += 60.0
				if d < bd:
					bd = d
					best = it
		if best.is_empty() or jobs_done >= brief:
			c.parts = Campaign.PARTS
			c.fuel = Campaign.FUEL
			_say("остальное выдано")
			return {}
		if p.zone > 0:
			var b: Dictionary = sim.bunkers[p.zone - 1]
			if not sim._powered(p.zone):
				return _job("gen%d" % p.zone, "запускаю генератор", p.zone, _beside(p.zone, b.gen), 0.6, _press)
			for i in Gear.objs(b).size():
				var o: Dictionary = b.obj[i]
				if o.k != Gear.DECOR and o.k != Gear.VENT and not skip.has("g%d:%d" % [p.zone, i]) and _can(p.zone, _beside(p.zone, o.c)):
					p.scrap = maxi(p.scrap, 30)
					return _job("g%d:%d" % [p.zone, i], "прибор %d" % o.k, p.zone, _beside(p.zone, o.c), 0.5, _press, {"t": 25.0})
			if best.zone == p.zone and not _can(p.zone, best.pos) and sim.maps[p.zone].at(b.term.x, b.term.y) == Defs.T.TERM:
				return _job("term%d" % p.zone, "взламываю терминал", p.zone, _beside(p.zone, b.term), 0.6, func(): game.act("hack:ok"))
		return _job("it%d" % best.id, "иду за %s, зона %d" % ["деталью" if best.k == 15 else "топливом", best.zone], best.zone, best.pos, 0.3, func(): pass, {"t": 90.0})
	var pad := _by_rocket()
	if not c.quest.done:
		c.quest.done = true
		_say("задание планеты зачтено")
	match c.stage:
		Campaign.COLLECT, Campaign.READY:
			return _job("go%d" % c.stage, "к ракете", 0, pad, 0.5, _press) if not skip.has("go%d" % c.stage) else _again("go%d" % c.stage)
		Campaign.BUILD:
			for i in 7:
				if not skip.has("w%d" % i):
					p.scrap = maxi(p.scrap, 60)
					var a := PI * (0.15 + i * 0.117)
					var w: Vector2 = c.pad + Vector2(cos(a), sin(a)) * 6.0
					return _job("w%d" % i, "строю оборону", 0, w, 1.2, func(): game.act("%s:%d:%d" % ["tur" if i % 3 == 1 else "bar", floori(w.x), floori(w.y) + 1]), {"t": 12.0})
			return _job("def", "держу оборону", 0, pad, 1.5, _press, {"hold": func(): return c.stage == Campaign.BUILD, "t": 9999.0})
		Campaign.LAUNCH:
			if p.get("aboard", false):
				return {}
			return _job("in", "сажусь в ракету", 0, pad, 0.5, _press, {"rest": 2.0})
	return {}


## Клетка у ракеты, откуда до неё достаёт рука
func _by_rocket() -> Vector2:
	var g: Grid = sim.maps[0]
	var o := Vector2i(sim.camp.pad)
	for dy in range(5, -5, -1):
		for dx in [0, 1, -1, 2, -2, 3, -3]:
			if g.at(o.x + dx, o.y + dy) == Defs.T.ROCKET:
				for q in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
					var n: Vector2i = o + Vector2i(dx, dy) + q
					if g.walkable(n.x, n.y) and not sim.struct_map.has(Sim._k(0, n.x, n.y)):
						return Vector2(n) + Vector2(0.5, 0.5)
	return sim.camp.pad + Vector2(0, 3.4)


func _again(k: String) -> Dictionary:
	skip.erase(k)
	return {}


func _ship_job() -> Dictionary:
	var h: Dictionary = sim.hull
	var s := sim.ship
	if s.bi >= 0:
		return {}
	var at := {}
	for o in sim.bunkers[0].obj:
		at[o.k * 10 + maxi(0, o.m)] = o
	if not skip.has("vera"):
		return _job("vera", "говорю с Верой", 1, _beside(1, at[Gear.VERA * 10].c), 0.4, _press, {"rest": 2.5})
	for i in 7:
		if h.got[i] > 0 and h.lvl[i] == 0:
			p.scrap = maxi(p.scrap, 100)
			return _job("dock%d" % i, "собираю модуль %d" % i, 1, _beside(1, at[Gear.DOCK * 10 + i].c), 0.4, func():
				for k in 8:
					game.act("interact"), {"rest": Ship.ASM_T + 0.5})
	for i in 7:
		if h.lvl[i] > 0 and i == s._stage() and not skip.has("mod%d" % i):
			return _job("mod%d" % i, "смотрю модуль %d" % i, 1, _beside(1, at[Gear.MODULE * 10 + i].c), 0.5, _press, {"rest": 1.5})
	if s.course == Ship.HOME:
		return _job("home", "домой!", 1, _beside(1, at[Gear.NAV * 10].c), 0.6, _press, {"rest": 99.0})
	if p.get("aboard", false):
		return {}
	return _job("cap", "в капсулу", 1, _beside(1, at[Gear.CAPSULE * 10].c), 0.6, _press, {"rest": 99.0})
