class_name Happen
extends RefCounted
## Находки на карте и случайные события: телепорты, роботы, грузы, логова.
## Всё считает хост; клиентам уходит короткий список snap(): [вид, x, y, зона, состояние, номер].

# номера 0 и 1 раньше занимали торговец и верстак; старые сохранения их помнят
enum { CARGO = 2, TELE, ROBOT, ALTAR, SIREN, DIG, SLOT, LAIR, BOT }
const N := 6
const HOLD := {CARGO: 3.0, DIG: 2.2, ROBOT: 2.0}      # где нужно держать E
const NAMES := ["", "", "Груз", "Телепорт", "Сломанный робот", "Алтарь", "Сирена", "Тайник", "Автомат удачи", "Логово", "Робот"]

var sim: Sim
var spots: Array = []       # {"id", "kind", "pos", "zone", "st", "t", ...}
var next := 45.0            # когда следующее событие
var last := ""
var dark := 0.0             # затмение: 0..1
var dark_t := 0.0
var fall: Array = []        # падающие подарки звездопада: {"pos", "t"}


func setup(s: Sim) -> void:
	sim = s
	var ok := _reach()
	var g: Grid = sim.maps[0]
	var crash: Vector2 = sim.world.spawn
	var plan := {TELE: 4, ROBOT: 3, ALTAR: 3, SIREN: 2, DIG: 8, SLOT: 3, LAIR: 1}
	if sim.mode != "coop":
		plan.erase(LAIR)
	for kind in plan:
		var left: int = plan[kind]
		for i in 900:
			if left <= 0:
				break
			var c := Vector2i(sim.rng.randi_range(14, g.w - 15), sim.rng.randi_range(14, g.h - 15))
			if ok[c.y * g.w + c.x] == 0 or not _open(c):
				continue
			var p := Vector2(c) + Vector2(0.5, 0.5)
			if p.distance_to(crash) < (60.0 if kind == LAIR else 16.0) or p.distance_to(sim.camp.pad) < 13.0 or not _free(p, 9.0, 55.0 if kind == TELE else 28.0, kind):
				continue
			_add(kind, p, 0)
			left -= 1
	for q in spots:
		if q.kind == LAIR:
			var e := sim.spawn_enemy(Defs.LAIR_BOSS[sim.camp.planet], q.pos, 0)
			e.asleep = true
			q.boss = e.id


func _add(kind: int, pos: Vector2, zone: int) -> Dictionary:
	var q := {"id": sim.next_id, "kind": kind, "pos": pos, "zone": zone, "st": 0.0, "t": 0.0, "known": false}
	sim.next_id += 1
	spots.append(q)
	return q


## Куда вообще можно дойти от корабля
func _reach() -> PackedByteArray:
	var g: Grid = sim.maps[0]
	var ok := PackedByteArray()
	ok.resize(g.w * g.h)
	var s: Vector2 = sim.world.spawn
	var st := PackedInt32Array([floori(s.y) * g.w + floori(s.x)])
	ok[st[0]] = 1
	var i := 0
	while i < st.size():
		var c := st[i]
		i += 1
		for d in [1, -1, g.w, -g.w]:
			var n: int = c + d
			if n >= 0 and n < ok.size() and ok[n] == 0 and g.walkable(n % g.w, n / g.w):
				ok[n] = 1
				st.append(n)
	return ok


func _open(c: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var t: int = sim.maps[0].at(c.x + dx, c.y + dy)
			if not sim.maps[0].walkable(c.x + dx, c.y + dy) or t == Defs.T.SHALLOW or t == Defs.T.BRIDGE or t == Defs.T.HATCH or t == Defs.T.PAD:
				return false
	return true


func _free(p: Vector2, r: float, same: float, kind: int) -> bool:
	for h in sim.hatches:
		if Vector2(h).distance_to(p) < 11.0:
			return false
	for q in spots:
		if q.zone == 0 and q.pos.distance_to(p) < (same if q.kind == kind else r):
			return false
	return true


func _near(c: Vector2, r0: float, r1: float) -> Vector2:
	for i in 60:
		var p := sim._spawn_point(c, r0, r1)
		if _open(Vector2i(p)) and sim._los(0, c, p):
			return p
	return sim._spawn_point(c, r0, r1)


# ------------------------------------------------------------------ кнопка E

func at(p: Dictionary, kinds: Array, r := 1.9):
	for q in spots:
		if q.zone == p.zone and kinds.has(q.kind) and q.pos.distance_to(p.pos) < r:
			return q
	return null


func use(p: Dictionary) -> bool:
	for q in spots:
		if q.zone != p.zone or q.pos.distance_to(p.pos) > 1.9:
			continue
		match q.kind:
			TELE: _tele(p, q)
			ALTAR:
				if q.st > 0.0:
					continue
				_altar(p, q)
			SIREN:
				if q.st > 0.0:
					continue
				q.st = 0.01
				q.t = 0.0
				q.wave = 0
				q.mobs = []
				sim._msg("%s включает сирену! Продержись три волны, и тайник откроется." % p.name, "ffaa55")
				sim._ev({"type": "wave", "x": q.pos.x, "y": q.pos.y, "z": 0})
			SLOT: _slot(p, q)
			ROBOT, CARGO, DIG:
				if q.kind == ROBOT and p.scrap < 12:
					sim._msg("Для ремонта нужно 12 лома", "ffaa55", p.id)
				return true
			_:
				continue
		return true
	return false


func _tele(p: Dictionary, q: Dictionary) -> void:
	if q.st < 1.0:
		q.st = 1.0
		q.known = true
		var n := spots.filter(func(o): return o.kind == TELE and o.st >= 1.0).size()
		sim._msg("Телепорт запущен: %d из 4. " % n + ("Найди второй, чтобы прыгать между ними." if n == 1 else "Нажми E ещё раз, чтобы прыгнуть."), "7dfff2")
		sim._ev({"type": "wave", "x": q.pos.x, "y": q.pos.y, "z": 0})
		return
	var on := spots.filter(func(o): return o.kind == TELE and o.st >= 1.0)
	if on.size() < 2:
		sim._msg("Прыгать пока некуда: запусти второй телепорт", "ffaa55", p.id)
		return
	if sim.time < p.get("tele_t", 0.0):
		return
	var to: Dictionary = on[(on.find(q) + 1) % on.size()]
	for m in sim.players.values():
		if m.zone == 0 and m.state == 0 and m.pos.distance_to(q.pos) < 2.2:
			m.pos = to.pos + Vector2(0, 0.9) + (m.pos - p.pos) * 0.3
			if sim._blocked(0, m.pos, 0.3, false):
				m.pos = to.pos
			m["tele_t"] = sim.time + 1.2
			m.dash_t = 0.0
			m.leap = 0.0
	for o in [q, to]:
		sim._ev({"type": "wave", "x": o.pos.x, "y": o.pos.y, "z": 0})


func _altar(p: Dictionary, q: Dictionary) -> void:
	if p.hp <= 30.0:
		sim._msg("Алтарь требует 25 здоровья. Сейчас это опасно.", "ffaa55", p.id)
		return
	p.hp -= 25.0
	q.st = 1.0
	sim._ev({"type": "wave", "x": q.pos.x, "y": q.pos.y, "z": 0})
	var r := sim.rng.randf()
	if r < 0.6:
		var f: Array = [["rage", "сила"], ["guard", "защита"], ["haste", "скорость"]][sim.rng.randi() % 3]
		for m in sim.players.values():
			if m.zone == 0 and m.state == 0 and m.pos.distance_to(q.pos) < 12.0:
				sim.inflict(m, f[0], 60.0)
		sim._msg("Алтарь отвечает: %s на минуту всем, кто рядом." % f[1], "aaff66")
	elif r < 0.8:
		sim.gain_xp(p, Defs.xp_need(p.lvl) * 0.8)
		sim._msg("Алтарь делится памятью: %s получает опыт." % p.name, "aaff66")
	else:
		sim.inflict(p, "poison", 5.0)
		for i in 4:
			sim.spawn_enemy(sim._pick_type(sim.threat()), sim._spawn_point(q.pos, 5.0, 8.0), 0)
		sim._msg("Алтарь недоволен!", "ff5555")


func _slot(p: Dictionary, q: Dictionary) -> void:
	if q.t > 0.0:
		return
	if p.scrap < 5:
		sim._msg("Автомату нужно 5 лома", "ffaa55", p.id)
		return
	p.scrap -= 5
	q.t = 0.7
	q["n"] = int(q.get("n", 0)) + 1
	var r := sim.rng.randf()
	var win := []
	if r < 0.32:
		sim._txt(q.pos, 0, "пусто", "aaaaaa")
	elif r < 0.62:
		win = [[0, 40], [1, 10], [3, 20], [2, 50]][sim.rng.randi() % 4]
	elif r < 0.76:
		win = [4, 1]
	elif r < 0.86:
		win = [7, 14]
	elif r < 0.92:
		win = [18, 1]
	elif r < 0.96:
		win = [8, 1]
	else:
		win = [Defs.MOD0 + sim.rng.randi() % 6, 1]
	if not win.is_empty():
		sim._drop(win, q.pos + Vector2(0, 1.1), 0, -1.0)
		sim._txt(q.pos, 0, Defs.ITEM_NAMES[win[0]] + "!", "ffe066")
	if q.n >= 12:
		sim._msg("Автомат удачи задымился и сломался.", "aaaaaa", p.id)
		spots.erase(q)
		sim._ev({"type": "boom", "x": q.pos.x, "y": q.pos.y, "z": 0, "r": 1.0})


# ------------------------------------------------------------------ цикл

func update(dt: float) -> void:
	_holds(dt)
	for q in spots.duplicate():
		if not q.known and q.kind != DIG:
			for p in sim.players.values():
				if p.zone == q.zone and p.state == 0 and p.pos.distance_to(q.pos) < 16.0:
					q.known = true
					if q.kind == LAIR:
						sim._msg("Здесь чьё-то логово: %s. Хозяин спит, добыча богатая." % Defs.ENEMIES[Defs.LAIR_BOSS[sim.camp.planet]].name, "ff7dd0")
		match q.kind:
			SLOT: q.t = maxf(0.0, q.t - dt)
			SIREN: _siren(q, dt)
			BOT: _bot(q, dt)
			CARGO:
				q.t += dt
				if q.t > 150.0 and q.st <= 0.0:
					spots.erase(q)
	for f in fall.duplicate():
		f.t -= dt
		if f.t <= 0.0:
			fall.erase(f)
			sim._drop([[3, 24], [7, 9], [18, 1], [6, 50]][sim.rng.randi() % 4], f.pos, 0, 120.0)
			sim._ev({"type": "dust", "x": f.pos.x, "y": f.pos.y, "z": 0})
	dark_t -= dt
	dark = move_toward(dark, 1.0 if dark_t > 0.0 else 0.0, dt * 0.35)
	if sim.night:
		return
	next -= dt
	if next <= 0.0:
		next = sim.rng.randf_range(55.0, 95.0)
		_event()


## Держать E: груз, тайник, ремонт робота
func _holds(dt: float) -> void:
	for q in spots.duplicate():
		if not HOLD.has(q.kind):
			continue
		var by = null
		for p in sim.players.values():
			if p.zone == q.zone and p.state == 0 and p.inp.use and p.pos.distance_to(q.pos) < 1.9 and (q.kind != ROBOT or p.scrap >= 12):
				by = p
		if by == null:
			q.st = maxf(0.0, q.st - dt * 0.5)
			continue
		q.st += dt / float(HOLD[q.kind])
		if q.st < 1.0:
			continue
		spots.erase(q)
		sim._ev({"type": "dust", "x": q.pos.x, "y": q.pos.y, "z": q.zone})
		match q.kind:
			DIG:
				for i in 2:
					sim._drop(([[7, 12], [0, 60], [18, 1], [8, 1], [3, 24], [Defs.MOD0 + sim.rng.randi() % 6, 1]][sim.rng.randi() % 6]), q.pos + Vector2(i - 0.5, 0.4), 0, -1.0)
				sim._txt(q.pos, 0, "ТАЙНИК!", "ffe066")
			CARGO:
				var w := sim.rng.randi_range(1, Defs.WEAPONS.size() - 1)
				for v in [[Defs.weapon_item(w), 1], [Defs.MOD0 + sim.rng.randi() % 6, 1], [7, 16], [8, 1]]:
					sim._drop(v, q.pos + Vector2(sim.rng.randf_range(-1.6, 1.6), sim.rng.randf_range(-1.0, 1.4)), 0, -1.0)
				sim._msg("%s вскрывает груз!" % by.name, "aaff66")
			ROBOT:
				by.scrap -= 12
				var b := _add(BOT, q.pos, q.zone)
				b.by = by.id
				b.cd = 0.0
				b.t = 200.0 * (1.0 + 0.25 * sim.rk(by, "robo"))
				b.known = false
				sim._msg("%s чинит робота. Он пойдёт следом и будет стрелять." % by.name, "aaff66")


func _bot(q: Dictionary, dt: float) -> void:
	q.t -= dt
	var p = sim.players.get(q.by)
	if q.t <= 0.0:
		spots.erase(q)
		sim._txt(q.pos, q.zone, "робот разрядился", "aaaaaa")
		sim._ev({"type": "boom", "x": q.pos.x, "y": q.pos.y, "z": q.zone, "r": 0.8})
		return
	if p == null or p.state == 2:
		return
	if p.zone != q.zone or p.pos.distance_to(q.pos) > 18.0:
		if p.lift <= 0.0:
			q.zone = p.zone
			q.pos = p.pos
	elif p.pos.distance_to(q.pos) > 2.4:
		var d: Vector2 = (p.pos - q.pos).normalized()
		var was: Vector2 = q.pos
		q.pos = sim._move(q.pos, d * 6.0 * dt, q.zone, 0.25, false)
		if q.pos.distance_to(was) < 0.5 * dt:
			q.pos += d * 3.0 * dt     # застрял за камнем — перелезает
	q.cd -= dt
	if q.cd > 0.0:
		return
	q.cd = 0.36
	var e = sim._nearest_enemy(q.zone, q.pos, 9.0)
	if e == null or not sim._los(q.zone, q.pos, e.pos):
		return
	var v: Vector2 = (e.pos - q.pos).normalized()
	q.st = fposmod(v.angle(), TAU)
	sim.bullets.append({"pos": q.pos + v * 0.4, "vel": v * 26.0, "life": 0.5, "dmg": 11.0 * (1.0 + 0.25 * sim.rk(p, "robo")), "owner": q.by, "team": 0,
		"zone": q.zone, "pierce": 0, "kind": 5, "hits": [], "ign": false})


func _siren(q: Dictionary, dt: float) -> void:
	if q.st <= 0.0 or q.st >= 1.0:
		return
	q.t -= dt
	var alive := 0
	for e in sim.enemies:
		if q.mobs.has(e.id) and e.hp > 0.0:
			alive += 1
	if q.wave < 3 and (q.t <= 0.0 or alive == 0):
		q.wave += 1
		q.t = 22.0
		q.st = 0.25 * q.wave
		var c := sim._spawn_point(q.pos, 13.0, 18.0)
		for i in 4 + q.wave + sim.threat() / 2:
			var e := sim.spawn_enemy(sim._pick_type(sim.threat()), c + Vector2(sim.rng.randf_range(-1, 1), sim.rng.randf_range(-1, 1)), 0)
			if sim._blocked(0, e.pos, 0.3, false):
				e.pos = c
			q.mobs.append(e.id)
		sim._msg("Волна %d из 3" % q.wave, "ffaa55")
	elif q.wave >= 3 and alive == 0:
		q.st = 1.0
		sim._msg("Сирена смолкла. Тайник открыт!", "aaff66")
		for v in [[Defs.MOD0 + sim.rng.randi() % 6, 1], [7, 20], [18, 1], [Defs.weapon_item(sim.rng.randi_range(1, Defs.WEAPONS.size() - 1)), 1]]:
			sim._drop(v, q.pos + Vector2(sim.rng.randf_range(-1.5, 1.5), sim.rng.randf_range(0.6, 1.8)), 0, -1.0)


func _event(force := "") -> void:
	var p = sim._random_alive(true)
	if p == null:
		return
	var list := ["cargo", "caravan", "eclipse", "stars"]
	list.erase(last)
	if sim.phase_t > Defs.DAY_LEN - 45.0:
		list.erase("eclipse")
	last = force if force != "" else list[sim.rng.randi() % list.size()]
	match last:
		"cargo":
			var q := _add(CARGO, _near(p.pos, 16.0, 26.0), 0)
			q.known = true
			sim._ev({"type": "mark", "x": q.pos.x, "y": q.pos.y, "z": 0, "r": 1.4})
			for i in 3 + sim.threat() / 2:
				sim.spawn_enemy(sim._pick_type(sim.threat()), sim._spawn_point(q.pos, 3.0, 6.0), 0).asleep = true
			sim._msg("С орбиты сбросили груз! Монстры уже идут к нему.", "ffe066")
		"caravan":
			var c := sim._spawn_point(p.pos, 26.0, 32.0)
			var head := sim.spawn_enemy(1, c, 0)
			head.elite = sim.rng.randi_range(1, 4)
			head.maxhp *= 1.4
			head.hp = head.maxhp
			head["prize"] = true
			for i in 4 + sim.threat() / 3:
				var at := c + Vector2(sim.rng.randf_range(-2, 2), sim.rng.randf_range(-2, 2))
				sim.spawn_enemy(sim._pick_type(sim.threat()), c if sim._blocked(0, at, 0.3, false) else at, 0)
			sim._msg("Идёт караван монстров. Вожак несёт добычу!", "ffaa55")
		"eclipse":
			dark_t = 38.0
			sim._msg("ЗАТМЕНИЕ! Ночные твари решили, что пора.", "ff7755")
			for i in 2:
				sim._spawn_group(3 + sim.threat() / 2, false)
		"stars":
			sim._msg("Звездопад! Лови, что падает: внутри энергия и металл.", "7dfff2")
			for i in 7:
				var at := sim._spawn_point(p.pos, 3.0, 14.0)
				var life := 1.7 + i * 0.6
				fall.append({"pos": at, "t": life})
				sim._ev({"type": "star", "x": at.x, "y": at.y, "z": 0, "l": life})


func boss_down(e: Dictionary) -> void:
	for q in spots.duplicate():
		if q.kind == LAIR and q.get("boss", -1) == e.id:
			spots.erase(q)
			for v in [[7, 25], [8, 1], [Defs.weapon_item(sim.rng.randi_range(6, Defs.WEAPONS.size() - 1)), 1]]:
				sim._drop(v, q.pos + Vector2(sim.rng.randf_range(-2, 2), sim.rng.randf_range(-2, 2)), 0, -1.0)


func snap() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for q in spots:
		if q.known or q.kind == BOT or q.kind == DIG:
			o.append_array([q.kind, q.pos.x, q.pos.y, q.zone, q.st, q.id])
		else:
			o.append_array([q.kind, q.pos.x, q.pos.y, q.zone, -1.0, q.id])   # виден рядом, но не на карте
	return o
