class_name Bag
extends RefCounted
## Что несёт игрок, работает у хоста. Ячейки: 0..2 — руки (p.slots), дальше карман (p.bag) для модулей, ядер и стимуляторов.
## Содержимое ячейки — [предмет, количество, улучшение] или null. Патроны, еда и лом лежат счётчиками.


static func stack_max(k: int) -> int:
	if k == 18:
		return 5
	return 1 if k > Defs.CORE else 9 if k == Defs.CORE else (3 if k >= Defs.MOD0 else 1)


static func cell(p: Dictionary, i: int):
	if i < 0:
		return null
	if i < Defs.SLOTS:
		var wi: int = p.slots[i]
		return null if wi < 0 else [Defs.weapon_item(wi), 1, int(p.up.get(wi, 0))]
	i -= Defs.SLOTS
	return p.bag[i] if i < p.bag.size() else null


static func put(p: Dictionary, i: int, v) -> void:
	if i < Defs.SLOTS:
		var old: int = p.slots[i]
		if old >= 0:
			p.up.erase(old)
		p.slots[i] = -1
		if v != null:
			var wi := Defs.item_weapon(v[0])
			p.slots[i] = wi
			p.up[wi] = v[2]
		return
	p.bag[i - Defs.SLOTS] = v


## После перекладывания в руках всегда что-то есть
static func fix(p: Dictionary) -> void:
	if p.slots[p.cur] < 0:
		for i in Defs.SLOTS:
			if p.slots[i] >= 0:
				p.cur = i
				break
	p.w = maxi(0, p.slots[p.cur])


static func hands(p: Dictionary) -> int:
	var n := 0
	for w in p.slots:
		n += 1 if w >= 0 else 0
	return n


static func find(p: Dictionary, k: int) -> int:
	for i in p.bag.size():
		if p.bag[i] != null and p.bag[i][0] == k:
			return i
	return -1


static func owns(p: Dictionary, wi: int) -> bool:
	return p.slots.has(wi)


## Положить в карман; сколько не влезло
static func stow(p: Dictionary, k: int, a: int, u := 0) -> int:
	var top := stack_max(k)
	if top > 1:
		for q in p.bag:
			if q != null and q[0] == k and q[1] < top:
				var t := mini(a, top - q[1])
				q[1] += t
				a -= t
	for i in p.bag.size():
		if a <= 0:
			break
		if p.bag[i] == null:
			var t := mini(a, top)
			p.bag[i] = [k, t, u]
			a -= t
	return a


## Забрать n штук из кармана
static func take(p: Dictionary, k: int, n := 1) -> bool:
	var have := 0
	for q in p.bag:
		if q != null and q[0] == k:
			have += q[1]
	if have < n:
		return false
	for i in p.bag.size():
		if n > 0 and p.bag[i] != null and p.bag[i][0] == k:
			var t := mini(n, p.bag[i][1])
			p.bag[i][1] -= t
			n -= t
			if p.bag[i][1] <= 0:
				p.bag[i] = null
	return true


static func count(p: Dictionary, k: int) -> int:
	var n := 0
	for q in p.bag:
		if q != null and q[0] == k:
			n += q[1]
	return n


# ------------------------------------------------------------------ действия игрока

## Бросить оружие, что в руках. Уровень и модуль остаются на нём
static func drop_gun(sim: Sim, p: Dictionary) -> void:
	if hands(p) < 2:
		sim._msg("Последнее оружие оставь себе", "ffaa55", p.id)
		return
	var c: Array = cell(p, p.cur)
	put(p, p.cur, null)
	fix(p)
	_toss(sim, p, c)


## Бросить n патронов к оружию в руках
static func drop_ammo(sim: Sim, p: Dictionary, n: int) -> void:
	var key: String = Defs.WEAPONS[p.w].ammo
	if key == "":
		sim._msg("Этому оружию патроны не нужны", "ffaa55", p.id)
		return
	n = mini(n, int(p.ammo[key]))
	if n <= 0:
		return
	p.ammo[key] -= n
	_toss(sim, p, [Defs.AMMO_KEYS.find(key), n, 0])


static func _toss(sim: Sim, p: Dictionary, c: Array) -> void:
	var d: Vector2 = p.inp.aim - p.pos
	var at: Vector2 = p.pos + (d.normalized() if d.length() > 0.01 else Vector2.DOWN) * 1.6
	if sim._blocked(p.zone, at, 0.2, false):
		at = p.pos
	# оружие кладём без патронов в придачу: иначе можно было бы плодить их, бросая и поднимая
	var it: Dictionary = sim._drop([c[0], 0 if Defs.item_weapon(c[0]) >= 0 else c[1], c[2]], at, p.zone, -1.0)
	it.no = p.id
	sim._ev({"type": "dust", "x": at.x, "y": at.y, "z": p.zone})


## Для снимка: по три числа на ячейку
static func bytes(p: Dictionary) -> PackedInt32Array:
	var o := PackedInt32Array()
	for c in p.bag:
		o.append_array([-1, 0, 0] if c == null else [c[0], c[1], c[2]])
	return o


static func ups(p: Dictionary) -> PackedByteArray:
	var o := PackedByteArray()
	for i in Defs.WEAPONS.size():
		o.append(p.up.get(i, 0))
	return o
