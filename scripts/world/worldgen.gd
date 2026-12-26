class_name WorldGen
extends RefCounted
## Генератор карт. Одинаковый сид даёт одинаковую карту на всех клиентах.

const W := 380
const H := 380
const OLD := 300            # сторона карты до версии 1.4: такие сохранения ещё открываются

static var _cache_seed := -1
static var _cache: Dictionary = {}

# Стоимость прохода тропинки по тайлу (-1 — непроходимо)
const PATH_W := [1.0, 1.0, 1.2, 1.2, 1.0, 3.5, 3.5, 1.8, 14.0, 45.0, 60.0, 1.5, 1.0, 1.8, 26.0, 6.0,
	1.4, 1.4, -1.0, 1.0, -1.0, 1.0, 1.0, 1.0, 1.0, 1.0, -1.0, 1.0, -1.0, 1.0, -1.0, 1.0]
const MAX_BRIDGES := 4      # мостов на всю карту, остальные переправы — броды
const MAX_BRIDGE_LEN := 12


static func _noise(s: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct
	return n


## Возвращает свежую (не общую) карту мира. Результат последнего сида кэшируется для превью.
static func overworld(seed_: int, use_cache := true) -> Dictionary:
	if use_cache and _cache_seed == seed_:
		var c := _cache
		_cache = {}
		_cache_seed = -1
		return c
	return _generate(seed_)


## Карта уже посчитана?
static func ready_for(seed_: int) -> bool:
	return _cache_seed == seed_


static func put_cache(seed_: int, w: Dictionary) -> void:
	_cache = w
	_cache_seed = seed_


static func preview(seed_: int) -> Dictionary:
	if _cache_seed != seed_:
		_cache = _generate(seed_)
		_cache_seed = seed_
	return _cache


## Номер мира = сид * 10 + планета
static func wid(sd: int, planet: int) -> int:
	return sd * 10 + planet


static func _generate(world_id: int) -> Dictionary:
	Quest.SEA = 10
	houses = false
	var planet := world_id % 10
	var seed_ := world_id / 10 + planet * 1000003
	var g := Grid.new(W, H, Defs.T.GRASS)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var n_el := _noise(seed_, 0.011, 5)
	var n_mo := _noise(seed_ + 101, 0.017, 4)
	var n_de := _noise(seed_ + 202, 0.08, 2)
	var n_ri := _noise(seed_ + 303, 0.0055, 2)
	var n_wb := _noise(seed_ + 404, 0.025, 2)
	var n_fl := _noise(seed_ + 505, 0.07, 1)
	var n_rg := _noise(seed_ + 707, 0.013, 3)   # скальные гряды
	var n_gp := _noise(seed_ + 808, 0.045, 1)   # где в грядах проходы
	var n_oc := _noise(seed_ + 909, 0.11, 2)    # отдельные скалы

	# 1. Рельеф, вода, леса, луга
	for y in H:
		for x in W:
			var nx := float(x) / W * 2.0 - 1.0
			var ny := float(y) / H * 2.0 - 1.0
			var edge := maxf(absf(nx), absf(ny))
			var e := n_el.get_noise_2d(x, y) * 0.55 + 0.5 + pow(edge, 8.0) * 0.9
			var m := n_mo.get_noise_2d(x, y)
			var d := n_de.get_noise_2d(x, y)
			var wx := float(x) + n_wb.get_noise_2d(x, y) * 30.0
			var wy := float(y) + n_wb.get_noise_2d(y + 999, x) * 30.0
			var r := absf(n_ri.get_noise_2d(wx, wy))
			var t: int = Defs.T.GRASS
			if e > 0.82:
				t = Defs.T.ROCK
			elif e > 0.76:
				t = Defs.T.BOULDER if d > 0.15 else (Defs.T.PEBBLES if d > -0.15 else Defs.T.MOSS)
			elif e > 0.70:
				t = Defs.T.HILL if d > -0.05 else Defs.T.MOSS
			elif e < 0.185:
				t = Defs.T.DEEP
			elif e < 0.225:
				t = Defs.T.WATER
			elif e < 0.250:
				t = Defs.T.SHALLOW
			elif e < 0.275:
				t = Defs.T.SAND
			else:
				t = _land(m, d, e, n_fl.get_noise_2d(x, y), rng)
			# реки
			if e >= 0.185 and e < 0.74:
				if r < 0.013:
					t = Defs.T.DEEP if r < 0.005 else Defs.T.WATER
				elif r < 0.021:
					t = Defs.T.SHALLOW
				elif r < 0.034 and (t == Defs.T.TREE or t == Defs.T.PINE):
					t = Defs.T.TALLGRASS
			# скалы: длинные гряды с проходами и одиночные выходы камня
			if e >= 0.29 and e < 0.78 and r > 0.045:
				var rg := absf(n_rg.get_noise_2d(x, y)) + maxf(0.0, n_gp.get_noise_2d(x, y) - 0.12) * 0.35
				var oc := n_oc.get_noise_2d(x, y)
				# местами гряда расширяется в целый массив
				var wide := 0.016 + maxf(0.0, n_gp.get_noise_2d(x * 0.32 + 1000.0, y * 0.32)) * 0.105
				if rg < wide or oc > 0.47:
					t = Defs.T.ROCK
				elif rg < wide + 0.014 or oc > 0.41:
					var v := rng.randf()
					t = Defs.T.BOULDER if v < 0.22 else (Defs.T.PEBBLES if v < 0.6 else (Defs.T.HILL if v < 0.85 else Defs.T.MOSS))
				elif rg < wide + 0.034 and rng.randf() < 0.10:
					t = Defs.T.PEBBLES if rng.randf() < 0.7 else Defs.T.BOULDER
			g.t[y * W + x] = t
	if planet > 0:
		_replanet(g, planet, rng)
	_shape_rocks(g)
	_thin_woods(g, rng)

	# 2. Место крушения корабля
	var crash := _find_open(g, Vector2i(W / 2, H / 2), rng, 13, 9)
	_place_crash(g, crash, rng)
	var spawn := Vector2(crash) + Vector2(0.5, 4.5)

	# 3. Руины
	var ruins: Array = []
	var loot: Array = []
	var taken: Array = [Rect2i(crash - Vector2i(16, 12), Vector2i(32, 24))]
	var sea := {}
	if planet == 0:
		sea = _place_sea(g, rng, n_de)
		taken.append(sea.rect)
	var tries := 0
	while ruins.size() < 12 and tries < 700:
		tries += 1
		var rw := rng.randi_range(6, 12)
		var rh := rng.randi_range(5, 9)
		var rr := Rect2i(rng.randi_range(10, W - rw - 10), rng.randi_range(10, H - rh - 10), rw, rh)
		if _overlaps(taken, rr.grow(9 if tries < 400 else 4)) or _bad_count(g, rr) > 3:
			continue
		taken.append(rr.grow(2))
		_place_ruin(g, rr, rng, loot)
		ruins.append(Vector2i(rr.position.x + rw / 2, rr.end.y - 1))

	# 4. Люки бункеров
	var hatches: Array = []
	tries = 0
	while hatches.size() < Quest.SEA and tries < 9000:
		tries += 1
		var p := Vector2i(rng.randi_range(20, W - 21), rng.randi_range(14, H - 18))
		if p.distance_to(crash) < 36:
			continue
		var ok := true
		for q in hatches:
			if p.distance_to(q) < 84 - tries / 200:
				ok = false
				break
		if not ok or _overlaps(taken, house_rect(p, hatches.size()).grow(3)) or _bad_count(g, house_rect(p, hatches.size()).grow(1)) > 10 + tries / 40:
			continue
		_place_house(g, p, hatches.size(), rng)
		taken.append(house_rect(p, hatches.size()).grow(2))
		hatches.append(p)

	# 4б. Ракетная станция, станции инфраструктуры, тайники с деталями и топливом
	var pad := _place_pad(g, crash, rng, taken)
	var spots: Array = [pad, crash]
	for h in hatches:
		spots.append(h)
	var quest := _place_quest(g, planet, rng, taken, spots)
	if planet == 0:
		hatches.append(sea.hatch)
	var stations: Array = _spots(g, 6, 74.0, spots, rng, taken)
	for c in stations:
		_clearing(g, c, 2, Defs.T.PAD, rng)
		g.put(c.x, c.y, Defs.T.STATION_OFF)
	var parts: Array = _spots(g, Loot.PARTS_TOP, 60.0, [pad, crash], rng, taken)
	for c in parts:
		_debris(g, c, rng)
	var fuels: Array = _spots(g, Loot.FUEL_MAP, 50.0, [pad, crash] + parts, rng, taken)
	for c in fuels:
		_clearing(g, c, 1, Defs.T.PEBBLES, rng)

	# 5. Тропинки: сеть от корабля к бункерам и руинам
	var n_wa := _noise(seed_ + 606, 0.075, 2)
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, W, H)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.update()
	for y in H:
		for x in W:
			var pt := g.t[y * W + x]
			var pw: float = PATH_W[pt] if pt < PATH_W.size() else (1.6 if pt == Defs.T.ICE or pt == Defs.T.PAD else -1.0)
			if pw < 0.0:
				a.set_point_solid(Vector2i(x, y), true)
			else:
				# сильный шум стоимости заставляет тропу петлять, а не идти по линейке
				var wob := clampf(n_wa.get_noise_2d(x, y) * 1.3 + 0.5, 0.0, 1.0)
				a.set_point_weight_scale(Vector2i(x, y), pw + wob * wob * 14.0 + rng.randf() * 1.5)
	var start := Vector2i(spawn)
	var bridges := 0
	var net_pts: Array = [start]
	var targets: Array = []
	for i in mini(hatches.size(), Quest.SEA):
		targets.append(door_pos(hatches[i], i) + Vector2i(0, 2))
	targets.append_array(ruins)
	targets.append(pad + Vector2i(0, 4))
	for c in stations:
		targets.append(c + Vector2i(0, 1))
	if planet == 0:
		targets.append(sea.shore)
	targets.append_array(quest.targets)
	targets.append_array(parts)
	targets.append_array(fuels)
	targets.sort_custom(func(p1, p2): return p1.distance_squared_to(start) < p2.distance_squared_to(start))
	# пара тропинок в никуда: заросшие ответвления для естественности
	var stray: Array = []
	for i in 8:
		var sp := Vector2i(rng.randi_range(20, W - 21), rng.randi_range(20, H - 21))
		if not _is_bad(g.at(sp.x, sp.y)) and g.at(sp.x, sp.y) != Defs.T.SHALLOW:
			stray.append(sp)
	targets.append_array(stray)
	for tgt in targets:
		var best: Vector2i = net_pts[0]
		var bd := 1 << 30
		for q in net_pts:
			var dd: int = q.distance_squared_to(tgt)
			if dd < bd:
				bd = dd
				best = q
		var path := a.get_id_path(best, tgt)
		if path.is_empty():
			continue
		if stray.has(tgt) and _path_wet(g, path):
			continue
		bridges = _cross_water(g, path, bridges)
		for i in path.size():
			var c: Vector2i = path[i]
			_widen(g, c, rng)
			_carve(g, c, rng, n_wa.get_noise_2d(c.x * 2.0 + 500.0, c.y * 2.0))
			a.set_point_weight_scale(c, 1.0)
			if i % 5 == 0 and _dry(g.at(c.x, c.y)):
				net_pts.append(c)
		net_pts.append(tgt)
		var mid: int = path.size() / 2
		if path.size() > 30 and rng.randf() < 0.5:
			loot.append(path[mid])

	# 6. Россыпь гальки у скал
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var tt := g.t[y * W + x]
			if tt == Defs.T.GRASS or tt == Defs.T.GRASS2:
				if g.at(x + 1, y) == Defs.T.ROCK or g.at(x - 1, y) == Defs.T.ROCK or g.at(x, y + 1) == Defs.T.ROCK or g.at(x, y - 1) == Defs.T.ROCK:
					if rng.randf() < 0.45:
						g.t[y * W + x] = Defs.T.PEBBLES

	_raise_cliffs(g)
	_place_crystals(g, rng, planet)
	_sure(g, start, [[parts, Loot.PARTS_TOP], [fuels, Loot.FUEL_MAP]], rng)
	return {"grid": g, "spawn": spawn, "crash": Vector2(crash) + Vector2(0.5, 0.5), "hatches": hatches, "loot": loot, "ruins": ruins, "bridges": bridges, "pad": pad, "stations": stations, "parts": parts, "fuels": fuels, "planet": planet, "quest": quest, "sea": Quest.SEA}


## Сумма флагов в окне 3x3 вокруг каждой клетки (быстро, двумя проходами)
static func _box3(m: PackedByteArray) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(W * H)
	for y in H:
		var r := y * W
		for x in range(1, W - 1):
			h[r + x] = m[r + x - 1] + m[r + x] + m[r + x + 1]
	var o := PackedByteArray()
	o.resize(W * H)
	for i in range(W, W * (H - 1)):
		o[i] = h[i - W] + h[i] + h[i + W]
	return o


## Скалы: округлые массивы без узких щелей. Где не пройдёт отряд, там сплошной камень.
static func _shape_rocks(g: Grid) -> void:
	var n := W * H
	var m := PackedByteArray()
	m.resize(n)
	for i in n:
		m[i] = 1 if g.t[i] == Defs.T.ROCK else 0
	for k in 2:
		var b := _box3(m)
		for i in range(W, n - W):
			m[i] = 1 if b[i] >= 5 else 0
	# мелкие осколки убираем
	var seen := PackedByteArray()
	seen.resize(n)
	for i in n:
		if m[i] == 0 or seen[i] == 1:
			continue
		var comp := PackedInt32Array([i])
		seen[i] = 1
		var head := 0
		while head < comp.size():
			var c := comp[head]
			head += 1
			for o in [1, -1, W, -W]:
				var q: int = c + o
				if q >= 0 and q < n and m[q] == 1 and seen[q] == 0:
					seen[q] = 1
					comp.append(q)
		if comp.size() < 14:
			for c in comp:
				m[c] = 0
	# щели уже трёх клеток закрываем камнем
	var core := PackedByteArray()
	core.resize(n)
	var b1 := _box3(m)
	for i in n:
		core[i] = 1 if b1[i] == 0 else 0
	var keep := _box3(core)
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var i := y * W + x
			var t := g.t[i]
			var water: bool = t == Defs.T.WATER or t == Defs.T.DEEP or t == Defs.T.SHALLOW or t == Defs.T.ICE
			if m[i] == 1 or (keep[i] == 0 and b1[i] > 0 and not water):
				if not water:
					g.t[i] = Defs.T.ROCK
			elif t == Defs.T.ROCK:
				g.t[i] = Defs.T.PEBBLES if (x * 7 + y * 13) % 5 < 2 else Defs.T.HILL


## Лес: стволы стоят не ближе двух клеток, между ними трава и кусты — можно бегать
static func _thin_woods(g: Grid, rng: RandomNumberGenerator) -> void:
	var T := Defs.T
	for y in range(2, H - 2):
		for x in range(2, W - 2):
			var i := y * W + x
			var t := g.t[i]
			if t != T.TREE and t != T.PINE and t != T.BOULDER:
				continue
			var ok := rng.randf() < 0.62
			for o in [-1, -W, -W - 1, -W + 1, -2, -2 * W]:
				var q := g.t[i + o]
				if q == T.TREE or q == T.PINE or q == T.BOULDER or q == T.ROCK:
					ok = false
			for o in [1, W]:
				if g.t[i + o] == T.ROCK:
					ok = false
			if not ok:
				var v := rng.randf()
				g.t[i] = T.PEBBLES if t == T.BOULDER else (T.TALLGRASS if v < 0.42 else (T.BUSH if v < 0.60 else T.GRASS))


## Вокруг тропы расчищаем проход: скалы на две клетки, деревья на одну
static func _widen(g: Grid, c: Vector2i, rng: RandomNumberGenerator) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := g.at(c.x + dx, c.y + dy)
			var near := absi(dx) <= 1 and absi(dy) <= 1
			if t == Defs.T.ROCK or ((t == Defs.T.TREE or t == Defs.T.PINE or t == Defs.T.BOULDER) and near):
				if c.x + dx > 3 and c.y + dy > 3 and c.x + dx < W - 4 and c.y + dy < H - 4:
					g.put(c.x + dx, c.y + dy, Defs.T.PEBBLES if rng.randf() < 0.5 else Defs.T.HILL)


## Переделка рельефа под планету
static func _replanet(g: Grid, planet: int, rng: RandomNumberGenerator) -> void:
	var T := Defs.T
	for i in g.t.size():
		var t := g.t[i]
		match planet:
			1:
				# лёд сковал реки и берега озёр, полыньи остались только на глубине
				if t == T.WATER or t == T.SHALLOW:
					g.t[i] = T.ICE
				elif t == T.SAND or t == T.FLOWERS:
					g.t[i] = T.GRASS if rng.randf() < 0.8 else T.PEBBLES
				elif t == T.TREE and rng.randf() < 0.6:
					g.t[i] = T.PINE
			2:
				# вода здесь — лава, растительность выжжена
				if t == T.TREE or t == T.PINE:
					g.t[i] = t if rng.randf() < 0.45 else (T.BURNT if rng.randf() < 0.6 else T.PEBBLES)
				elif t == T.FLOWERS or t == T.TALLGRASS or t == T.SAND:
					g.t[i] = T.BURNT
				elif t == T.BUSH:
					g.t[i] = T.BOULDER if rng.randf() < 0.4 else T.PEBBLES
			3:
				if t == T.TALLGRASS and rng.randf() < 0.16:
					g.t[i] = T.BUSH
				elif t == T.BOULDER and rng.randf() < 0.4:
					g.t[i] = T.TREE
			4:
				# стеклянные равнины: леса редкие, зато из земли торчат стеклянные иглы
				if t == T.TREE or t == T.PINE:
					g.t[i] = t if rng.randf() < 0.42 else (T.PEBBLES if rng.randf() < 0.3 else T.GRASS2)
				elif t == T.TALLGRASS or t == T.FLOWERS or t == T.SAND:
					g.t[i] = T.GRASS2
				elif t == T.BUSH and rng.randf() < 0.5:
					g.t[i] = T.BOULDER
			5:
				# море ушло: остались лужи, песок и коралловые леса
				if t == T.WATER:
					g.t[i] = T.SHALLOW
				elif t == T.SHALLOW or (t == T.GRASS and rng.randf() < 0.05):
					g.t[i] = T.SAND
				elif t == T.PINE and rng.randf() < 0.5:
					g.t[i] = T.TREE
				elif t == T.TALLGRASS and rng.randf() < 0.14:
					g.t[i] = T.BUSH
			6:
				# живая ткань: кости вместо скал-одиночек, трава — ворсинки
				if t == T.BOULDER and rng.randf() < 0.5:
					g.t[i] = T.PINE
				elif t == T.TREE and rng.randf() < 0.35:
					g.t[i] = T.TALLGRASS
				elif t == T.SAND:
					g.t[i] = T.MOSS


const HOUSE := Vector2i(17, 12)     # размер здания над бункером


static var houses := false      # карта из версии 1.4: там над каждым бункером здание

## Вход в бункер: 0 — здание с лифтом, 1 — круглая яма с лестницей, 2 — люк в бетонном колпаке, 3 — пролом с тросом
static func entry_kind(idx: int) -> int:
	return 0 if houses or idx >= Quest.SEA else [0, 1, 2, 3, 0, 1, 3, 0, 2, 1][idx % 10]


## Смещение лифта от середины здания: лифт стоит в одной из задних комнат
static func lift_dx(idx: int) -> int:
	return [-4, 0, 4][(idx * 3 + idx / 4) % 3]


## Смещение входной двери от середины здания
static func door_dx(idx: int) -> int:
	return [0, -4, 4][(idx * 5 + idx / 3) % 3]


static func house_rect(h: Vector2i, idx: int) -> Rect2i:
	if idx == Quest.SEA:
		return Rect2i(h.x - 5, h.y - 3, 11, 8)
	if entry_kind(idx) > 0:
		return Rect2i(h.x - 6, h.y - 5, 13, 11)
	return Rect2i(h.x - lift_dx(idx) - 8, h.y - 3, HOUSE.x, HOUSE.y)


## Клетка порога
static func door_pos(h: Vector2i, idx: int) -> Vector2i:
	if idx == Quest.SEA:
		return h + Vector2i(0, 2)
	if entry_kind(idx) > 0:
		return h + Vector2i(0, 4)
	return Vector2i(h.x - lift_dx(idx) + door_dx(idx), h.y + 8)


## Здание над бункером: холл у входа, за ним две-три комнаты, в одной из них лифт
static func _place_house(g: Grid, p: Vector2i, idx: int, rng: RandomNumberGenerator) -> void:
	var T := Defs.T
	if entry_kind(idx) > 0:
		_place_mouth(g, p, idx, rng)
		return
	var r := house_rect(p, idx)
	var o := Vector2i(p.x - lift_dx(idx), p.y)      # середина здания на уровне лифта
	_clearing(g, r.get_center(), 11, T.PEBBLES, rng)
	for y in range(r.position.y - 1, r.end.y + 2):
		for x in range(r.position.x - 1, r.end.x + 1):
			if not r.has_point(Vector2i(x, y)):
				g.put(x, y, T.PEBBLES if rng.randf() < 0.6 else T.GRASS)
	for attempt in 12:
		_house_try(g, p, o, idx, rng, attempt < 11)
		if _house_ok(g, p, idx):
			return


## Вход под открытым небом: дыра с лестницей, вокруг остатки лагеря
static func _place_mouth(g: Grid, p: Vector2i, idx: int, rng: RandomNumberGenerator) -> void:
	var T := Defs.T
	var r := house_rect(p, idx)
	var theme := BunkerGen.theme_of(idx)
	_clearing(g, r.get_center(), 8, T.PEBBLES, rng)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.put(x, y, T.PEBBLES if rng.randf() < 0.8 else T.RUIN_FLOOR)
	for dy in range(-3, 0):
		for dx in range(-2, 3):
			g.put(p.x + dx, p.y + dy, T.BASE)
	for dx in range(-1, 2):
		g.put(p.x + dx, p.y, T.RUIN_FLOOR)
	g.put(p.x, p.y, T.HATCH)
	var side := 1 if rng.randf() < 0.5 else -1
	g.put(p.x + side * 5, p.y - 1, [T.CRATE, T.CRATE_MED, T.CRATE_GUN, T.CRATE_ENG][theme])
	var junk: Array = [[T.BARREL, T.SHELF], [T.SERVER, T.TABLE], [T.BED, T.TABLE], [T.BARREL, T.BARREL]][theme]
	for q in [Vector2i(-side * 5, -2), Vector2i(-side * 5, 1), Vector2i(side * 5, 2), Vector2i(-side * 4, 4)]:
		if rng.randf() < 0.75:
			g.put(p.x + q.x, p.y + q.y, junk[rng.randi() % 2])
	for q in [Vector2i(-6, -5), Vector2i(-5, -5), Vector2i(-6, -4), Vector2i(6, -5), Vector2i(6, -4), Vector2i(6, 5), Vector2i(-6, 5)]:
		if rng.randf() < 0.6:
			g.put(p.x + q.x, p.y + q.y, T.RUIN_WALL)


static func _house_try(g: Grid, p: Vector2i, o: Vector2i, idx: int, rng: RandomNumberGenerator, full: bool) -> void:
	var T := Defs.T
	var theme := BunkerGen.theme_of(idx)
	var lx := lift_dx(idx)
	# перегородки между задними комнатами и проходы из холла
	var walls: Array = [-4, 4] if lx == 0 else [0]
	var gaps: Array = [-1, 0, 1, -6, -5, 5, 6] if lx == 0 else [lx - 1, lx, lx + 1, -lx, -lx + 1]
	for dy in range(-3, 9):
		for dx in range(-8, 9):
			var k := mini(8 - absi(dx) + dy + 3, 8 - absi(dx) + 8 - dy)
			if k < 2:
				g.put(o.x + dx, o.y + dy, T.PEBBLES)
				continue
			var t: int = T.HFLOOR
			if dy == -3 or (k == 2 and dy < 0):
				t = T.HWALL
			elif dy == 8 or absi(dx) == 8 or k == 2:
				t = T.HWALL_L
			elif dy == 3 and not dx in gaps:
				t = T.HWALL_L
			elif dy < 3 and dx in walls and not (dy == 1 and idx % 2 == 0):
				t = T.HWALL_L
			g.put(o.x + dx, o.y + dy, t)
	var door := door_dx(idx)
	for dx in range(-1, 2):
		g.put(o.x + door + dx, o.y + 8, T.HFLOOR)
		g.put(o.x + door + dx, o.y + 9, T.RUIN_FLOOR)
	# шахта лифта: площадка 3x2, вокруг механизмы
	for dy in range(-2, 1):
		for dx in range(-2, 3):
			g.put(p.x + dx, p.y + dy, T.BASE if dy == -2 or absi(dx) == 2 else T.LIFTF)
	g.put(p.x, p.y, T.HATCH)
	var put := func(dx: int, dy: int, t: int, chance := 1.0) -> bool:
		var c := o + Vector2i(dx, dy)
		if g.at(c.x, c.y) != T.HFLOOR or rng.randf() > chance:
			return false
		# проходы и дорожка от двери свободны
		if (dy >= 6 and absi(dx - door) <= 1) or (absi(dx + o.x - p.x) <= 1 and dy > 0 and dy < 4):
			return false
		if (dy == 2 or dy == 4) and dx in gaps:
			return false
		g.put(c.x, c.y, t)
		return true
	# комнаты без лифта: у каждой своё назначение
	var sides: Array = [[-7, -5], [5, 7]] if lx == 0 else ([[1, 7]] if lx < 0 else [[-7, -1]])
	var crate_t: int = [T.CRATE, T.CRATE_MED, T.CRATE_GUN, T.CRATE_ENG][theme]
	var crated := false
	for s in sides:
		var mid: int = (s[0] + s[1]) / 2
		if not crated:
			crated = put.call(mid if s[1] - s[0] > 3 else (s[0] if mid < 0 else s[1]), 0, crate_t)
		if not full:
			continue
		for dx in range(s[0], s[1] + 1):
			match theme:
				0:
					if (dx - s[0]) % 2 == 0:
						put.call(dx, -2, T.SHELF)
						put.call(dx, 1, T.SHELF, 0.6)
				1:
					if (dx - s[0]) % 3 == 0:
						put.call(dx, -2, T.SERVER)
						put.call(dx, 1, T.TABLE, 0.8)
				2:
					if (dx - s[0]) % 3 == 0:
						put.call(dx, -2, T.BED)
						put.call(dx, 0, T.BED)
						put.call(dx, 2, T.BED, 0.6)
				3:
					if (dx - s[0]) % 3 == 0:
						put.call(dx, -2, T.SHELF, 0.7)
						put.call(dx, 1, T.BARREL, 0.5)
	if not crated:
		for dx in [-7, 7, -6, 6, -5, 5]:
			if not crated:
				crated = put.call(dx, 5, crate_t)
	if full:
		# у лифта — стеллаж механика, в холле — пост, стол, лавки
		for dx in [lx - 3, lx + 3]:
			put.call(dx, 2, [T.BARREL, T.SERVER, T.SHELF, T.BARREL][theme], 0.8)
		for q in [[-7, 5], [7, 5], [-6, 7], [6, 7], [-3, 5], [3, 5]]:
			put.call(q[0], q[1], [[T.SHELF, T.BARREL, T.SHELF], [T.TABLE, T.SERVER, T.TABLE], [T.TABLE, T.SHELF, T.BED], [T.BARREL, T.SHELF, T.TABLE]][theme][rng.randi() % 3], 0.72)
	if theme == 3:
		for k in 34:
			var c := o + Vector2i(rng.randi_range(-7, 7), rng.randi_range(-2, 7))
			if g.at(c.x, c.y) == T.HFLOOR:
				g.put(c.x, c.y, T.SLIME)


## От порога можно дойти до лифта, а до ящика — вплотную
static func _house_ok(g: Grid, p: Vector2i, idx: int) -> bool:
	var r := house_rect(p, idx)
	var start := door_pos(p, idx)
	var seen := {start: true}
	var q: Array = [start]
	var crate := false
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or not r.has_point(n):
				continue
			if Loot.is_crate(g.at(n.x, n.y)):
				crate = true
			if g.walkable(n.x, n.y):
				seen[n] = true
				q.append(n)
	return crate and seen.has(p)


static func _place_pad(g: Grid, crash: Vector2i, rng: RandomNumberGenerator, taken: Array) -> Vector2i:
	var best := Vector2i(W / 2, 40)
	var bb := 1 << 30
	for k in 400:
		var p := Vector2i(rng.randi_range(30, W - 31), rng.randi_range(30, H - 31))
		var d := p.distance_to(crash)
		if d < 95.0 or d > 178.0 or _overlaps(taken, Rect2i(p - Vector2i(9, 7), Vector2i(19, 15))):
			continue
		var bad := _bad_count(g, Rect2i(p - Vector2i(9, 7), Vector2i(19, 15)))
		if bad < bb:
			bb = bad
			best = p
			if bad == 0:
				break
	taken.append(Rect2i(best - Vector2i(10, 8), Vector2i(21, 17)))
	_clearing(g, best + Vector2i(0, 2), 12, Defs.T.PEBBLES, rng)
	_clearing(g, best, 8, Defs.T.BURNT, rng)
	for dy in range(-4, 5):
		for dx in range(-6, 7):
			g.put(best.x + dx, best.y + dy, Defs.T.PAD)
	for c in [Vector2i(-6, -4), Vector2i(6, -4), Vector2i(-6, 4), Vector2i(6, 4)]:
		g.put(best.x + c.x, best.y + c.y, Defs.T.RUIN_WALL)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			g.put(best.x + dx, best.y + dy, Defs.T.ROCKET)
	return best


static func _clearing(g: Grid, c: Vector2i, r: int, t: int, rng: RandomNumberGenerator) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := float(dx * dx + dy * dy) / (r * r + 0.8)
			if q <= 1.0 and (q < 0.55 or rng.randf() < 0.7):
				g.put(c.x + dx, c.y + dy, t)


## Обломки ракеты вокруг детали
static func _debris(g: Grid, c: Vector2i, rng: RandomNumberGenerator) -> void:
	_clearing(g, c, 4, Defs.T.BURNT, rng)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.5
		if i != 1:
			g.put(c.x + roundi(cos(a) * 3.3), c.y + roundi(sin(a) * 2.8), Defs.T.WRECK)


## n мест подальше друг от друга и от avoid
static func _spots(g: Grid, n: int, gap: float, avoid: Array, rng: RandomNumberGenerator, taken: Array) -> Array:
	var out: Array = []
	var tries := 0
	while out.size() < n and tries < 4000:
		tries += 1
		var need := gap * (1.0 - tries / 5000.0)
		var p := Vector2i(rng.randi_range(18, W - 19), rng.randi_range(18, H - 19))
		if _overlaps(taken, Rect2i(p - Vector2i(3, 3), Vector2i(7, 7))) or _bad_count(g, Rect2i(p - Vector2i(2, 2), Vector2i(5, 5))) > 2:
			continue
		var ok := true
		for q in out:
			if p.distance_to(q) < need:
				ok = false
		for q in avoid:
			if p.distance_to(q) < minf(need, 33.0):
				ok = false
		if ok:
			out.append(p)
			taken.append(Rect2i(p - Vector2i(4, 4), Vector2i(9, 9)))
	return out


## Запасных деталей и канистр нет, поэтому каждая обязана лежать там, куда можно дойти.
## lists: [[места, сколько нужно], ...]; недоступные и недостающие получают новое место
static func _sure(g: Grid, start: Vector2i, lists: Array, rng: RandomNumberGenerator) -> void:
	var ok := g.reach(start)
	var all: Array = []
	for q in lists:
		for i in range(q[0].size() - 1, -1, -1):
			if ok[q[0][i].y * W + q[0][i].x] == 0:
				q[0].remove_at(i)
		all.append_array(q[0])
	for q in lists:
		var tries := 0
		while q[0].size() < q[1] and tries < 20000:
			tries += 1
			var p := Vector2i(rng.randi_range(18, W - 19), rng.randi_range(18, H - 19))
			if ok[p.y * W + p.x] == 0 or not _dry(g.at(p.x, p.y)) or p.distance_to(start) < 36.0:
				continue
			if all.any(func(c): return p.distance_to(c) < 40.0 - tries / 500.0):
				continue
			q[0].append(p)
			all.append(p)


## Середина крупных скал поднимается вторым ярусом
static func _raise_cliffs(g: Grid) -> void:
	var src := g.t.duplicate()
	for y in range(3, H - 3):
		for x in range(3, W - 3):
			if src[y * W + x] != Defs.T.ROCK:
				continue
			var inner := true
			for o in [[-2, 0], [2, 0], [0, -3], [0, 2], [-1, -2], [1, -2], [-1, 1], [1, 1]]:
				if src[(y + o[1]) * W + x + o[0]] != Defs.T.ROCK:
					inner = false
					break
			if inner:
				g.t[y * W + x] = Defs.T.CLIFF


## Кристаллы у подножия скал: светятся, при разрушении дают энергию
static func _place_crystals(g: Grid, rng: RandomNumberGenerator, planet := 0) -> void:
	var n := 0
	for k in 10000:
		if n >= (190 if planet == 4 else 110):
			return
		var x := rng.randi_range(6, W - 7)
		var y := rng.randi_range(6, H - 7)
		var t := g.at(x, y)
		if t != Defs.T.PEBBLES and t != Defs.T.HILL and t != Defs.T.MOSS and t != Defs.T.BOULDER:
			continue
		if g.at(x, y - 1) == Defs.T.ROCK or g.at(x - 1, y) == Defs.T.ROCK or g.at(x + 1, y) == Defs.T.ROCK:
			var near_path := false
			for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				if g.at(x + o[0], y + o[1]) == Defs.T.PATH:
					near_path = true
			if not near_path:
				g.put(x, y, Defs.T.CRYSTAL)
				n += 1


static func _land(m: float, d: float, e: float, fl: float, rng: RandomNumberGenerator) -> int:
	var f := m + d * 0.35
	if f > 0.30:
		var r := rng.randf()
		if r < 0.08:
			return Defs.T.BUSH
		if r < 0.13:
			return Defs.T.TALLGRASS
		return Defs.T.PINE if (e > 0.58 or m > 0.45) else Defs.T.TREE
	if f > 0.20:
		var r2 := rng.randf()
		if r2 < 0.35:
			return Defs.T.TREE if e < 0.55 else Defs.T.PINE
		if r2 < 0.60:
			return Defs.T.BUSH
		return Defs.T.TALLGRASS
	if rng.randf() < 0.012:
		return Defs.T.TREE
	if rng.randf() < 0.004:
		return Defs.T.BOULDER
	if fl > 0.42 and rng.randf() < 0.6:
		return Defs.T.FLOWERS
	if d > 0.28:
		return Defs.T.TALLGRASS
	if rng.randf() < 0.01:
		return Defs.T.BUSH
	return Defs.T.GRASS2 if m > -0.05 else Defs.T.GRASS


static func _is_bad(t: int) -> bool:
	return t == Defs.T.WATER or t == Defs.T.DEEP or t == Defs.T.ROCK or t == Defs.T.CLIFF or t == Defs.T.HATCH or t == Defs.T.RUIN_WALL or t == Defs.T.WRECK or t == Defs.T.HWALL or t == Defs.T.HWALL_L or t == Defs.T.HFLOOR


static func _bad_count(g: Grid, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not g.inb(x, y) or _is_bad(g.at(x, y)):
				n += 1
	return n


static func _overlaps(list: Array, r: Rect2i) -> bool:
	for o in list:
		if o.intersects(r):
			return true
	return false


static func _find_open(g: Grid, center: Vector2i, rng: RandomNumberGenerator, hw: int, hh: int) -> Vector2i:
	var best := center
	var best_bad := 1 << 30
	for rad in range(0, 90, 3):
		for i in 14:
			var p := center + Vector2i(rng.randi_range(-rad, rad), rng.randi_range(-rad, rad))
			var bad := _bad_count(g, Rect2i(p - Vector2i(hw, hh), Vector2i(hw * 2 + 1, hh * 2 + 1)))
			if bad <= 4:
				return p
			if bad < best_bad:
				best_bad = bad
				best = p
	return best


static func _place_crash(g: Grid, c: Vector2i, rng: RandomNumberGenerator) -> void:
	# выжженная поляна
	for dy in range(-10, 11):
		for dx in range(-14, 15):
			var q := pow(dx / 14.0, 2) + pow(dy / 10.0, 2)
			if q > 1.0:
				continue
			var x := c.x + dx
			var y := c.y + dy
			var t := g.at(x, y)
			if t == Defs.T.WATER or t == Defs.T.DEEP or t == Defs.T.ROCK:
				continue
			if q < 0.35:
				g.put(x, y, Defs.T.BURNT if rng.randf() < 0.8 else Defs.T.PEBBLES)
			elif q < 0.7:
				g.put(x, y, Defs.T.BURNT if rng.randf() < 0.5 else Defs.T.GRASS)
			else:
				g.put(x, y, Defs.T.TALLGRASS if rng.randf() < 0.3 else Defs.T.GRASS)
	# борозда от падения
	var ang := rng.randf() * TAU
	var dir := Vector2(cos(ang), sin(ang))
	for k in range(7, 34):
		var p := Vector2(c) - dir * k
		for side in range(-1, 2):
			var pp := p + Vector2(-dir.y, dir.x) * side
			var x := int(pp.x)
			var y := int(pp.y)
			var t := g.at(x, y)
			if t == Defs.T.WATER or t == Defs.T.DEEP or t == Defs.T.ROCK or t == Defs.T.CLIFF or t == Defs.T.HATCH:
				continue
			g.put(x, y, Defs.T.BURNT if side == 0 or rng.randf() < 0.6 else Defs.T.PEBBLES)
		if rng.randf() < 0.15:
			g.put(int(p.x + rng.randf_range(-2, 2)), int(p.y + rng.randf_range(-2, 2)), Defs.T.WRECK)
	# корпус корабля
	for dy in range(-3, 4):
		for dx in range(-7, 8):
			var q := pow(dx / 6.5, 2) + pow(dy / 2.6, 2)
			if q <= 1.0:
				var t := Defs.T.WRECK if q > 0.5 else Defs.T.WRECK_FLOOR
				if t == Defs.T.WRECK and rng.randf() < 0.12:
					t = Defs.T.WRECK_FLOOR
				g.put(c.x + dx, c.y + dy, t)
	g.put(c.x, c.y + 2, Defs.T.WRECK_FLOOR)
	g.put(c.x - 1, c.y + 2, Defs.T.WRECK_FLOOR)
	g.put(c.x, c.y + 3, Defs.T.BURNT)
	g.put(c.x - 1, c.y + 3, Defs.T.BURNT)
	# обломки вокруг
	for i in 10:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, 12.0)
		g.put(c.x + int(cos(a) * r * 1.3), c.y + int(sin(a) * r), Defs.T.WRECK)


static func _place_ruin(g: Grid, r: Rect2i, rng: RandomNumberGenerator, loot: Array) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var border := x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1
			if border:
				g.put(x, y, Defs.T.RUIN_WALL if rng.randf() < 0.68 else Defs.T.RUIN_FLOOR)
			else:
				var v := rng.randf()
				g.put(x, y, Defs.T.RUIN_FLOOR if v < 0.7 else (Defs.T.MOSS if v < 0.9 else Defs.T.TALLGRASS))
	var door := Vector2i(r.position.x + r.size.x / 2, r.end.y - 1)
	g.put(door.x, door.y, Defs.T.RUIN_FLOOR)
	g.put(door.x, door.y + 1, Defs.T.RUIN_FLOOR)
	if r.size.x > 8 and rng.randf() < 0.6:
		var ix := r.position.x + r.size.x / 2
		for y in range(r.position.y + 1, r.end.y - 2):
			if rng.randf() < 0.7:
				g.put(ix, y, Defs.T.RUIN_WALL)
	for i in rng.randi_range(1, 2):
		var lp := Vector2i(rng.randi_range(r.position.x + 1, r.end.x - 2), rng.randi_range(r.position.y + 1, r.end.y - 2))
		if g.walkable(lp.x, lp.y):
			loot.append(lp)


static func _dry(t: int) -> bool:
	return t != Defs.T.WATER and t != Defs.T.DEEP and t != Defs.T.SHALLOW and t != Defs.T.BRIDGE


static func _path_wet(g: Grid, path: Array) -> bool:
	for c in path:
		var t := g.at(c.x, c.y)
		if t == Defs.T.WATER or t == Defs.T.DEEP:
			return true
	return false


## Переправы: первые MAX_BRIDGES коротких — мосты, остальные — мелкие броды. Возвращает число мостов.
static func _cross_water(g: Grid, path: Array, bridges: int) -> int:
	var i := 0
	while i < path.size():
		var t := g.at(path[i].x, path[i].y)
		if _dry(t) or t == Defs.T.BRIDGE:
			i += 1
			continue
		var j := i
		while j < path.size() and not _dry(g.at(path[j].x, path[j].y)) and g.at(path[j].x, path[j].y) != Defs.T.BRIDGE:
			j += 1
		var bridge := bridges < MAX_BRIDGES and j - i <= MAX_BRIDGE_LEN and j - i >= 2
		if not bridge and j - i < 2:
			# узкий ручей просто переходим вброд
			for k in range(i, j):
				g.put(path[k].x, path[k].y, Defs.T.SHALLOW)
			i = j
			continue
		if bridge:
			bridges += 1
		for k in range(i, j):
			var c: Vector2i = path[k]
			if bridge:
				g.put(c.x, c.y, Defs.T.BRIDGE)
				# второй ряд досок поперёк хода
				var d: Vector2i = path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
				var o := Vector2i(0, 1) if absi(d.x) >= absi(d.y) else Vector2i(1, 0)
				if not _dry(g.at(c.x + o.x, c.y + o.y)):
					g.put(c.x + o.x, c.y + o.y, Defs.T.BRIDGE)
			else:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var n := g.at(c.x + dx, c.y + dy)
						if n == Defs.T.WATER or n == Defs.T.DEEP:
							g.put(c.x + dx, c.y + dy, Defs.T.SHALLOW)
		i = j
	return bridges


static func _soft(t: int) -> bool:
	return t <= Defs.T.BUSH or t == Defs.T.MOSS or t == Defs.T.BURNT or t == Defs.T.SAND or t == Defs.T.HILL or t == Defs.T.PEBBLES


## wide > 0 — тропа шире, wide < 0 — местами заросла
static func _carve(g: Grid, c: Vector2i, rng: RandomNumberGenerator, wide: float) -> void:
	var t := g.at(c.x, c.y)
	match t:
		Defs.T.WATER, Defs.T.DEEP:
			g.put(c.x, c.y, Defs.T.SHALLOW)
		Defs.T.ICE, Defs.T.PAD, Defs.T.SHALLOW, Defs.T.HATCH, Defs.T.RUIN_FLOOR, Defs.T.WRECK_FLOOR, Defs.T.BRIDGE:
			pass
		_:
			if wide < -0.1 and rng.randf() < 0.35:
				g.put(c.x, c.y, Defs.T.GRASS if rng.randf() < 0.6 else Defs.T.PEBBLES)
			else:
				g.put(c.x, c.y, Defs.T.PATH)
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if rng.randf() < 0.12 + maxf(0.0, wide) * 1.1 and _soft(g.at(c.x + o.x, c.y + o.y)):
					g.put(c.x + o.x, c.y + o.y, Defs.T.PATH if rng.randf() < 0.85 else Defs.T.PEBBLES)


static func bunker(seed_: int, idx: int, planet := 0) -> Dictionary:
	return BunkerGen.generate(seed_, idx, planet)


static func tile_color(t: int) -> Color:
	var td: Array = Defs.TILES[t]
	var bg: Color = td[2]
	return bg.lerp(td[1], 0.55)


static func image_of(g: Grid) -> Image:
	var img := Image.create_empty(g.w, g.h, false, Image.FORMAT_RGB8)
	for y in g.h:
		for x in g.w:
			img.set_pixel(x, y, tile_color(g.t[y * g.w + x]))
	return img


# ------------------------------------------------------------------ места заданий

## Залив у края карты с причалом и платформой: спуск на подводную базу
static func _place_sea(g: Grid, rng: RandomNumberGenerator, wob: FastNoiseLite) -> Dictionary:
	var T := Defs.T
	var side := rng.randi() % 4
	var rx := 21.0
	var ry := 16.0
	var along := rng.randf_range(0.25, 0.75)
	var c := Vector2i([26, W - 27, int(W * along), int(W * along)][side], [int(H * along), int(H * along), 22, H - 23][side])
	for y in range(maxi(1, c.y - 21), mini(H - 1, c.y + 22)):
		for x in range(maxi(1, c.x - 26), mini(W - 1, c.x + 27)):
			var d := Vector2((x - c.x) / rx, (y - c.y) / ry).length() + wob.get_noise_2d(x, y) * 0.16
			var t := g.at(x, y)
			if d < 0.74:
				g.put(x, y, T.DEEP)
			elif d < 0.88:
				g.put(x, y, T.WATER)
			elif d < 0.97 and t != T.DEEP and t != T.WATER:
				g.put(x, y, T.SHALLOW)
			elif d < 1.10 and t != T.DEEP and t != T.WATER and t != T.SHALLOW:
				g.put(x, y, T.SAND)
	for dy in range(-3, 5):
		for dx in range(-5, 6):
			if absi(dx) + absi(dy) < 8:
				g.put(c.x + dx, c.y + dy, T.LIFTF)
	for dy in range(-2, 1):
		for dx in range(-2, 3):
			g.put(c.x + dx, c.y + dy, T.BASE if dy == -2 or absi(dx) == 2 else T.LIFTF)
	g.put(c.x, c.y, T.HATCH)
	g.put(c.x - 4, c.y + 2, T.BARREL)
	g.put(c.x + 4, c.y + 2, T.CRATE_ENG)
	g.put(c.x + 4, c.y - 1, T.SERVER)
	# причал к берегу, в сторону середины карты
	var dir: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][side]
	var p := c + Vector2i(0, 1) if dir.y == 0 else c
	var sh := Vector2i(dir.y, dir.x)
	var land := 0
	for k in 40:
		p += dir
		if maxi(absi(p.x - c.x) - 5, maxi(p.y - c.y - 4, c.y - 3 - p.y)) <= 0:
			continue
		var t := g.at(p.x, p.y)
		if t != T.DEEP and t != T.WATER and t != T.SHALLOW:
			land += 1
			if land > 2 and k > 14:
				break
		for w in range(-1, 2):
			var q := p + sh * w
			g.put(q.x, q.y, T.BRIDGE if land == 0 else T.SAND)
	return {"hatch": c, "shore": p, "rect": Rect2i(c - Vector2i(27, 23), Vector2i(55, 47))}


static func _place_quest(g: Grid, planet: int, rng: RandomNumberGenerator, taken: Array, spots: Array) -> Dictionary:
	var T := Defs.T
	match planet:
		0:
			var tw := _spots(g, 3, 120.0, spots, rng, taken)
			for c in tw:
				_clearing(g, c, 4, T.PEBBLES, rng)
				_clearing(g, c, 2, T.PAD, rng)
				g.put(c.x, c.y, T.TOWER_OFF)
			return {"towers": tw, "targets": tw.map(func(c): return c + Vector2i(0, 2))}
		1:
			var c := _big_spot(g, Vector2i(23, 19), rng, taken)
			for dy in range(-9, 10):
				for dx in range(-11, 12):
					var d := Vector2(dx / 11.0, dy / 9.0).length() + rng.randf() * 0.10
					if d < 1.0:
						g.put(c.x + dx, c.y + dy, T.ICE)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					g.put(c.x + dx, c.y + dy, T.DRILL)
			var rods := _spots(g, 3, 90.0, [c], rng, taken)
			for r in rods:
				_clearing(g, r, 2, T.BURNT, rng)
			return {"drill": c, "rods": rods, "targets": [c + Vector2i(0, 9)] + rods}
		2:
			return _place_temple(g, _big_spot(g, Vector2i(21, 17), rng, taken), rng)
		4:
			# три мачты вокруг катушки
			var c := _big_spot(g, Vector2i(23, 19), rng, taken)
			_clearing(g, c, 9, T.PEBBLES, rng)
			_core3(g, c)
			var tw: Array = [c + Vector2i(-7, 3), c + Vector2i(7, 3), c + Vector2i(0, -7)]
			for q in tw:
				_clearing(g, q, 1, T.PAD, rng)
				g.put(q.x, q.y, T.TOWER_OFF)
			return {"choir": c, "towers": tw, "targets": [c + Vector2i(0, 6)]}
		5:
			var c := _big_spot(g, Vector2i(19, 17), rng, taken)
			_clearing(g, c, 8, T.SAND, rng)
			_core3(g, c)
			var pearls := _spots(g, 3, 90.0, [c], rng, taken)
			for q in pearls:
				_clearing(g, q, 2, T.SAND, rng)
			return {"choir": c, "drill": c, "rods": pearls, "targets": [c + Vector2i(0, 7)] + pearls}
		6:
			var c := _big_spot(g, Vector2i(23, 19), rng, taken)
			_clearing(g, c, 9, T.MOSS, rng)
			_core3(g, c)
			var gl := _spots(g, 3, 95.0, [c], rng, taken)
			for q in gl:
				_clearing(g, q, 4, T.MOSS, rng)
			return {"choir": c, "glands": gl, "targets": [c + Vector2i(0, 7)] + gl.map(func(q): return q + Vector2i(0, 3))}
	var c := _big_spot(g, Vector2i(19, 17), rng, taken)
	_clearing(g, c, 8, T.MOSS, rng)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			g.put(c.x + dx, c.y + dy, T.MOTHER)
	var sh: Array = [c + Vector2i(-5, -2), c + Vector2i(5, -2), c + Vector2i(5, 4), c + Vector2i(-5, 4)]
	for q in sh:
		g.put(q.x, q.y, T.SHROOM)
	return {"choir": c, "shrooms": sh, "targets": [c + Vector2i(0, 7)]}


## Постройка 3×3 посреди поляны
static func _core3(g: Grid, c: Vector2i) -> void:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			g.put(c.x + dx, c.y + dy, Defs.T.MOTHER)


## Ровное место под большую постройку, не у самого корабля
static func _big_spot(g: Grid, sz: Vector2i, rng: RandomNumberGenerator, taken: Array) -> Vector2i:
	var best := Vector2i(W / 2, H / 2)
	var bb := 1 << 30
	for i in 2500:
		var c := Vector2i(rng.randi_range(26, W - 27), rng.randi_range(26, H - 27))
		var r := Rect2i(c - sz / 2, sz)
		if _overlaps(taken, r) or c.distance_to(Vector2i(W / 2, H / 2)) < 64:
			continue
		var bad := _bad_count(g, r)
		if bad < bb:
			bb = bad
			best = c
			if bad == 0:
				break
	taken.append(Rect2i(best - sz / 2, sz).grow(1))
	return best


## Зеркальный храм. Зеркала ставим случайно и оставляем только решаемую расстановку
static func _place_temple(g: Grid, c: Vector2i, rng: RandomNumberGenerator) -> Dictionary:
	var T := Defs.T
	_clearing(g, c, 11, T.PEBBLES, rng)
	for dy in range(-5, 6):
		for dx in range(-8, 9):
			var edge := absi(dx) == 8 or absi(dy) == 5
			g.put(c.x + dx, c.y + dy, T.RUIN_WALL if edge else T.RUIN_FLOOR)
	for dy in range(5, 8):
		for dx in range(-1, 2):
			g.put(c.x + dx, c.y + dy, T.RUIN_FLOOR)
	var cells: Array = []
	for x in [-5, -2, 2, 5]:
		for y in [-3, 0, 3]:
			cells.append(c + Vector2i(x, y))
	# из нескольких расстановок берём ту, где до каждого замка надо повернуть побольше зеркал
	var res := {}
	var top := -1
	for attempt in 60:
		if attempt >= 8 and top >= 0:
			break
		for i in range(cells.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = cells[i]
			cells[i] = cells[j]
			cells[j] = tmp
		var mir: Array = cells.slice(0, 8)
		var ends := {}
		for m in 256:
			var pts := Quest.trace(g, c, mir, _bits(m))
			var e: Vector2i = pts[-1] - c
			var side := absi(e.x) == 8
			if side == (absi(e.y) == 5) or absi(e.x) > 8 or absi(e.y) > 5 or (e.y == 5 and absi(e.x) <= 2) or e == Vector2i(-8, 3):
				continue
			if not ends.has(e):
				ends[e] = []
			ends[e].append(m)
		var good: Array = ends.keys()
		for i in good.size():
			for j in range(i + 1, good.size()):
				var dij := _turns(ends[good[i]], ends[good[j]])
				for k in range(j + 1, good.size()):
					var far := mini(dij, mini(_turns(ends[good[i]], ends[good[k]]), _turns(ends[good[j]], ends[good[k]])))
					if far <= top / 10:
						continue
					var all: Array = ends[good[i]] + ends[good[j]] + ends[good[k]]
					var start := 0
					var sd := 0
					for m in 256:
						var d := _turns([m], all)
						if d > sd:
							sd = d
							start = m
					if far * 10 + sd > top and sd >= 2:
						top = far * 10 + sd
						res = {"temple": c, "mirrors": mir, "ori": _bits(start), "locks": [c + good[i], c + good[j], c + good[k]], "targets": [c + Vector2i(0, 8)]}
	for q in res.mirrors:
		g.put(q.x, q.y, T.MIRROR)
	for q in res.locks:
		g.put(q.x, q.y, T.LOCK)
	g.put(c.x - 8, c.y + 3, T.EMITTER)
	g.put(c.x, c.y - 1, T.ALTAR)
	return res


static func _bits(m: int) -> PackedByteArray:
	var o := PackedByteArray()
	for i in 8:
		o.append((m >> i) & 1)
	return o


## Наименьшее число поворотов между двумя наборами расстановок
static func _turns(a: Array, b: Array) -> int:
	var best := 99
	for x in a:
		for y in b:
			var v: int = x ^ y
			var n := 0
			while v:
				v &= v - 1
				n += 1
			best = mini(best, n)
	return best


# ------------------------------------------------------------------ карта по сети

## Карту считает хост и рассылает готовой: телефон и компьютер по-разному округляют дроби,
## и посчитанные порознь карты могли бы разойтись.
static func pack(w: Dictionary, bs: Array) -> Dictionary:
	var all := []
	for d in [w] + bs:
		var c: Dictionary = d.duplicate()
		c.grid = [d.grid.w, d.grid.h, d.grid.t]
		all.append(c)
	var raw := var_to_bytes(all)
	return {"n": raw.size(), "z": raw.compress(FileAccess.COMPRESSION_ZSTD)}


const MAP_MAX := 16 << 20      # больше распаковывать не станем: защита от «бомбы»


## Присланная карта похожа на настоящую? (размеры, номера клеток, все нужные поля)
static func packed_ok(m) -> bool:
	if not (m is Dictionary and m.get("n") is int and m.get("z") is PackedByteArray) or m.n <= 0 or m.n > MAP_MAX:
		return false
	var all = bytes_to_var(m.z.decompress(m.n, FileAccess.COMPRESSION_ZSTD))
	if not (all is Array) or all.is_empty() or all.size() > 64:
		return false
	for i in all.size():
		var d = all[i]
		if not (d is Dictionary) or not (d.get("grid") is Array) or d.grid.size() != 3:
			return false
		var q: Array = d.grid
		if not (q[0] is int and q[1] is int and q[2] is PackedByteArray) or q[0] < 8 or q[1] < 8 or q[0] > 512 or q[1] > 512 or q[2].size() != q[0] * q[1]:
			return false
		if i > 0 and (not _forge_ok(d.get("forge", {}), q[0], q[1]) or not _obj_ok(d.get("obj", []), q[0], q[1])):
			return false
		if not (_world_ok(d, q[0], q[1]) if i == 0 else _bunker_ok(d, q[0], q[1])):
			return false
		for t in q[2]:
			if t >= Defs.TILES.size():
				return false
	return all[0].get("hatches") is Array and all[0].hatches.size() == all.size() - 1 and all[0].grid[0] == all[0].grid[1] and (all[0].grid[0] == W or all[0].grid[0] == OLD)


static func _cell_ok(c, w: int, h: int) -> bool:
	return c is Vector2i and Rect2i(0, 0, w, h).has_point(c)


static func _cells_ok(a, w: int, h: int) -> bool:
	return a is Array and a.size() <= 4000 and a.all(func(c): return _cell_ok(c, w, h))


## Поля, по которым гость рисует карту: по чужому номеру темы или планеты он полез бы мимо таблиц
static func _world_ok(d: Dictionary, w: int, h: int) -> bool:
	if not (d.get("sea", 8) is int) or d.get("sea", 8) < 0 or d.get("sea", 8) > 64 or not _cells_ok(d.get("hatches"), w, h) or not _cell_ok(d.get("pad"), w, h):
		return false
	for k in ["spawn", "crash"]:
		if not (d.get(k) is Vector2) or not d[k].is_finite():
			return false
	var q = d.get("quest", {})
	if not (q is Dictionary):
		return false
	for k in ["drill", "choir", "temple"]:
		if q.has(k) and not _cell_ok(q[k], w, h):
			return false
	for k in ["mirrors", "shrooms", "towers", "rods", "glands", "locks"]:
		if q.has(k) and not _cells_ok(q[k], w, h):
			return false
	return true


static func _bunker_ok(d: Dictionary, w: int, h: int) -> bool:
	if not (d.get("theme") is int) or d.theme < 0 or d.theme > 5 or not (d.get("planet", 0) is int) or d.get("planet", 0) < 0 or d.get("planet", 0) >= Defs.PLANETS.size():
		return false
	return _cell_ok(d.get("ladder"), w, h) and _cell_ok(d.get("gen"), w, h) and _cells_ok(d.get("crates"), w, h) and _cells_ok(d.get("valves", []), w, h)


static func _obj_ok(a, w: int, h: int) -> bool:
	if not (a is Array) or a.size() > 200:
		return false
	for o in a:
		if not (o is Dictionary and o.get("k") is int and o.get("c") is Vector2i) or o.k < 0 or o.k >= Gear.KINDS or not Rect2i(0, 0, w, h).has_point(o.c):
			return false
		if not (o.get("v", 0) is int and o.get("to", 0) is int and (o.get("w", 1.0) is float) and (o.get("a", 0.0) is float) and o.get("m", -1) is int):
			return false
	return true


static func _forge_ok(f, w: int, h: int) -> bool:
	if not (f is Dictionary):
		return false
	for k in ["at", "wire", "lava", "cool"]:
		if not f.is_empty() and (not (f.get(k) is Vector2i) or not Rect2i(0, 0, w, h).has_point(f[k])):
			return false
	return true


## Возвращает [карта, бункер, бункер, ...]
static func unpack(m: Dictionary) -> Array:
	var all: Array = bytes_to_var(m.z.decompress(int(m.n), FileAccess.COMPRESSION_ZSTD))
	for d in all:
		var g := Grid.new(0, 0)
		g.w = d.grid[0]
		g.h = d.grid[1]
		g.t = d.grid[2]
		d.grid = g
	return all
