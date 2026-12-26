class_name Ship
extends RefCounted
## Корабль «Заря»: по нему ходят между планетами. Сначала есть только хвост с капсулой, остальное строит игрок:
## с каждой планеты привозим по модулю, вкладываем лом в пустой узел, и отсек собирается на глазах.
## Палуба — обычная «зона 1» с приборами (Gear). Правила считает хост.
## Что уже собрано, лежит в sim.hull и едет из планеты в планету.

const T := Defs.T
const W := 74
const H := 46
const MID := 22              # ось коридора
const MAX_LVL := 3
const BUILD := [30, 40, 50, 50, 60, 60, 70]   # лом на сборку модуля
const COST := [0, 60, 120]   # лом на 2-й и 3-й уровень
const ASM_T := 9.0           # сколько секунд собирается отсек
const FLY := 0.10            # какую часть сборки летит одна плита
const GIVE := 10             # столько лома уходит за одно нажатие
const HOME := 7              # «курс» на Землю, когда собраны все модули
const DROP_T := 4.0
const HOME_T := 12.0

const MODS := [
	{"name": "Мостик", "perk": "ближайшие цели отмечены на карте", "one": "целей на карте с посадки: %d", "k": 2},
	{"name": "Криоблок", "perk": "аптечки перед высадкой", "one": "аптечек каждому: %d", "k": 1},
	{"name": "Реактор", "perk": "оружие бьёт сильнее", "one": "урон оружия +%d%%", "k": 6},
	{"name": "Оранжерея", "perk": "еда перед высадкой", "one": "еды каждому: %d", "k": 2},
	{"name": "Накопитель", "perk": "турели бьют сильнее", "one": "урон турелей +%d%%", "k": 15},
	{"name": "Гидроблок", "perk": "кислород тратится медленнее", "one": "расход кислорода −%d%%", "k": 12},
	{"name": "Живой блок", "perk": "спасает от смерти", "one": "спасений за планету: %d", "k": 1},
]

## Вера встречает на мостике: первая строка звучит сама, остальные — если подойти к ней
const VERA := [
	["Это она. «Заря». Точнее, хвост: каюта и капсула. Но все плиты мостика целы. Лом есть? Тогда собираем.", "Я нашла в журнале схему: шесть пустых узлов, шесть модулей. Каждый сел на свою планету.", "Криоблок ближе всех. Там двенадцать капсул. Я очень надеюсь, что там не пусто."],
	["Криоблок в трюме. Капсулы целы. Двенадцать спят. Тринадцатая открыта изнутри, и следы ведут наружу.", "Я грела руки о криокапсулу. Знаю, как это звучит.", "Реактор подаёт сигнал с Пироса. Он горит там уже сорок лет, без единого техника."],
	["Поставим реактор, и будет настоящий свет. Слышите гул? Это «Заря» проснулась.", "В журнале реактора последняя запись: «Мы не падаем. Нас сажают».", "Оранжерея отвечает с Миазмы. Причём отвечает хором."],
	["Росток уже спит в грядке. Осталось собрать вокруг неё оранжерею.", "Он гудит на той же ноте, что и двигатель. Капитан писал об этом. Трижды.", "Дальше Вольтара. Накопитель притягивает там каждую молнию планеты."],
	["Теперь энергии хватит на прыжок. Одного прыжка мало, но это уже прыжок.", "Я слушала помехи. В них счёт: семь, шесть, пять... Кто-то ждёт, пока мы соберёмся.", "Гидроблок на дне Абиссали. Моря там нет, а давление осталось."],
	["Медуза светит в одну точку. Я наложила на карту: это не звезда. Это Земля.", "Капитан оставил нам всё, что нужно. Он знал, что корабль соберут другие.", "Остался живой блок. Сангвина его не отдаст, она считает его своим сердцем."],
	["Живой блок у нас, и он дышит. Капитан внутри. Он открыл глаза и спросил, который год.", "Планеты звали не нас. Они звали друг друга и не могли докричаться. Теперь у них есть «Заря».", "Курс проложен. Жмите на звёздный стол, когда будете готовы. Домой."],
]

var sim: Sim
var course := 0
var cd := -1.0         # отсчёт до высадки или до дома; -1 — не идёт
var said := 0
var bi := -1           # какой модуль сейчас собирается и насколько собран, 0..1
var bt := 0.0
var _done := 0         # сколько плит уже встало
var _clank := 0.0
var _ok := false
var go := -1           # игра забирает отсюда номер планеты и начинает высадку


## Что собрано: уровни семи модулей и сколько лома уже вложено в следующий уровень
static func fresh(planet: int) -> Dictionary:
	var h := {"lvl": [0, 0, 0, 0, 0, 0, 0], "paid": [0, 0, 0, 0, 0, 0, 0], "got": [0, 0, 0, 0, 0, 0, 0], "saves": 0}
	for i in planet:
		h.lvl[i] = 1
		h.got[i] = 1
	return h


static func power(hull: Dictionary, i: int) -> int:
	return int(hull.lvl[i]) * int(MODS[i].k)


static func full(hull: Dictionary) -> bool:
	return hull.lvl.all(func(v): return v > 0)


# ------------------------------------------------------------------ палуба

## [пустой мир зоны 0, палуба]
static func build(hull: Dictionary, planet: int) -> Array:
	var sky := Grid.new(WorldGen.W, WorldGen.W, T.PATH)
	var c := Vector2i(WorldGen.W / 2, WorldGen.W / 2)
	var world := {"grid": sky, "spawn": Vector2(c), "crash": Vector2(c), "hatches": [c], "loot": [], "ruins": [], "bridges": [], "pad": c + Vector2i(40, 0), "stations": [], "parts": [], "fuels": [], "planet": planet, "sea": 8}
	return [world, _deck(hull)]


static func _room(g: Grid, cx: float, cy: float, rx: float, ry: float, pw: float) -> void:
	for y in g.h:
		for x in g.w:
			if pow(absf(x - cx) / (rx + 0.45), pw) + pow(absf(y - cy) / (ry + 0.45), pw) <= 1.0:
				g.put(x, y, T.FLOOR)


static func _rect(g: Grid, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			g.put(x, y, T.FLOOR)


## Середина отсека модуля: 1–3 сверху, 4–6 снизу
static func bay(i: int) -> Vector2i:
	return Vector2i(24 + ((i - 1) % 3) * 13, 9 if i < 4 else 35)


## Плиты отсека в том порядке, в каком они встают: [клетка, когда]. Одинаково у хоста и у гостей
static var _cells := {}
static func cells(i: int) -> Array:
	if _cells.has(i):
		return _cells[i]
	var g := Grid.new(W, H, T.WALL)
	var from := Vector2(20, MID)
	if i == 0:
		# коридор и мостик с острым носом
		_rect(g, 20, MID - 2, 56, MID + 1)
		_room(g, 60, MID, 7, 8, 2.4)
		for x in range(60, 71):
			var hh := roundi(8.0 * pow(maxf(0.0, 1.0 - (x - 60) / 11.0), 0.55))
			_rect(g, x, MID - hh, x, MID + hh)
	else:
		var c := bay(i)
		_room(g, c.x, c.y, 5, 4, [3.0, 4.0, 2.0, 2.0, 3.5, 2.4, 2.0][i])
		if i < 4:
			_rect(g, c.x - 1, c.y + 3, c.x + 1, MID - 3)
			from = Vector2(c.x, MID - 3)
		else:
			_rect(g, c.x - 1, MID + 2, c.x + 1, c.y - 3)
			from = Vector2(c.x, MID + 2)
	var out: Array = []
	var far := 1.0
	for y in H:
		for x in W:
			if g.at(x, y) == T.FLOOR:
				var d := Vector2(x, y).distance_to(from) + float(Defs.hash2(x, y) % 100) * 0.018
				far = maxf(far, d)
				out.append([Vector2i(x, y), d])
	for q in out:
		q[1] = FLY + 0.02 + 0.58 * float(q[1]) / far
	out.sort_custom(func(a, b): return a[1] < b[1])
	_cells[i] = out
	return out


static func _lamps(i: int) -> Array:
	if i == 0:
		return [Vector2i(31, MID), Vector2i(44, MID), Vector2i(57, MID), Vector2i(64, MID)]
	return [bay(i) + Vector2i(-2, 0), bay(i) + Vector2i(2, 0)]


## Все приборы записаны сразу; "m" — к какому модулю относятся, "a" — когда встают при сборке
static func _deck(hull: Dictionary) -> Dictionary:
	var g := Grid.new(W, H, T.WALL)
	var obj: Array = []
	var put := func(k: int, x: int, y: int, m := -1, w := 1.6, a := 0.0) -> void:
		obj.append({"k": k, "c": Vector2i(x, y), "v": maxi(0, m), "w": float(w), "m": m, "a": float(a)})
	# хвост: каюта, капсула и обрубок коридора
	_room(g, 10, MID, 6, 7, 3.0)
	_rect(g, 14, MID - 2, 19, MID + 1)
	put.call(Gear.CAPSULE, 7, MID - 1, -1, 2.2)
	put.call(Gear.BUNK, 12, MID - 5)
	put.call(Gear.BUNK, 6, MID + 5)
	put.call(Gear.TROPHY, 12, MID + 5)
	put.call(Gear.VERA, 13, MID - 2)
	put.call(Gear.DOCK, 18, MID - 2, 0, 1.8)
	put.call(Gear.NAV, 60, MID, 0, 2.4, 0.86)
	put.call(Gear.MODULE, 57, MID - 5, 0, 1.8, 0.78)
	for i in range(1, 7):
		var c := bay(i)
		put.call(Gear.DOCK, c.x, MID - 3 if i < 4 else MID + 2, i, 1.8)
		put.call(Gear.MODULE, c.x, c.y - 1, i, 2.0, 0.90)
		var n := 0
		for q in [Vector2i(-3, 1), Vector2i(3, 1), Vector2i(-3, -2), Vector2i(3, -2)]:
			if Defs.hash2(i, q.x * 7 + q.y) % 4 != 0:
				n += 1
				put.call(Gear.DECOR, c.x + q.x, c.y + q.y, i, 1.6, 0.72 + n * 0.035)
	for x in [7, 13]:
		_lamp(g, x, MID)
	for i in 7:
		if hull.lvl[i] > 0:
			for q in cells(i):
				g.put(q[0].x, q[0].y, T.FLOOR)
			for l in _lamps(i):
				_lamp(g, l.x, l.y)
	for o in obj:
		if solid(o, hull):
			g.put(o.c.x, o.c.y, T.FORGE)
	# питание корабля — невидимый щиток в толще стены
	var gen := Vector2i(1, 1)
	g.put(gen.x, gen.y, T.GEN_ON)
	var no := Vector2i(1, 3)
	return {"grid": g, "ladder": no, "entry": Vector2(10.5, MID + 1.5), "crates": [], "vault": [], "cache": [], "spawns": [], "gen": gen, "term": no, "med": no, "doors": [no], "cracks": [], "lamps": [], "traps": [], "key": Vector2(2, 2),
		"theme": 5, "valves": [], "pod": Vector2i.ZERO, "forge": {}, "obj": obj, "mood": 0}


static func solid(o: Dictionary, hull: Dictionary) -> bool:
	if o.m < 0:
		return true
	if o.k == Gear.DOCK:
		return hull.lvl[o.m] == 0 and (o.m == 0 or hull.lvl[0] > 0)
	return hull.lvl[o.m] > 0


## Лампа на стене над этой точкой
static func _lamp(g: Grid, x: int, y: int) -> int:
	while y > 1 and g.at(x, y) != T.WALL:
		y -= 1
	if y < 2 or g.at(x, y + 1) != T.FLOOR:
		return -1
	g.put(x, y, T.LAMP)
	return y


# ------------------------------------------------------------------ что видно (для всех)

const S_BI := 3
const S_BT := 4
const S_PAID := 5
const S_LVL := 12
const S_GOT := 19
const S_SIZE := 26


static func shown(o: Dictionary, sh: PackedFloat32Array) -> bool:
	var m: int = o.get("m", -1)
	if m < 0 or m > 6 or sh.size() != S_SIZE:
		return true
	if o.k == Gear.DOCK:
		return sh[S_LVL + m] < 1.0 and (m == 0 or (sh[S_LVL] > 0.0 and int(sh[S_BI]) != 0))
	return sh[S_LVL + m] > 0.0 and int(sh[S_BI]) != m


## Насколько прибор уже опустился на место: -1 — ещё не видно, 1 — стоит
static func landed(o: Dictionary, sh: PackedFloat32Array) -> float:
	var m: int = o.get("m", -1)
	if sh.size() == S_SIZE and m >= 0 and int(sh[S_BI]) == m and o.k != Gear.DOCK:
		return -1.0 if sh[S_BT] < o.a - 0.08 else clampf((sh[S_BT] - o.a + 0.08) / 0.08, 0.0, 1.0)
	return 1.0 if shown(o, sh) else -1.0


# ------------------------------------------------------------------ правила

func setup(s: Sim) -> void:
	sim = s
	course = _next(-1)
	var b: Dictionary = sim.bunkers[0]
	var i := 0
	for p in sim.players.values() + sim.away.values():
		p.zone = 1
		p.pos = b.entry + Vector2((i % 2) * 1.4 - 0.7, (i / 2) * 1.2)
		p.dpos = p.pos
		p.inp.aim = p.pos + Vector2.RIGHT
		i += 1
	var n := _count()
	sim._msg("Собрано модулей «Зари»: %d из 7" % n, "9fe8ff")
	for k in 7:
		if sim.hull.got[k] > 0 and sim.hull.lvl[k] == 0:
			sim._msg("В трюме ждёт: %s. Подойди к пустому узлу и собери его." % MODS[k].name.to_lower(), "aaff66")
	sim._msg("Вера: «%s»" % VERA[_stage()][0], "ffe066")


func _stage() -> int:
	return clampi(sim.hull.got.filter(func(v): return v > 0).size() - 1, 0, 6)


func _count() -> int:
	return sim.hull.lvl.filter(func(v): return v > 0).size()


## Куда можно лететь: две ближайшие новые планеты; все модули собраны — домой; не хватает лома — обратно за ним
func goals() -> Array:
	var out: Array = []
	for i in 7:
		if sim.hull.got[i] == 0 and out.size() < 2:
			out.append(i)
	if out.is_empty():
		return [HOME] if full(sim.hull) else range(7)
	return out


func _next(from: int) -> int:
	var g := goals()
	return g[(g.find(from) + 1) % g.size()]


func use(p: Dictionary, o: Dictionary) -> bool:
	var at := Gear.mid(o)
	match int(o.k):
		Gear.NAV:
			if course == HOME:
				cd = HOME_T if cd < 0.0 else -1.0
				sim._msg("Прыжок к Земле через %d секунд. Все на мостик!" % int(HOME_T) if cd > 0.0 else "Прыжок отложен.", "ffe066")
			else:
				course = _next(course)
				var pl: Dictionary = Defs.PLANETS[course]
				sim._msg("Курс: %s, %s. " % [pl.name, pl.sub] + ("Модуль оттуда уже у нас, летим за ломом." if sim.hull.got[course] else "Там %s." % MODS[course].name.to_lower()), pl.col.to_html(false))
		Gear.CAPSULE:
			if course == HOME:
				sim._msg("Капсула больше не нужна. Курс домой включается на мостике.", "ffaa55", p.id)
				return true
			if bi >= 0:
				sim._msg("Подожди, отсек ещё собирается.", "ffaa55", p.id)
				return true
			board(p)
		Gear.MODULE, Gear.DOCK:
			_module(p, int(o.v), at)
		Gear.TROPHY:
			sim._msg("На полке по одному сувениру с каждой планеты. Пройдено планет: %d." % (_stage() + 1), "9fe8ff", p.id)
		Gear.VERA:
			var l: Array = VERA[_stage()]
			said += 1
			sim._msg("Вера: «%s»" % l[said % l.size()], "ffe066")
		_:
			return false
	sim._ev({"type": "gear", "k": int(o.k), "x": at.x, "y": at.y, "z": 1})
	return true


func _module(p: Dictionary, i: int, at: Vector2) -> void:
	var h: Dictionary = sim.hull
	var m: Dictionary = MODS[i]
	if bi >= 0:
		sim._msg("Сначала пусть соберётся этот отсек.", "ffaa55", p.id)
		return
	if h.got[i] == 0:
		sim._msg("Пустой узел. %s ждёт на планете %s." % [m.name, Defs.PLANETS[i].name], "ffaa55", p.id)
		return
	if h.lvl[i] >= MAX_LVL:
		sim._msg("%s: лучше уже некуда." % m.name, "aaff66", p.id)
		return
	var cost := price(i, h.lvl[i])
	var need: int = cost - h.paid[i]
	var give := mini(mini(GIVE, need), p.scrap)
	if give <= 0:
		sim._msg("Нужен лом: ещё %d" % need, "ffaa55", p.id)
		return
	p.scrap -= give
	h.paid[i] += give
	sim._txt(p.pos, 1, "-%d лома" % give, "ffe066")
	if h.paid[i] >= cost:
		h.paid[i] = 0
		h.lvl[i] += 1
		if h.lvl[i] == 1:
			_raise(i)
			return
		sim._ev({"type": "wave", "x": at.x, "y": at.y, "z": 1})
		sim._ev({"type": "snd", "s": "module", "x": at.x, "y": at.y, "z": 1, "v": 0.9})
		sim._msg("%s, уровень %d: %s" % [m.name, h.lvl[i], m.one % power(h, i)], "aaff66")


static func price(i: int, lvl: int) -> int:
	return BUILD[i] if lvl == 0 else COST[clampi(lvl, 0, 2)]


# ------------------------------------------------------------------ сборка отсека

func _raise(i: int) -> void:
	bi = i
	bt = 0.0
	_done = 0
	_clank = 0.0
	for o in sim.bunkers[0].obj:
		if o.k == Gear.DOCK and o.m == i:
			sim._set_tile(1, o.c.x, o.c.y, T.FLOOR)
			var at := Gear.mid(o)
			sim._ev({"type": "door", "x": at.x, "y": at.y, "z": 1})
			sim._ev({"type": "dust", "x": at.x, "y": at.y, "z": 1})
	sim._msg("Собираем: %s!" % MODS[i].name.to_lower(), "ffe066")


func _assemble(dt: float) -> void:
	var was := bt
	bt += dt / ASM_T
	var g: Grid = sim.maps[1]
	var list := cells(bi)
	while _done < list.size() and list[_done][1] <= bt:
		var c: Vector2i = list[_done][0]
		_done += 1
		if g.at(c.x, c.y) == T.WALL:
			sim._set_tile(1, c.x, c.y, T.FLOOR)
		_clank -= 1.0
		if _clank <= 0.0:
			_clank = 9.0 if bi == 0 else 4.0
			sim._ev({"type": "snd", "s": "repair", "x": c.x + 0.5, "y": c.y + 0.5, "z": 1, "v": 0.5, "p": 0.8 + 0.4 * sim.rng.randf()})
			sim._ev({"type": "chip", "x": c.x + 0.5, "y": c.y + 0.5, "z": 1})
	for o in sim.bunkers[0].obj:
		if o.m == bi and o.k != Gear.DOCK and was < o.a and bt >= o.a:
			_stand(o)
	if was < 0.95 and bt >= 0.95:
		for l in _lamps(bi):
			var y := _lamp(g, l.x, l.y)
			if y > 0:
				sim._set_tile(1, l.x, y, T.LAMP)
	if bt < 1.0:
		return
	var i := bi
	bi = -1
	_ok = false
	var at := Vector2(bay(i)) if i > 0 else Vector2(60, MID)
	sim._ev({"type": "wave", "x": at.x, "y": at.y, "z": 1})
	sim._ev({"type": "snd", "s": "module", "x": at.x, "y": at.y, "z": 1, "v": 0.9})
	sim._msg("%s собран: %s" % [MODS[i].name, MODS[i].one % power(sim.hull, i)], "aaff66")
	if full(sim.hull):
		course = _next(-1)
		sim._msg("«Заря» снова целая! Курс на Землю ждёт на мостике.", "ffe066")


func _stand(o: Dictionary) -> void:
	sim._set_tile(1, o.c.x, o.c.y, T.FORGE)
	var at := Gear.mid(o)
	for p in sim.players.values():
		if p.zone == 1 and p.pos.distance_to(at) < 1.0:
			p.pos = at + Vector2(0, 1.3)
	sim._ev({"type": "dust", "x": at.x, "y": at.y, "z": 1})
	sim._ev({"type": "snd", "s": "door", "x": at.x, "y": at.y, "z": 1, "v": 0.6})


## Сохранили посреди сборки — достраиваем разом
func _mend() -> void:
	_ok = true
	var g: Grid = sim.maps[1]
	for i in 7:
		if sim.hull.lvl[i] > 0:
			for q in cells(i):
				if g.at(q[0].x, q[0].y) == T.WALL:
					sim._set_tile(1, q[0].x, q[0].y, T.FLOOR)
	for i in 7:
		if sim.hull.lvl[i] > 0:
			for l in _lamps(i):
				var y := _lamp(g, l.x, l.y)
				if y > 0:
					sim._set_tile(1, l.x, y, T.LAMP)
	for o in sim.bunkers[0].obj:
		var t: int = g.at(o.c.x, o.c.y)
		var s := solid(o, sim.hull)
		if s != (t == T.FORGE) and (s or t == T.FORGE):
			sim._set_tile(1, o.c.x, o.c.y, T.FORGE if s else (T.FLOOR if o.k == Gear.DOCK and sim.hull.lvl[o.m] > 0 else T.WALL))


func capsule() -> Vector2:
	for o in sim.bunkers[0].obj:
		if o.k == Gear.CAPSULE:
			return Gear.mid(o)
	return sim.bunkers[0].entry


func board(p: Dictionary) -> void:
	p["aboard"] = true
	p.drone = false
	p.leap = 0.0
	p.dash_t = 0.0
	p.pos = capsule() + Vector2(0, 1.6)
	p.dpos = p.pos
	sim._ev({"type": "snd", "s": "door", "x": p.pos.x, "y": p.pos.y, "z": 1, "v": 0.7})


func unboard(p: Dictionary) -> void:
	p["aboard"] = false
	p.pos = capsule() + Vector2(sim.rng.randf_range(-0.6, 0.6), 2.0)
	p.dpos = p.pos


func update(dt: float) -> void:
	for p in sim.players.values():
		# на борту безопасно: раны и заряд понемногу возвращаются
		p.hp = minf(p.maxhp, p.hp + 6.0 * dt)
		p.bat = minf(p.maxbat, p.bat + 8.0 * dt)
		p.temp = 100.0
	if bi >= 0:
		_assemble(dt)
	elif not _ok:
		_mend()
		if not goals().has(course):
			course = _next(-1)
	if sim.players.is_empty() or go >= 0:
		return
	if course == HOME:
		if cd >= 0.0:
			cd -= dt
			if cd <= 0.0:
				sim.over = true
				sim.winner = -1
		return
	if not sim.players.values().all(func(p): return p.get("aboard", false)):
		cd = -1.0
		return
	if cd < 0.0:
		cd = DROP_T
		sim._msg("Все в капсуле. Высадка: %s!" % Defs.PLANETS[course].name, "ffe066")
	cd -= dt
	if cd <= 0.0:
		go = course


## Для клиентов: [курс, отсчёт, сколько в капсуле, что собирается, насколько, вложено 0..6, уровни 0..6, привезено 0..6]
func snap() -> PackedFloat32Array:
	var a := PackedFloat32Array([course, cd, sim.players.values().filter(func(p): return p.get("aboard", false)).size(), bi, bt])
	for k in ["paid", "lvl", "got"]:
		for v in sim.hull[k]:
			a.append(v)
	return a


# ------------------------------------------------------------------ подсказки

static func hint(o: Dictionary, sh: PackedFloat32Array, scrap: int) -> String:
	match int(o.k):
		Gear.NAV:
			if int(sh[0]) == HOME:
				return "[E] Курс на Землю" if sh[1] < 0.0 else "[E] Отложить прыжок"
			return "[E] Сменить курс. Сейчас: %s" % Defs.PLANETS[clampi(int(sh[0]), 0, 6)].name
		Gear.CAPSULE:
			return "[E] Сесть в капсулу: %s" % Defs.PLANETS[clampi(int(sh[0]), 0, 6)].name if int(sh[0]) != HOME else ""
		Gear.TROPHY: return "[E] Осмотреть полку"
		Gear.VERA: return "[E] Поговорить с Верой"
		Gear.MODULE, Gear.DOCK:
			var i := clampi(int(o.v), 0, 6)
			var m: Dictionary = MODS[i]
			var lvl := int(sh[S_LVL + i])
			if lvl == 0:
				if sh[S_GOT + i] < 1.0:
					return "Пустой узел: %s, планета %s" % [m.name.to_lower(), Defs.PLANETS[i].name]
				if sh[S_BI] >= 0.0:
					return ""
				var left := int(BUILD[i]) - int(sh[S_PAID + i])
				return ("[E] Собрать: %s · ещё %d лома" if scrap > 0 else "%s в трюме: на сборку нужно %d лома") % [m.name.to_lower() if scrap > 0 else m.name, left]
			var now: String = "%s, ур. %d · " % [m.name, lvl] + m.one % (lvl * int(m.k))
			if lvl >= MAX_LVL:
				return now
			var need := int(COST[lvl]) - int(sh[S_PAID + i])
			return ("[E] %s · улучшить: ещё %d лома" if scrap > 0 else "%s · до улучшения %d лома") % [now, need]
	return ""
