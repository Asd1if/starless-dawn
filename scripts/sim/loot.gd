class_name Loot
extends RefCounted
## Весь лут карты. Запас фиксированный: ящики не пополняются. Деталей и топлива ровно на одну
## ракету, патронов и лома — примерно с полуторным запасом. Запись — [вид предмета, количество].

const PARTS_MAP := Campaign.PARTS   # деталей на карте ровно столько, сколько нужно
const PARTS_TOP := 3                # из них на поверхности, остальные в хранилищах бункеров
const FUEL_MAP := Campaign.FUEL     # канистр тоже без лишних
const RICH := 1.1             # бункеров мало, зато в каждом больше патронов и лома

# Содержимое по видам ящиков; берётся по кругу, поэтому сумма по карте всегда одна и та же
const GUN := [[[0, 30], [1, 12]], [[0, 30], [3, 16]], [[1, 15], [2, 60]], [[0, 45]], [[3, 16], [1, 12]]]
const MED := [[[18, 1]], [[4, 1]], [[8, 1]]]
const ENG := [[[7, 8], [6, 40]], [[7, 11]], [[7, 6], [2, 60]]]
const SUP := [[[4, 1], [7, 3]], [[0, 30]], [[7, 6], [1, 6]], [[4, 1]]]
# на поверхности: у руин — получше, в поле — мелочь
const RUIN := [[9, 1], [10, 1], [0, 50], [13, 1], [4, 1], [12, 1], [1, 10], [11, 1], [8, 1], [7, 10], [18, 1], [3, 20], [5, 50], [2, 80], [19, 1], [28, 1], [23, 1], [31, 1], [7, 12], [21, 1]]
const FIELD := [[4, 1], [7, 5], [5, 40], [0, 25], [6, 40], [7, 4], [5, 40], [1, 6]]


static func is_crate(t: int) -> bool:
	return t == Defs.T.CRATE or (t >= Defs.T.CRATE_GUN and t <= Defs.T.CRATE_ENG)


static func table(t: int) -> Array:
	match t:
		Defs.T.CRATE_GUN: return GUN
		Defs.T.CRATE_MED: return MED
		Defs.T.CRATE_ENG: return ENG
	return SUP


## Содержимое всех ящиков карты: {Vector3i(x, y, зона): [[вид, количество], ...]}
static func stock(maps: Array, bunkers: Array, seed_: int) -> Dictionary:
	var out := {}
	var n := {}
	var add := func(c: Vector2i, zone: int) -> void:
		var t: int = maps[zone].at(c.x, c.y)
		var tb := table(t)
		n[t] = int(n.get(t, 0)) + 1
		out[Vector3i(c.x, c.y, zone)] = tb[n[t] % tb.size()].duplicate(true)
	var g: Grid = maps[0]
	for i in g.t.size():
		if is_crate(g.t[i]):
			add.call(Vector2i(i % g.w, i / g.w), 0)
	for bi in bunkers.size():
		var b: Dictionary = bunkers[bi]
		for c in b.crates:
			add.call(c, bi + 1)
		# хранилище: оружие с патронами, много лома, лекарства
		var w: int = 1 + (bi * 7 + seed_) % (Defs.WEAPONS.size() - 1)
		var v: Array = b.vault
		var am: int = maxi(0, Defs.AMMO_KEYS.find(Defs.WEAPONS[w].ammo))
		out[Vector3i(v[0].x, v[0].y, bi + 1)] = [[Defs.weapon_item(w), 1], [am, [80, 18, 110, 30][am]]]
		out[Vector3i(v[1].x, v[1].y, bi + 1)] = [[7, 14], [6, 80]]
		out[Vector3i(v[2].x, v[2].y, bi + 1)] = [[8, 1], [4, 2], [18, 1], [Defs.MOD0 + (bi + seed_) % 6, 1]]
		if b.cache.size() == 2:
			var k: Array = b.cache
			out[Vector3i(k[0].x, k[0].y, bi + 1)] = [[7, 8], [3, 16]]
			out[Vector3i(k[1].x, k[1].y, bi + 1)] = [[18, 1], [0, 40]]
	for q in out.values():
		for r in q:
			if r[0] <= 3 or r[0] == 6 or r[0] == 7:
				r[1] = ceili(r[1] * RICH)
	return out
