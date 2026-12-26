class_name Gear
extends RefCounted
## Приборы, с которыми можно что-то делать: в бункерах и на корабле. Стоят на клетках FORGE,
## список лежит в самом бункере: bunker["obj"] = [{"k": вид, "c": клетка, ...}]. Состояние считает хост.

enum { VENT, LOCKER, SENTRY, SYNTH, HOLO, CRYO, BUD, FLOE, STEAM, SPORE, ARC, PUMP, KNOT, DECOR, NAV, CAPSULE, MODULE, BUNK, TROPHY, VERA, DOCK }
const KINDS := 21
## Прибор планеты: у каждой свой
const NATIVE := [BUD, FLOE, STEAM, SPORE, ARC, PUMP, KNOT]
## Модель по состоянию (0, 1, 2...)
const MODEL := [["vent"], ["locker", "locker_open"], ["sentry", "sentry_foe", "sentry_ally"], ["synth", "synth", "synth", "synth_off"], ["holo", "holo_read"], ["cryo", "cryo_open"],
	["bud", "bud_off"], ["floe", "floe_off"], ["steam", "steam_off"], ["spore", "spore_off"], ["arc", "arc_off"], ["pump", "pump_off"], ["knot", "knot_off"],
	["decor0"], ["nav"], ["capsule", "capsule_open"], ["dock"], ["bunk"], ["trophy"], ["vera"], ["dock"]]
## Свет: цвет и радиус (для состояния 0; погасшие светят втрое слабее)
const GLOW := {LOCKER: [Color(0.45, 0.55, 0.6), 1.8], SENTRY: [Color(0.6, 0.6, 0.6), 2.0], SYNTH: [Color(0.35, 0.95, 0.75), 3.2], HOLO: [Color(0.45, 0.80, 1.0), 4.0], CRYO: [Color(0.55, 0.90, 1.0), 3.4],
	BUD: [Color(0.55, 1.0, 0.45), 4.0], FLOE: [Color(0.55, 0.85, 1.0), 3.6], STEAM: [Color(1.0, 0.45, 0.15), 4.0], SPORE: [Color(0.75, 0.40, 1.0), 4.0], ARC: [Color(0.55, 0.75, 1.0), 4.6], PUMP: [Color(0.20, 0.85, 0.90), 4.0], KNOT: [Color(1.0, 0.25, 0.30), 4.0],
	NAV: [Color(0.35, 0.80, 1.0), 6.0], CAPSULE: [Color(1.0, 0.75, 0.40), 5.0], MODULE: [Color(0.55, 0.90, 0.80), 4.2], TROPHY: [Color(0.9, 0.7, 0.4), 2.4], VERA: [Color(0.35, 0.85, 0.85), 2.6], DOCK: [Color(1.0, 0.45, 0.20), 3.0]}
const DECOR_GLOW := [Color(0.35, 0.8, 0.35), Color(0.45, 0.75, 1.0), Color(1.0, 0.40, 0.10), Color(0.75, 0.35, 0.95), Color(0.45, 0.60, 1.0), Color(1.0, 0.55, 0.65), Color(0.85, 0.15, 0.20)]
## Сколько секунд прибор набирается сил
const CD := {BUD: 60.0, STEAM: 25.0, SPORE: 25.0, ARC: 20.0, PUMP: 18.0, KNOT: 30.0}
const SYNTH_COST := 10
const SENTRY_COST := 8
const R := 7.0

## Записи экипажа «Зари»: по ним складывается, что случилось с кораблём
const LORE := [
	["«Заря» больше не отвечает как один корабль. Отвечают семь кусков, и каждый зовёт с другой планеты.", "Мы отстрелили стыковочный узел первым. Если кто-то поднимет его, остальные модули узнают дорогу.", "Лес прорастает в бункер за одну ночь. Он не злой. Он просто скучал по гостям.", "Инженер Лада: «Корабль — это не обшивка. Это те, кто его чинит»."],
	["Криоблок сел мягко. Двенадцать капсул спят. Тринадцатая открыта изнутри.", "Температура минус девяносто. Чернила замёрзли, пишу углём.", "Мы думали, что они приходят из-подо льда. Они и есть лёд.", "Если нашёл запись — забери криоблок. Кому-то ещё нужно проснуться дома."],
	["Реактор «Зари» упал в кратер и до сих пор работает. Вот почему им здесь так тепло.", "Кузнец Тимур отказался уходить от горна. Сказал: сперва докую.", "Здешние жители не боятся огня. Они боятся, что он погаснет.", "Половина нашей брони сделана из местного шлака. Держит лучше заводской."],
	["Оранжерея проросла сама. Мы посадили шесть яблонь, выросло сорок грибов.", "Они поют на той же ноте, что и двигатель «Зари». Мы проверили трижды.", "Не ешь синие. Красные тоже не ешь. Ладно, рыжие можно.", "Биолог Нина осталась с Ростком. Говорит, он уже знает слово «дом»."],
	["Накопитель пробило в первую же ночь. Теперь молнии приходят к нему как домой.", "Песок сплавился в стекло. Я вижу в нём своё отражение, и оно машет мне первым.", "Гроза отвечает, если стучать по мачте. Мы так и не поняли, кто с той стороны.", "Связист Рэй: «Слышу всех сразу. И вас, кто это читает, тоже слышу»."],
	["Моря нет уже тысячу лет, а прилив приходит по расписанию.", "Гидроблок стоит на дне. Внутри сухо, снаружи тоже, но скафандр мокрый.", "Медуза-маяк светит туда, откуда мы прилетели. Мы не говорили ей, откуда.", "Капитан: «Собирать корабль будем не мы. Но мы оставим всё, что нужно»."],
	["Последний модуль планета проглотила целиком. Он внутри, и он ещё бьётся.", "Мы не разбились. Нас позвали. Семь планет, семь голосов, один хор.", "Живой блок лечит того, кто в нём спит. Капитан спит в нём до сих пор.", "Если «Заря» снова соберётся — не улетай сразу. Послушай. Они просто хотели, чтобы их запомнили."],
]

var sim: Sim
var st := {}          # "зона:номер" -> {"s": состояние, "t": таймер}
var hop := {}         # игрок -> когда снова можно в вентиляцию
var _t := 0.0


func setup(s: Sim) -> void:
	sim = s


static func objs(b: Dictionary) -> Array:
	return b.get("obj", [])


static func mid(o: Dictionary) -> Vector2:
	return Vector2(o.c) + Vector2(0.5, 0.5)


## Ближайший прибор под рукой: номер или -1
static func near(b: Dictionary, pos: Vector2, sh := PackedFloat32Array(), want := Vector2.INF) -> int:
	var best := -1
	var bd := 9.0
	var list := objs(b)
	for i in list.size():
		var o: Dictionary = list[i]
		if o.k == DECOR or o.k == BUNK or not Ship.shown(o, sh):
			continue
		var d := pos - mid(o)
		if want != Vector2.INF and mid(o).distance_to(want) > 0.3:
			continue
		if absf(d.x) < o.get("w", 1.6) and absf(d.y) < 1.9 and d.length() < bd:
			bd = d.length()
			best = i
	return best


func _row(zone: int, i: int) -> Dictionary:
	var k := "%d:%d" % [zone, i]
	if not st.has(k):
		st[k] = {"s": 0, "t": 0.0}
	return st[k]


func _drop(it: Array, o: Dictionary, zone: int, side := 0.0) -> void:
	sim._drop(it, mid(o) + Vector2(side, 1.2), zone, -1.0)


# ------------------------------------------------------------------ кнопка E

func use(p: Dictionary, want := Vector2.INF) -> bool:
	if p.zone == 0 or p.zone > sim.bunkers.size():
		return false
	var b: Dictionary = sim.bunkers[p.zone - 1]
	var i := near(b, p.pos, sim.ship.snap() if sim.ship else PackedFloat32Array(), want)
	if i < 0:
		return false
	var o: Dictionary = objs(b)[i]
	var q := _row(p.zone, i)
	var at := mid(o)
	if sim.ship:
		return sim.ship.use(p, o)
	match int(o.k):
		VENT:
			if sim.time < hop.get(p.id, 0.0):
				return true
			hop[p.id] = sim.time + 1.2
			var to: Dictionary = objs(b)[clampi(int(o.get("to", i)), 0, objs(b).size() - 1)]
			sim._ev({"type": "gear", "k": VENT, "x": at.x, "y": at.y, "z": p.zone})
			p.pos = mid(to) + Vector2(0, 1.0)
			p.dpos = p.pos
			sim._ev({"type": "dust", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
			return true
		LOCKER:
			if q.s > 0:
				return false
			q.s = 1
			var pick: Array = [[7, 6], [0, 30], [1, 8], [2, 40], [3, 12], [4, 1], [6, 40]]
			_drop(pick[sim.rng.randi() % pick.size()], o, p.zone, -0.4)
			if sim.rng.randf() < 0.45:
				_drop(pick[sim.rng.randi() % pick.size()], o, p.zone, 0.5)
		SENTRY:
			if q.s == 2:
				return false
			if p.scrap < SENTRY_COST:
				sim._msg("Чтобы перепаять турель, нужно %d лома" % SENTRY_COST, "ffaa55", p.id)
				return true
			p.scrap -= SENTRY_COST
			q.s = 2
			sim._msg("%s перепаял турель охраны: теперь она за нас." % p.name, "aaff66")
		SYNTH:
			if not sim._powered(p.zone):
				sim._msg("Синтезатор обесточен.", "ffaa55", p.id)
				return true
			if q.s >= 3:
				sim._msg("В синтезаторе кончилось сырьё.", "ffaa55", p.id)
				return true
			if p.scrap < SYNTH_COST:
				sim._msg("Синтезатору нужно %d лома" % SYNTH_COST, "ffaa55", p.id)
				return true
			p.scrap -= SYNTH_COST
			q.s += 1
			match sim.rng.randi() % 5:
				0: _drop([8, 1], o, p.zone)
				1: _drop([4, 2], o, p.zone)
				2: _drop([0, 90], o, p.zone)
				3: _drop([3, 24], o, p.zone)
				4:
					p.fx["rage"] = 25.0
					sim._txt(p.pos, p.zone, "ЯРОСТЬ", "ff8855")
		HOLO:
			var pl: Array = LORE[clampi(sim.camp.planet, 0, 6)]
			sim._msg("Запись «Зари»: " + pl[(p.zone + i) % pl.size()], "9fe8ff", 0 if q.s == 0 else p.id)
			if q.s == 0:
				q.s = 1
				for a in sim.players.values():
					sim.gain_xp(a, 25)
		CRYO:
			if q.s > 0:
				return false
			q.s = 1
			if sim.rng.randf() < 0.5:
				sim._msg("В капсуле — припасы и записка: «Возьми, мне уже не нужно».", "aaff66")
				_drop([8, 1], o, p.zone, -0.8)
				_drop([18, 1], o, p.zone, 0.0)
				_drop([7, 12], o, p.zone, 0.8)
			else:
				sim._msg("Капсула пуста, стекло выбито изнутри. Кто-то уже идёт на шум!", "ff5555")
				var nat: Array = Defs.NATIVE[sim.camp.planet]
				sim.lurk(p.zone, nat[mini(1, nat.size() - 1)], false, 1.8)
				_drop([8, 1], o, p.zone, 0.6)
		BUD, STEAM, SPORE, ARC, PUMP, KNOT:
			if q.s > 0:
				sim._msg("Ещё не восстановилось: %d с" % ceili(q.t), "ffaa55", p.id)
				return true
			q.s = 1
			q.t = CD[int(o.k)]
			_fire(int(o.k), p, o, p.zone)
		FLOE:
			if q.s > 0:
				return false
			q.t += 1.0
			sim._ev({"type": "chip", "x": at.x, "y": at.y, "z": p.zone})
			if q.t < 3.0:
				return true
			q.s = 1
			q.t = 0.0     # иначе удары сочтутся временем до восстановления
			sim._ev({"type": "wave", "x": at.x, "y": at.y, "z": p.zone})
			if sim.rng.randf() < 0.35:
				sim._msg("Во льду кто-то был. И он проснулся!", "ff5555")
				sim.spawn_enemy(Defs.NATIVE[1][0], at + Vector2(0, 1.4), p.zone)
			_drop([[3, 20], [0, 60], [7, 10], [2, 60]][sim.rng.randi() % 4], o, p.zone)
		_:
			return false
	sim._ev({"type": "gear", "k": int(o.k), "x": at.x, "y": at.y, "z": p.zone})
	return true


## Приборы планет бьют по всем врагам рядом
func _fire(k: int, p: Dictionary, o: Dictionary, zone: int) -> void:
	var at := mid(o)
	var pow_ := 1.0 + 0.10 * (sim.threat() - 1)
	var foes: Array = sim.enemies.filter(func(e): return e.zone == zone and e.hp > 0.0 and e.pos.distance_to(at) < R + (2.0 if k == ARC else 0.0))
	foes.sort_custom(func(a, b): return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	match k:
		BUD:
			for q in sim.players.values():
				if q.state == 0 and q.zone == zone and q.pos.distance_to(at) < R:
					q.hp = minf(q.maxhp, q.hp + 45.0)
					q.fx.erase("poison")
					sim._txt(q.pos, zone, "+45", "88ff99")
		STEAM:
			for e in foes:
				sim._hurt_enemy(e, 85.0 * pow_, p.id, (e.pos - at).normalized() * 8.0)
				e.burn = 4.0
		SPORE:
			for e in foes:
				e.cold = maxf(e.cold, 6.0)
				sim._hurt_enemy(e, 45.0 * pow_, p.id)
		ARC:
			var line := PackedVector2Array([at])
			for e in foes.slice(0, 7):
				line.append(e.pos)
				sim._hurt_enemy(e, 120.0 * pow_, p.id)
			if line.size() > 1:
				var pts := PackedFloat32Array()
				for v in line:
					pts.append_array([v.x, v.y])
				sim._ev({"type": "zap", "x": at.x, "y": at.y, "z": zone, "p": pts})
		PUMP:
			for e in foes:
				e.cold = maxf(e.cold, 3.0)
				sim._hurt_enemy(e, 50.0 * pow_, p.id, (e.pos - at).normalized() * 20.0)
			for q in sim.players.values():
				if q.zone == zone and q.pos.distance_to(at) < R:
					q.fx.erase("burn")
					q.fx.erase("poison")
		KNOT:
			p.hp = maxf(1.0, p.hp - 15.0)
			for e in foes:
				sim._hurt_enemy(e, 75.0 * pow_, p.id)
			for q in sim.players.values():
				if q.state == 0 and q.zone == zone and q.pos.distance_to(at) < R:
					q.hp = minf(q.maxhp, q.hp + 12.0 + 6.0 * mini(6, foes.size()))
	sim._ev({"type": "wave", "x": at.x, "y": at.y, "z": zone})


## Терминал взломан: охрана переходит на нашу сторону
func hacked(zone: int) -> void:
	var list := objs(sim.bunkers[zone - 1])
	for i in list.size():
		if list[i].k == SENTRY:
			_row(zone, i).s = 2


func update(dt: float) -> void:
	for q in st.values():
		if q.t > 0.0 and q.s == 1:
			q.t -= dt
			if q.t <= 0.0:
				q.s = 0
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.45
	var zones := {}
	for p in sim.players.values():
		if p.zone > 0:
			zones[p.zone] = true
	for z in zones:
		if z > sim.bunkers.size():
			continue
		var list := objs(sim.bunkers[z - 1])
		for i in list.size():
			if list[i].k == SENTRY and sim._powered(z):
				_guard(z, list[i], _row(z, i))


func _guard(zone: int, o: Dictionary, q: Dictionary) -> void:
	if q.s == 0:
		q.s = 1
	var at := mid(o)
	var goal := Vector2.ZERO
	if q.s == 1:
		var p = sim._nearest_player(zone, at)
		if p == null or p.pos.distance_to(at) > 8.0 or p.lift > 0.0 or not sim._los(zone, at + Vector2(0, 0.7), p.pos):
			return
		goal = p.pos
		sim._hurt_player(p, 2.0 + 0.25 * sim.threat())
	else:
		var best = null
		for e in sim.enemies:
			if e.zone == zone and e.hp > 0.0 and e.pos.distance_to(at) < 9.0 and (best == null or e.pos.distance_squared_to(at) < best.pos.distance_squared_to(at)) and sim._los(zone, at + Vector2(0, 0.7), e.pos):
				best = e
		if best == null:
			return
		goal = best.pos
		sim._hurt_enemy(best, 13.0 * (1.0 + 0.07 * sim.threat()), 0)
	sim._ev({"type": "beam", "x": at.x, "y": at.y - 0.6, "x1": goal.x, "y1": goal.y - 0.3, "z": zone, "k": 4 if q.s == 1 else 5})


# ------------------------------------------------------------------ для клиентов

## [зона, номер, состояние] — только то, что изменилось
func snap() -> PackedByteArray:
	var a := PackedByteArray()
	if sim.ship:
		# капсула открыта, пока в неё не сели все
		if sim.ship.cd < 0.0:
			var list := objs(sim.bunkers[0])
			for i in list.size():
				if list[i].k == CAPSULE:
					a.append_array([1, i, 1])
		return a
	for k in st:
		if st[k].s > 0:
			a.append_array([int(k.get_slice(":", 0)), int(k.get_slice(":", 1)), st[k].s])
	return a


static func states(s: Dictionary, zone: int) -> Dictionary:
	var out := {}
	var a: PackedByteArray = s.get("gr", PackedByteArray())
	for i in range(0, a.size() - 2, 3):
		if a[i] == zone:
			out[int(a[i + 1])] = int(a[i + 2])
	return out


static func model(o: Dictionary, state: int) -> String:
	if o.k == DECOR:
		return "decor%d" % clampi(int(o.get("v", 0)), 0, 6)
	if o.k == MODULE:
		return "m%d" % clampi(int(o.get("v", 0)), 0, 6)
	var m: Array = MODEL[clampi(o.k, 0, KINDS - 1)]
	return m[clampi(state, 0, m.size() - 1)]


static func hint(b: Dictionary, s: Dictionary, zone: int, pos: Vector2, p: Array, want := Vector2.INF) -> String:
	var sh: PackedFloat32Array = s.cp.get("sh", PackedFloat32Array())
	var i := near(b, pos, sh, want)
	if i < 0:
		return ""
	var o: Dictionary = objs(b)[i]
	var q: int = states(s, zone).get(i, 0)
	var scrap := int(p[Defs.P_SCRAP])
	if o.k >= NAV:
		return Ship.hint(o, sh, scrap) if sh.size() == Ship.S_SIZE else ""
	match int(o.k):
		VENT: return "[E] Пролезть по вентиляции"
		LOCKER: return "[E] Открыть шкафчик" if q == 0 else ""
		SENTRY:
			if q == 2:
				return "Турель охраны: за нас"
			return "[E] Перепаять турель (%d лома)" % SENTRY_COST if scrap >= SENTRY_COST else "Турель охраны: %d лома или взлом терминала" % SENTRY_COST
		SYNTH: return "Синтезатор пуст" if q >= 3 else ("[E] Синтезатор: %d лома на удачу" % SYNTH_COST if scrap >= SYNTH_COST else "Синтезатор: нужно %d лома" % SYNTH_COST)
		HOLO: return "[E] Слушать запись" if q == 0 else "[E] Прослушать ещё раз"
		CRYO: return "[E] Открыть криокапсулу" if q == 0 else ""
		BUD: return "[E] Тронуть бутон: лечит всех рядом" if q == 0 else "Бутон распускается заново"
		FLOE: return "[E] Колоть лёд: внутри что-то есть" if q == 0 else ""
		STEAM: return "[E] Спустить пар: обожжёт врагов рядом" if q == 0 else "Котёл набирает давление"
		SPORE: return "[E] Ткнуть споровик: усыпит врагов" if q == 0 else "Споровик набухает"
		ARC: return "[E] Разрядить катушку по врагам" if q == 0 else "Катушка заряжается"
		PUMP: return "[E] Открыть шлюз: волна отбросит врагов" if q == 0 else "Насос набирает воду"
		KNOT: return "[E] Отдать узлу 15 здоровья: выпьет врагов и вылечит своих" if q == 0 else "Узел переваривает"
	return ""
