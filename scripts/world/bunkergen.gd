class_name BunkerGen
extends RefCounted
## Генератор бункеров. У каждого типа свой план, а у каждой комнаты своё назначение:
##   склад       — широкий проспект и отсеки по обе стороны;
##   лаборатория — круглый атриум, от него лучами круглые залы;
##   казарма     — кольцевой коридор вокруг поста управления;
##   гнездо      — пещеры, соединённые извилистыми ходами.
## Обязательно есть: лифт, генератор, терминал, медстанция, хранилище за дверью, тайник за трещиной.

const BW := 84
const BH := 58
const THEMES := ["Склад", "Лаборатория", "Казарма", "Гнездо", "Подводная база", "Корабль «Заря»"]
const T := Defs.T
## Настроение бункера: что в нём особенного
const MOODS := ["", "здесь гнездо", "под охраной", "полно тайников", "после аварии"]
const TITLES := [
	["Заросший склад", "Теплица-лаборатория", "Казарма лесничих", "Корневое гнездо"],
	["Ледяной склад", "Криолаборатория", "Полярная казарма", "Мёрзлое гнездо"],
	["Литейный склад", "Шлаковая лаборатория", "Казарма огнеупоров", "Пепельное гнездо"],
	["Грибной склад", "Споровая лаборатория", "Поющая казарма", "Грибница"],
	["Склад изоляторов", "Грозовая лаборатория", "Казарма громоотводов", "Стеклянное гнездо"],
	["Затонувший склад", "Лаборатория приливов", "Казарма ныряльщиков", "Коралловое гнездо"],
	["Проглоченный склад", "Лаборатория тканей", "Казарма в рёбрах", "Живое гнездо"]]


## Название бункера: у каждой планеты своё
static func title(theme: int, planet: int) -> String:
	return THEMES[theme] if theme > 3 else TITLES[clampi(planet, 0, 6)][theme]



## Тема известна заранее: по ней выбирается вид входа на поверхности
static func theme_of(idx: int) -> int:
	if idx == Quest.SEA:
		return 4
	return (idx * 7 + idx / 4) % 4


## Комната апгрейдов: ровно в одном бункере из каждых трёх подряд
static func has_forge(seed_: int, idx: int) -> bool:
	return idx < Quest.SEA and posmod(Defs.hash2(seed_ % 100003, idx / 3 + 7), 3) == idx % 3


static func generate(seed_: int, idx: int, planet := 0) -> Dictionary:
	# бывают неудачные раскладки — пробуем следующую, результат одинаков у всех игроков
	for attempt in 60:
		var b := _try(seed_ * 7919 + idx * 104729 + 17 + attempt * 1000003, idx, attempt < 40, has_forge(seed_, idx), planet)
		if not b.is_empty():
			return b
	return _try(17, idx, false, false, planet)


# ------------------------------------------------------------------ планы

static func _r(x: float, y: float, rx: float, ry: float, shape: String) -> Dictionary:
	return {"c": Vector2(x, y), "rx": rx, "ry": ry, "shape": shape, "role": ""}


## Комнаты и связи: rooms[0] всегда с лифтом; links — [откуда, куда, ширина], концы — номер комнаты или точка
static func _plan(theme: int, rng: RandomNumberGenerator) -> Dictionary:
	var rooms: Array = []
	var links: Array = []
	var j := func(a: float) -> float: return roundf(rng.randf_range(-a, a))
	# у каждого назначения есть своя планировка и ещё пять общих
	var draft := theme
	if theme < 4 and rng.randf() < 0.62:
		draft = rng.randi_range(5, 9)
	match draft:
		0:
			rooms.append(_r(11, 30, 6, 5, "oct"))
			rooms.append(_r(45, 30, 25, 3, "hall"))
			links.append([0, 1, 4.0])
			for i in 6:
				var top := i < 3
				var x: float = 28.0 + (i % 3) * 17.0 + j.call(1.0)
				rooms.append(_r(x, (15.0 if top else 46.0) + absf(j.call(1.0)), 7, 5, ["oct", "oct", "cross"][rng.randi() % 3]))
				links.append([i + 2, Vector2(x, 30), 4.0])
			# сквозные проходы между соседними отсеками
			links.append([2 + rng.randi() % 2, 0, 0.0])
			links[-1] = [2, 3, 2.6] if rng.randf() < 0.5 else [3, 4, 2.6]
			links.append([5, 6, 2.6] if rng.randf() < 0.5 else [6, 7, 2.6])
		1:
			var n := 7
			rooms.append(_r(13, 31, 6, 5, "round"))
			rooms.append(_r(42, 31, 10, 7, "round"))
			links.append([0, 1, 3.2])
			for i in range(1, 6):
				var a := PI + TAU * i / 6.0 + rng.randf_range(-0.12, 0.12)
				rooms.append(_r(42.0 + cos(a) * 29.0, 31.0 + sin(a) * 17.5, rng.randi_range(6, 7), 5, "round"))
				links.append([i + 1, 1, 3.2])
			# часть залов соединена напрямую, по дуге
			for i in range(2, n - 1):
				if rng.randf() < 0.55:
					links.append([i, i + 1, 2.4])
		2:
			rooms.append(_r(11, 30, 6, 5, "oct"))
			rooms.append(_r(42, 30, 9, 5, "oct"))
			var loop := [Vector2(31, 19), Vector2(53, 19), Vector2(60, 25), Vector2(60, 35), Vector2(53, 41), Vector2(31, 41), Vector2(24, 35), Vector2(24, 25)]
			for i in 8:
				links.append([loop[i], loop[(i + 1) % 8], 3.2])
			links.append([0, Vector2(24, 30), 3.2])
			links.append([1, Vector2(42, 19), 3.2])
			links.append([1, Vector2(42, 41), 3.2])
			rooms.append(_r(73, 30, 7, 6, "oct"))
			links.append([2, Vector2(60, 30), 3.2])
			for q in [[29, 9, 19], [55, 9, 19], [29, 51, 41], [55, 51, 41]]:
				var x: float = q[0] + j.call(2.0)
				rooms.append(_r(x, q[1], 8, 4, "oct"))
				links.append([rooms.size() - 1, Vector2(clampf(x, 32, 52), q[2]), 3.2])
		3:
			rooms.append(_r(12, rng.randi_range(22, 38), 7, 5.5, "round"))
			var tries := 0
			while rooms.size() < 9 and tries < 400:
				tries += 1
				var q := _r(rng.randi_range(12, BW - 12), rng.randi_range(14, BH - 10), rng.randf_range(5.5, 8.5), rng.randf_range(4.5, 6.5), "cave")
				var ok := true
				for o in rooms:
					var d: Vector2 = (q.c - o.c) / Vector2(q.rx + o.rx + 3.0, q.ry + o.ry + 3.0)
					if d.length() < 1.0:
						ok = false
				if ok:
					rooms.append(q)
			# каждая новая пещера — к ближайшей уже связанной, потом две лишние перемычки
			for i in range(1, rooms.size()):
				var best := 0
				for k in i:
					if rooms[k].c.distance_to(rooms[i].c) < rooms[best].c.distance_to(rooms[i].c):
						best = k
				_winding(links, rooms, i, best, rng)
			for k in 2:
				var a := rng.randi_range(1, rooms.size() - 1)
				var b := (a + rng.randi_range(1, rooms.size() - 2)) % rooms.size()
				if a != b and rooms[a].c.distance_to(rooms[b].c) < 34.0:
					_winding(links, rooms, a, b, rng)
		4:
			# купола на дне, соединённые прямыми трубами
			rooms.append(_r(12, 31, 6, 5, "round"))
			rooms.append(_r(42, 31, 9, 7, "round"))
			rooms.append(_r(27 + j.call(1.0), 15, 7, 5, "round"))
			rooms.append(_r(57 + j.call(1.0), 15, 7, 5, "round"))
			rooms.append(_r(27 + j.call(1.0), 48, 7, 5, "round"))
			rooms.append(_r(57 + j.call(1.0), 48, 7, 5, "round"))
			rooms.append(_r(72, 31, 7, 6, "round"))
			for l in [[0, 1], [1, 6], [0, 2], [2, 3], [3, 6], [0, 4], [4, 5], [5, 6]]:
				links.append([l[0], l[1], 3.0])
		5:
			# два проспекта и перемычки между ними
			rooms.append(_r(10, 31, 6, 5, "oct"))
			rooms.append(_r(43, 19, 25, 2.6, "hall"))
			rooms.append(_r(43, 43, 25, 2.6, "hall"))
			links.append_array([[0, Vector2(20, 19), 3.0], [0, Vector2(20, 43), 3.0]])
			for i in 3:
				rooms.append(_r(27.0 + i * 16.0 + j.call(1.0), 31, 6, 4, ["oct", "hex", "cross"][rng.randi() % 3]))
				var x: float = rooms[-1].c.x
				links.append_array([[rooms.size() - 1, Vector2(x, 19), 3.0], [rooms.size() - 1, Vector2(x, 43), 3.0]])
			rooms.append(_r(74, 31, 6, 6, "dia"))
			links.append_array([[6, Vector2(66, 19), 3.0], [6, Vector2(66, 43), 3.0]])
			for x in [30, 58]:
				rooms.append(_r(x + j.call(2.0), 51, 8, 3, "oct"))
				links.append([rooms.size() - 1, Vector2(rooms[-1].c.x, 43), 3.4])
			if rng.randf() < 0.6:
				rooms.append(_r(43 + j.call(6.0), 11, 7, 3, "oct"))
				links.append([rooms.size() - 1, Vector2(rooms[-1].c.x, 19), 3.4])
		6:
			# большая арена в середине
			rooms.append(_r(10, 32, 6, 5, "oct"))
			rooms.append(_r(42, 32, 14, 9, ["round", "hex", "oct"][rng.randi() % 3]))
			rooms[1]["arena"] = true
			links.append([0, 1, 3.6])
			for q in [[20, 13], [64, 13], [20, 50], [64, 50], [74, 32]]:
				rooms.append(_r(q[0] + j.call(1.5), q[1], rng.randi_range(6, 7), rng.randi_range(4, 5), ["oct", "hex", "dia"][rng.randi() % 3]))
				links.append([rooms.size() - 1, 1, 3.2])
			for l in [[2, 0], [4, 0], [3, 6], [5, 6], [2, 3], [4, 5]]:
				if rng.randf() < 0.45:
					links.append([l[0], l[1], 2.6])
		7:
			# сетка комнат, соединённых как лабиринт
			var cell := {}
			for y in 3:
				for x in 4:
					if (x == 0 and y == 1) or rng.randf() < 0.80:
						cell[Vector2i(x, y)] = -1
			var todo: Array = [Vector2i(0, 1)]
			while not todo.is_empty():
				var c: Vector2i = todo.pop_back()
				if cell[c] < 0:
					cell[c] = rooms.size()
					rooms.append(_r([11, 32, 53, 72][c.x] + j.call(1.0), [14, 32, 49][c.y] + (0.0 if c == Vector2i(0, 1) else j.call(1.0)), rng.randi_range(5, 8) if c.x > 0 else 6, rng.randi_range(4, 5), ["oct", "hex", "cross", "oct"][rng.randi() % 4]))
				var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
				_shuffle(dirs, rng)
				for d in dirs:
					var n: Vector2i = c + d
					if cell.get(n, 0) == -1:
						todo.append(c)
						cell[n] = rooms.size()
						rooms.append(_r([11, 32, 53, 72][n.x] + j.call(1.0), [14, 32, 49][n.y] + j.call(1.0), rng.randi_range(5, 8) if n.x > 0 else 6, rng.randi_range(4, 5), ["oct", "hex", "cross", "oct"][rng.randi() % 4]))
						links.append([cell[c], cell[n], 3.2])
						todo.append(n)
						break
					elif cell.get(n, -1) > cell[c] and rng.randf() < 0.18:
						links.append([cell[c], cell[n], 2.6])
		8:
			# широкий ствол, от него крылья
			rooms.append(_r(14, 31, 6, 5, "oct"))
			rooms.append(_r(42, 31, 9, 6, "hex"))
			links.append_array([[0, 1, 3.4], [Vector2(42, 11), Vector2(42, 53), 5.0]])
			for y in [13, 50]:
				for x in [18, 65]:
					rooms.append(_r(x + j.call(3.0), y, 8, 4, ["oct", "hall", "hex"][rng.randi() % 3] if y > 40 else "oct"))
					if rooms[-1].shape == "hall":
						rooms[-1].shape = "stadium"
					links.append([rooms.size() - 1, Vector2(42, y), 3.2])
			rooms.append(_r(69, 31, 8, 5, "dia"))
			links.append([6, 1, 3.2])
			for l in [[2, 0], [4, 0], [3, 6], [5, 6]]:
				if rng.randf() < 0.5:
					links.append([l[0], l[1], 2.6])
		9:
			# спираль: длинный ход закручивается к главному залу
			rooms.append(_r(10, 13, 6, 4, "oct"))
			rooms.append(_r(43, 31, 9, 5, "round"))
			var way := [Vector2(10, 13), Vector2(70, 13), Vector2(74, 20), Vector2(74, 44), Vector2(68, 50), Vector2(16, 50), Vector2(12, 44), Vector2(12, 32), Vector2(20, 27), Vector2(43, 31)]
			for i in way.size() - 1:
				links.append([way[i], way[i + 1], 3.6])
			for q in [[40, 13, 8, 4], [72, 32, 7, 5], [56, 49, 8, 4], [28, 50, 8, 4], [16, 34, 6, 5]]:
				rooms.append(_r(q[0] + j.call(1.0), q[1], q[2], q[3], ["oct", "hex", "round"][rng.randi() % 3]))
			# срезать путь можно через пару узких лазов
			for l in [[1, 2], [1, 3], [1, 4], [1, 5]]:
				if rng.randf() < 0.4:
					links.append([l[0], l[1], 2.2])
	if draft > 4 and theme == 3:
		# в гнезде всё оплывшее: пещеры вместо комнат, извилистые ходы вместо прямых
		for r in rooms:
			if r.shape != "hall":
				r.shape = "cave"
				r.rx += 0.8
				r.ry += 0.6
		var bent: Array = []
		for l in links:
			var a := _end(l[0], rooms)
			var b := _end(l[1], rooms)
			if a.distance_to(b) < 12.0:
				bent.append(l)
				continue
			var m := (a + b) * 0.5 + (b - a).orthogonal().normalized() * rng.randf_range(-3.5, 3.5)
			bent.append_array([[l[0], m, l[2]], [m, l[1], l[2] + 0.6]])
		links = bent
	elif draft > 4 and theme == 1:
		for r in rooms:
			if r.shape in ["oct", "cross"]:
				r.shape = "round"
	# зеркалим для разнообразия
	if rng.randf() < 0.5:
		for r in rooms:
			r.c.x = BW - 1 - r.c.x
		for l in links:
			for k in 2:
				if l[k] is Vector2:
					l[k] = Vector2(BW - 1 - l[k].x, l[k].y)
	for r in rooms:
		r.c = r.c.round()
	return {"rooms": rooms, "links": links}


static func _winding(links: Array, rooms: Array, a: int, b: int, rng: RandomNumberGenerator) -> void:
	var p: Vector2 = rooms[a].c
	var q: Vector2 = rooms[b].c
	var m := (p + q) * 0.5 + (q - p).orthogonal().normalized() * rng.randf_range(-6.0, 6.0)
	m = m.clamp(Vector2(6, 12), Vector2(BW - 7, BH - 7))
	links.append([a, m, rng.randf_range(2.6, 4.0)])
	links.append([m, b, rng.randf_range(2.6, 4.0)])


static func _inside(r: Dictionary, x: int, y: int, n: FastNoiseLite) -> bool:
	var d := Vector2(x, y) - (r.c as Vector2)
	var ax := absf(d.x)
	var ay := absf(d.y)
	var rx: float = r.rx
	var ry: float = r.ry
	match r.shape:
		"oct":
			return ax <= rx and ay <= ry and ax + ay <= rx + ry - ry * 0.62
		"hex":
			return ay <= ry and ax <= rx - ay * 0.55 + ry * 0.2
		"dia":
			return ax / (rx + 1.6) + ay / (ry + 1.6) <= 1.0
		"stadium":
			return pow(maxf(0.0, ax - (rx - ry)), 2) + ay * ay <= pow(ry + 0.35, 2)
		"round":
			return pow(ax / (rx + 0.35), 2) + pow(ay / (ry + 0.35), 2) <= 1.0
		"hall":
			return pow(maxf(0.0, ax - (rx - ry)), 2) + ay * ay <= pow(ry + 0.35, 2)
		"cross":
			return ax <= rx and ay <= ry and ((ax <= rx * 0.60) or (ay <= ry * 0.45)) and ax + ay <= rx + ry - 1.0
		"cave":
			return sqrt(pow(ax / rx, 2) + pow(ay / ry, 2)) <= 1.0 + n.get_noise_2d(x, y) * 0.42
	return false


# ------------------------------------------------------------------ сборка

static func _try(sd: int, idx: int, strict: bool, want_forge := false, planet := 0) -> Dictionary:
	var g := Grid.new(BW, BH, T.WALL)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var theme := theme_of(idx)
	var plan := _plan(theme, rng)
	var rooms: Array = plan.rooms
	if rooms.size() < 6:
		return {}
	var noise := FastNoiseLite.new()
	noise.seed = sd
	noise.frequency = 0.16
	# комнаты
	var inroom := {}
	for r in rooms:
		for y in range(floori(r.c.y - r.ry) - 3, ceili(r.c.y + r.ry) + 4):
			for x in range(floori(r.c.x - r.rx) - 3, ceili(r.c.x + r.rx) + 4):
				if x > 1 and y > 1 and x < BW - 2 and y < BH - 2 and _inside(r, x, y, noise):
					g.put(x, y, T.FLOOR)
					inroom[Vector2i(x, y)] = true
	# коридоры: прямые любой толщины под любым углом
	var cor := {}
	for l in plan.links:
		var a := _end(l[0], rooms)
		var b := _end(l[1], rooms)
		_line(g, a, b, l[2], cor)

	# колонны: ряды или кольцо, коридоры остаются свободными
	for r in rooms:
		var ring: bool = r.get("arena", false)
		if r == rooms[0] or r.shape in ["cave", "hall"] or r.rx < 6 or (not ring and rng.randf() > 0.34):
			continue
		var pl: Array = []
		if ring:
			for i in 8:
				var a := TAU * (i + 0.5) / 8.0
				pl.append(Vector2(cos(a) * r.rx * 0.62, sin(a) * r.ry * 0.60))
		else:
			for q in [[-0.5, -0.45], [0.5, -0.45], [-0.5, 0.5], [0.5, 0.5]]:
				pl.append(Vector2(q[0] * r.rx, q[1] * r.ry))
		for q in pl:
			var c := Vector2i((r.c + q).round())
			if not cor.has(c) and g.at(c.x, c.y) == T.FLOOR:
				g.put(c.x, c.y, T.WALL)
	var mood := 0
	if theme != 4 and rng.randf() < 0.55:
		mood = rng.randi_range(1, 4)

	var used := {}
	var ladder := Vector2i(rooms[0].c) - Vector2i(0, 1)
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			used[ladder + Vector2i(dx, dy)] = true

	# назначение комнат
	var roles: Array = ["power", "control", "med"]
	var rest: Array = [["store", "arsenal", "store", "mess", "store", "cells"], ["lab", "archive", "store", "lab", "cells", "lab"], ["dorm", "arsenal", "mess", "dorm", "store", "cells"], ["nest", "nest", "store", "nest", "cells", "nest"], ["lab", "store", "dorm", "mess"]][theme]
	var order: Array = []
	for i in range(1, rooms.size()):
		if rooms[i].shape != "hall":
			order.append(i)
	# генератор — недалеко от лифта, чтобы не блуждать в темноте
	order.sort_custom(func(p, q): return rooms[p].c.distance_to(rooms[0].c) < rooms[q].c.distance_to(rooms[0].c))
	var pw := rng.randi_range(0, 1)
	var power: int = order[pw]
	order.remove_at(pw)
	_shuffle(order, rng)
	order.push_front(power)
	for k in order.size():
		rooms[order[k]].role = roles[k] if k < 3 else rest[(k - 3) % rest.size()]
	rooms[0].role = "entry"
	if theme != 3:
		for r in rooms:
			if r.role == "":
				r.role = "hall"

	# хранилище и тайник — пристройки над комнатами
	var crates: Array = []
	var vault: Array = []
	var cache: Array = []
	var doors: Array = []
	var cracks: Array = []
	var around: Array = order.duplicate()
	_shuffle(around, rng)
	for i in around:
		var v := _annex(g, rooms[i], 7, 5, 1, rng)
		if v.size.x > 0:
			_fill(g, v)
			var dx := v.position.x + 3
			doors = [Vector2i(dx, v.end.y)]
			g.put(dx, v.end.y, T.DOOR)
			used[Vector2i(dx, v.end.y + 1)] = true
			used[Vector2i(dx, v.end.y + 2)] = true
			for k in 3:
				var c := Vector2i(v.position.x + 1 + k * 2, v.position.y)
				g.put(c.x, c.y, [T.CRATE_GUN, T.CRATE_ENG, T.CRATE_MED][k])
				crates.append(c)
				vault.append(c)
			break
	if doors.is_empty():
		return {}
	around.push_back(0)
	for i in around:
		var v := _annex(g, rooms[i], 4, 3, 2, rng)
		if v.size.x > 0:
			_fill(g, v)
			var dx := v.position.x + 1
			cracks = [Vector2i(dx, v.end.y), Vector2i(dx + 1, v.end.y)]
			for c in cracks:
				g.put(c.x, c.y, T.CRACK)
				used[c + Vector2i(0, 1)] = true
			for c in [v.position, Vector2i(v.end.x - 1, v.position.y)]:
				g.put(c.x, c.y, T.CRATE_ENG if cache.is_empty() else T.CRATE)
				crates.append(c)
				cache.append(c)
			break
	if cracks.is_empty() and strict:
		return {}

	# приборы
	var gen := Vector2i(-1, -1)
	var term := gen
	var med := gen
	for r in rooms:
		match r.role:
			"power": gen = _back_wall(g, r, used, cor, rng, true)
			"control": term = _back_wall(g, r, used, cor, rng, true)
			"med": med = _back_wall(g, r, used, cor, rng, true)
	if gen.x < 0 or term.x < 0 or med.x < 0:
		return {}
	g.put(gen.x, gen.y, T.GEN_OFF)
	g.put(term.x, term.y, T.TERM)
	g.put(med.x, med.y, T.MED)

	# вентили и капсула подводной базы
	var valves: Array = []
	var pod := Vector2i(-1, -1)
	if theme == 4:
		for r in rooms:
			if r.role in ["lab", "store", "dorm"]:
				var c := _back_wall(g, r, used, cor, rng, true)
				if c.x < 0:
					return {}
				g.put(c.x, c.y, T.VALVE_OFF)
				valves.append(c)
		if valves.size() < 3:
			return {}
		pod = Vector2i(doors[0].x, doors[0].y - 3)
		g.put(pod.x, pod.y, T.POD)

	# комната апгрейдов: горн у задней стены, дела разнесены по краям
	var forge := {}
	if want_forge:
		for r in rooms:
			if r.role in rest and r.shape != "hall" and r.rx < 10.0:
				forge = _forge(g, r, used, cor)
				if not forge.is_empty():
					r["was"] = r.role
					r.role = "forge"
					break
		if forge.is_empty() and strict:
			return {}

	# ящики: по одному на комнату, вид ящика — по её назначению
	var kind := {"power": T.CRATE_ENG, "control": T.CRATE_GUN, "med": T.CRATE_MED, "store": T.CRATE, "lab": T.CRATE_MED, "dorm": T.CRATE_GUN, "mess": T.CRATE, "nest": T.CRATE_ENG, "arsenal": T.CRATE_GUN, "archive": T.CRATE_ENG, "cells": T.CRATE_MED}
	for r in rooms:
		var look: String = r.get("was", r.role)   # в комнате горна ящик остаётся прежнего вида
		if kind.has(look):
			var c := _free(g, r, used, cor, rng)
			if c.x < 0:
				return {}
			g.put(c.x, c.y, kind[look])
			crates.append(c)
	var obj := _gear(g, rooms, used, cor, planet, mood, theme, rng)
	if obj.is_empty() and strict:
		return {}
	for r in rooms:
		_furnish(g, r, theme, used, cor, rng)
	if mood == 4:
		# взрыв разметал бочки и обломки по залам
		for k in 7:
			var c := _free(g, rooms[rng.randi_range(1, rooms.size() - 1)], used, cor, rng)
			if c.x >= 0:
				g.put(c.x, c.y, T.BARREL)

	# лампы по задней стене (горят, когда запущен генератор)
	var lamps: Array = []
	for r in rooms:
		var n := 2 if r.rx < 12 else 5
		for k in n:
			var x := roundi(r.c.x - r.rx * 0.62 + r.rx * 1.24 * k / (n - 1))
			var y := _top(g, r, x)
			if y > 1 and g.at(x, y - 1) == T.WALL and not (mood == 4 and rng.randf() < 0.45):
				g.put(x, y - 1, T.LAMP_OFF)
				lamps.append(Vector2i(x, y - 1))
	# ловушки — только в коридорах и так, чтобы сбоку можно было пройти
	var traps: Array = []
	for c in cor:
		if traps.size() >= (24 if planet == 4 else 14):
			break
		if inroom.has(c) or g.at(c.x, c.y) != T.FLOOR or rng.randf() > 0.05 or Vector2(c).distance_to(Vector2(ladder)) < 10.0:
			continue
		for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var q: Vector2i = c + o
			if cor.has(q) and not inroom.has(q) and g.at(q.x, q.y) == T.FLOOR:
				g.put(q.x, q.y, T.TRAP)
				traps.append(q)
	for c in cor:
		if not inroom.has(c) and g.at(c.x, c.y) == T.FLOOR and rng.randf() < 0.06 and theme != 3:
			g.put(c.x, c.y, T.PIPE)

	# ключ-карта — в самой дальней комнате от лифта
	var far: Dictionary = rooms[1]
	for r in rooms:
		if r.c.distance_to(rooms[0].c) > far.c.distance_to(rooms[0].c):
			far = r
	var key := _near_free(g, Vector2i(far.c))
	var spawns: Array = []
	for i in range(2, rooms.size()):
		spawns.append(Vector2(_near_free(g, Vector2i(rooms[i].c))) + Vector2(0.5, 0.5))
	_dress(g, planet, inroom, used, rng)
	# кабина лифта
	for dy in range(-2, 1):
		for dx in range(-2, 3):
			g.put(ladder.x + dx, ladder.y + dy, T.BASE if dy == -2 or absi(dx) == 2 else T.LIFTF)
	if theme != 4 and WorldGen.entry_kind(idx) > 0:
		# лестница или трос: кабины нет, вокруг свободный пол
		for dy in range(-2, 1):
			for dx in range(-2, 3):
				g.put(ladder.x + dx, ladder.y + dy, T.WALL if dy == -2 else T.FLOOR)
	g.put(ladder.x, ladder.y, T.LADDER)
	var res := {"grid": g, "ladder": ladder, "entry": Vector2(ladder) + Vector2(0.5, 1.7), "crates": crates, "vault": vault, "cache": cache, "spawns": spawns, "gen": gen, "term": term,
		"med": med, "doors": doors, "cracks": cracks, "lamps": lamps, "traps": traps, "key": Vector2(key) + Vector2(0.5, 0.5), "theme": theme, "valves": valves, "pod": pod, "forge": forge, "planet": planet, "obj": obj, "mood": mood}
	return res if _reachable(res) else {}


## Планета пробралась внутрь: наледь, лужи, слизь — пятнами по комнатам
static func _dress(g: Grid, planet: int, inroom: Dictionary, used: Dictionary, rng: RandomNumberGenerator) -> void:
	var t: int = [-1, T.ICE, -1, T.SLIME, -1, T.SHALLOW, T.SLIME][planet]
	if t < 0:
		return
	var n := FastNoiseLite.new()
	n.seed = rng.randi() & 0xffffff
	n.frequency = 0.13
	for c in inroom:
		if g.at(c.x, c.y) == T.FLOOR and not used.has(c) and n.get_noise_2d(c.x, c.y) > (0.22 if planet != 5 else 0.28):
			g.put(c.x, c.y, t)


## Приборы, с которыми можно играть, и украшения планеты
static func _gear(g: Grid, rooms: Array, used: Dictionary, cor: Dictionary, planet: int, mood: int, theme: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var ord: Array = range(1, rooms.size()).filter(func(i): return rooms[i].shape != "hall" and rooms[i].role != "forge")
	_shuffle(ord, rng)
	var add := func(k: int, i: int, wall: bool, more := {}) -> bool:
		var r: Dictionary = rooms[i]
		var c := _back_wall(g, r, used, cor, rng) if wall else _free(g, r, used, cor, rng)
		if c.x < 0 or g.at(c.x, c.y + 1) != T.FLOOR:
			return false
		g.put(c.x, c.y, T.FORGE)
		var o := {"k": k, "c": c}
		o.merge(more)
		out.append(o)
		return true
	var some := func(k: int, n: int, wall: bool, more := {}) -> int:
		var got := 0
		for t in n * 5:
			if got >= n:
				break
			if add.call(k, ord[(t + k * 3) % ord.size()], wall, more):
				got += 1
		return got
	some.call(Gear.HOLO, 1, false)
	some.call(Gear.NATIVE[clampi(planet, 0, 6)], 2, false)
	# лазы связывают самые далёкие комнаты
	for pair in (2 if mood == 4 else 1):
		var a: int = ord[pair]
		var b: int = a
		for i in ord:
			if rooms[i].c.distance_to(rooms[a].c) > rooms[b].c.distance_to(rooms[a].c):
				b = i
		var at := out.size()
		if a != b and add.call(Gear.VENT, a, true):
			if add.call(Gear.VENT, b, true):
				out[at]["to"] = at + 1
				out[at + 1]["to"] = at
			else:
				var c: Vector2i = out.pop_back().c
				g.put(c.x, c.y, T.FLOOR)
	some.call(Gear.LOCKER, [2, 2, 2, 6, 2][mood], true)
	some.call(Gear.SENTRY, [1 if rng.randf() < 0.6 else 0, 0, 3, 1, 0][mood], false)
	if rng.randf() < 0.55:
		some.call(Gear.SYNTH, 1, true)
	if rng.randf() < (0.9 if planet == 1 else 0.45):
		some.call(Gear.CRYO, 1, true)
	some.call(Gear.DECOR, 7, false, {"v": planet if theme != 4 else 5})
	return out


## Горн в три клетки у задней стены, провод у одного края, лава у другого, охлаждение внизу
static func _forge(g: Grid, r: Dictionary, used: Dictionary, cor: Dictionary) -> Dictionary:
	var at := Vector2i(-1, -1)
	for x in range(int(r.c.x - r.rx) + 2, int(r.c.x + r.rx) - 1):
		var y := _top(g, r, x)
		var ok := y > 4
		for dx in [-1, 0, 1]:
			var c := Vector2i(x + dx, y)
			ok = ok and _ok_cell(g, c, used, cor) and g.at(c.x, y - 1) == T.WALL and g.at(c.x, y - 2) == T.WALL and g.at(c.x, y + 1) == T.FLOOR
		if ok and (at.x < 0 or absf(x - r.c.x) < absf(at.x - r.c.x)):
			at = Vector2i(x, y)
	if at.x < 0:
		return {}
	var cells: Array = []
	for y in range(int(r.c.y - r.ry), int(r.c.y + r.ry) + 1):
		for x in range(int(r.c.x - r.rx), int(r.c.x + r.rx) + 1):
			var c := Vector2i(x, y)
			if _ok_cell(g, c, used, cor) and Vector2(c).distance_to(at) > 3.5 and y > at.y:
				cells.append(c)
	var pick := func(score: Callable) -> Vector2i:
		var best := Vector2i(-1, -1)
		for c in cells:
			if best.x < 0 or score.call(c) > score.call(best):
				best = c
		return best
	if cells.is_empty():
		return {}
	var wire: Vector2i = pick.call(func(c): return -c.x * 2.0 - absf(c.y - r.c.y))
	var lava: Vector2i = pick.call(func(c): return c.x * 2.0 - absf(c.y - r.c.y))
	var cool: Vector2i = pick.call(func(c): return minf(Vector2(c).distance_to(wire), Vector2(c).distance_to(lava)) + c.y * 0.8)
	if lava.x - wire.x < 8 or Vector2(cool).distance_to(wire) < 4.0 or Vector2(cool).distance_to(lava) < 4.0:
		return {}
	for c in [at, at + Vector2i(1, 0), at + Vector2i(-1, 0), wire, lava, cool]:
		g.put(c.x, c.y, T.FORGE)
		_take(c, used)
	for dx in range(-2, 3):
		used[at + Vector2i(dx, 2)] = true
	return {"at": at, "wire": wire, "lava": lava, "cool": cool}


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


static func _end(e, rooms: Array) -> Vector2:
	if e is Vector2:
		return e
	# у комнаты с лифтом проход начинается ниже кабины
	return rooms[e].c + (Vector2(0, 2) if e == 0 else Vector2.ZERO)


static func _fill(g: Grid, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.put(x, y, T.FLOOR)


static func _line(g: Grid, a: Vector2, b: Vector2, w: float, c: Dictionary) -> void:
	var lo := a.min(b) - Vector2(w, w)
	var hi := a.max(b) + Vector2(w, w)
	for y in range(maxi(2, floori(lo.y)), mini(BH - 2, ceili(hi.y) + 1)):
		for x in range(maxi(2, floori(lo.x)), mini(BW - 2, ceili(hi.x) + 1)):
			var p := Vector2(x, y)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= w * 0.5:
				if g.at(x, y) == T.WALL:
					g.put(x, y, T.FLOOR)
				c[Vector2i(x, y)] = true


## Верхняя клетка пола комнаты в столбце x (или -1)
static func _top(g: Grid, r: Dictionary, x: int) -> int:
	var y := int(r.c.y)
	if g.at(x, y) == T.WALL:
		return -1
	while y > 1 and g.at(x, y - 1) != T.WALL:
		y -= 1
		if y < r.c.y - r.ry - 2:
			return -1
	return y


## Место для пристройки над комнатой: сплошной камень вокруг, снизу стена толщиной в клетку
static func _annex(g: Grid, r: Dictionary, w: int, h: int, open_w: int, rng: RandomNumberGenerator) -> Rect2i:
	var off := (w - open_w) / 2
	for k in 26:
		var dx := int(r.c.x) + rng.randi_range(-int(r.rx), int(r.rx))
		var y := _top(g, r, dx)
		if y < 0 or (open_w == 2 and _top(g, r, dx + 1) != y):
			continue
		var v := Rect2i(dx - off, y - 1 - h, w, h)
		if v.position.y < 2 or v.position.x < 2 or v.end.x > BW - 2:
			continue
		var ok := true
		for yy in range(v.position.y - 1, v.end.y + 1):
			for xx in range(v.position.x - 1, v.end.x + 1):
				if g.at(xx, yy) != T.WALL:
					ok = false
		if ok:
			return v
	return Rect2i()


static func _ok_cell(g: Grid, c: Vector2i, used: Dictionary, cor: Dictionary) -> bool:
	return g.at(c.x, c.y) == T.FLOOR and not used.has(c) and not cor.has(c)


static func _take(c: Vector2i, used: Dictionary) -> Vector2i:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			used[c + Vector2i(dx, dy)] = true
	return c


## Место у задней стены; центральные столбцы пробуем первыми
static func _back_wall(g: Grid, r: Dictionary, used: Dictionary, cor: Dictionary, rng: RandomNumberGenerator, center := false) -> Vector2i:
	var xs: Array = range(int(r.c.x - r.rx) + 1, int(r.c.x + r.rx))
	_shuffle(xs, rng)
	if center:
		xs.sort_custom(func(a, b): return absf(a - r.c.x) < absf(b - r.c.x))
	for x in xs:
		var y := _top(g, r, x)
		if y < 0:
			continue
		var c := Vector2i(x, y)
		if _ok_cell(g, c, used, cor) and g.at(x, y - 1) == T.WALL and g.at(x, y + 1) == T.FLOOR:
			return _take(c, used)
	return Vector2i(-1, -1)


static func _free(g: Grid, r: Dictionary, used: Dictionary, cor: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	for k in 60:
		var c := Vector2i(int(r.c.x) + rng.randi_range(-int(r.rx), int(r.rx)), int(r.c.y) + rng.randi_range(-int(r.ry) + 1, int(r.ry)))
		if _ok_cell(g, c, used, cor):
			return _take(c, used)
	return Vector2i(-1, -1)


## Обстановка: ряды стеллажей, коек, лабораторных столов — по назначению комнаты
static func _furnish(g: Grid, r: Dictionary, theme: int, used: Dictionary, cor: Dictionary, rng: RandomNumberGenerator) -> void:
	var rows := func(t: int, sx: int, sy: int, chance: float, alt := -1) -> void:
		var i := 0
		for y in range(int(r.c.y - r.ry) + 1, int(r.c.y + r.ry) + 1, sy):
			for x in range(int(r.c.x - r.rx) + 1, int(r.c.x + r.rx) + 1, sx):
				var c := Vector2i(x, y)
				i += 1
				if _ok_cell(g, c, used, cor) and rng.randf() < chance:
					g.put(x, y, alt if alt >= 0 and i % 3 == 0 else t)
					_take(c, used)
	var wall := func(t: int, n: int) -> void:
		for k in n:
			var c := _back_wall(g, r, used, cor, rng)
			if c.x >= 0:
				g.put(c.x, c.y, t)
	var loose := func(t: int, n: int) -> void:
		for k in n:
			var c := _free(g, r, used, cor, rng)
			if c.x >= 0:
				g.put(c.x, c.y, t)
				if t == T.EGG:
					for o in 9:
						var q := c + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-1, 2))
						if g.at(q.x, q.y) == T.FLOOR:
							g.put(q.x, q.y, T.SLIME)
	match r.role:
		"entry": wall.call(T.SHELF if theme != 1 else T.SERVER, 2)
		"power":
			wall.call(T.SERVER, 2)
			loose.call(T.BARREL, 2)
		"control":
			wall.call(T.SERVER, 4)
			loose.call(T.TABLE, 1)
		"med":
			rows.call(T.BED, 3, 3, 0.85)
		"store":
			rows.call(T.SHELF, 2, 3, 0.85)
			loose.call(T.BARREL, 1)
		"lab":
			wall.call(T.SERVER, 2)
			rows.call(T.TABLE, 3, 3, 0.8, T.SERVER)
		"dorm": rows.call(T.BED, 3, 2, 0.9)
		"arsenal":
			wall.call(T.SHELF, 4)
			rows.call(T.SHELF, 4, 3, 0.8, T.TABLE)
		"archive":
			wall.call(T.SERVER, 3)
			rows.call(T.SERVER, 3, 3, 0.75)
		"cells":
			rows.call(T.BED, 4, 3, 0.9)
			wall.call(T.SHELF, 1)
		"mess": rows.call(T.TABLE, 3, 3, 0.9)
		"nest":
			loose.call(T.EGG, rng.randi_range(2, 4))
			wall.call(T.SHELF, 1)
		"hall": loose.call(T.BARREL, 2)
	if theme == 3 and r.role != "entry" and r.role != "nest" and rng.randf() < 0.5:
		loose.call(T.EGG, 1)


static func _near_free(g: Grid, c: Vector2i) -> Vector2i:
	for rad in 6:
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if g.walkable(c.x + dx, c.y + dy) and g.at(c.x + dx, c.y + dy) != T.TRAP:
					return c + Vector2i(dx, dy)
	return c


## До всех приборов, ящиков и ключа можно дойти (дверь и трещину считаем открываемыми)
static func _reachable(b: Dictionary) -> bool:
	var g: Grid = b.grid
	var start := Vector2i(b.entry)
	var seen := {start: true}
	var q: Array = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if seen.has(n):
				continue
			var tt := g.at(n.x, n.y)
			if g.walkable(n.x, n.y) or tt == T.DOOR or tt == T.CRACK:
				seen[n] = true
				q.append(n)
	var need: Array = b.crates + [b.gen, b.term, b.med] + b.valves + b.forge.values() + b.obj.filter(func(o): return o.k != Gear.DECOR).map(func(o): return o.c)
	if b.pod.x >= 0:
		need.append(b.pod)
	for c in need:
		if not (seen.has(c + Vector2i(0, 1)) or seen.has(c + Vector2i(1, 0)) or seen.has(c + Vector2i(-1, 0)) or seen.has(c + Vector2i(0, -1))):
			return false
	for c in b.spawns:
		if not seen.has(Vector2i(c)):
			return false
	return seen.has(Vector2i(b.key))
