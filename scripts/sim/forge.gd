class_name Forge
extends RefCounted
## Комната апгрейдов: горн в бункере. Кладёшь пушку, засыпаешь ресурсы, а потом бегаешь от стены к стене:
## подключить провод, открыть лаву, залить охлаждение. Всё на кнопке E, без окон. Считает хост.

enum { IDLE, LOADED, WORK, DONE }          # что с горном
enum { WIRE, LAVA, COOL }                  # дела
const PLACE := ["wire", "lava", "cool"]
const TIME := [6.0, 4.6, 4.6]              # сколько секунд на дело
const HOLD := 0.7                          # сколько держать E у вентиля и насоса
const CORE_KEEP := 0.25                     # с таким шансом ядро босса не тратится
const FILL := 0.8                          # сколько засыпать ресурсы
const LIVES := 3                           # на третьем промахе всё срывается
const N := 15                              # чисел в снимке на один горн
const COL := [Color(1.0, 0.85, 0.30), Color(1.0, 0.45, 0.12), Color(0.35, 0.80, 1.0)]
const DO := ["Тяни провод!", "Открой лаву!", "Охлаждай!"]

var sim: Sim
var list: Array = []


func setup(s: Sim) -> void:
	sim = s
	for i in sim.bunkers.size():
		if not sim.bunkers[i].get("forge", {}).is_empty():
			list.append(_fresh(i + 1))


func _fresh(zone: int) -> Dictionary:
	return {"zone": zone, "st": IDLE, "gun": [], "by": 0, "scrap": 0, "core": 0, "steps": [], "i": 0, "left": 0.0, "miss": 0, "carry": 0, "hold": 0.0, "fill": 0.0, "on": 0, "armed": false}


static func mid(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


## Горн шириной в три клетки, остальное в одну
static func near(b: Dictionary, what: String, pos: Vector2) -> bool:
	var d: Vector2 = pos - mid(b.forge[what])
	return absf(d.x) < (2.4 if what == "at" else 1.7) and absf(d.y) < 1.9


func _msg(t: String, c := "ffaa55", pid := 0) -> void:
	sim._msg(t, c, pid)


func _ev(q: Dictionary, what: String, k: String) -> void:
	var p := mid(sim.bunkers[q.zone - 1].forge[what])
	sim._ev({"type": "forge", "s": k, "x": p.x, "y": p.y, "z": q.zone})


# ------------------------------------------------------------------ кнопка E

func use(p: Dictionary, sure := false) -> bool:
	for q in list:
		if q.zone != p.zone:
			continue
		var b: Dictionary = sim.bunkers[q.zone - 1]
		var here := near(b, "at", p.pos)
		match q.st:
			IDLE:
				if here and (sure or not _loot_near(p)):
					_put(p, q)
					return true
			LOADED:
				return here
			WORK:
				var k: int = q.steps[q.i]
				if k == WIRE:
					if q.carry == p.id and here:
						_step_done(q)
						return true
					if q.carry == 0 and near(b, "wire", p.pos):
						q.carry = p.id
						_ev(q, "wire", "take")
						return true
				return here or PLACE.any(func(w): return near(b, w, p.pos))
			DONE:
				if here:
					_give(q, p)
					return true
	return false


## Рядом лежит вещь, которую берут на E: она важнее горна
func _loot_near(p: Dictionary) -> bool:
	for it in sim.items:
		var w := Defs.item_weapon(it.k)
		if it.zone == p.zone and it.pos.distance_to(p.pos) < 1.5 and (Sim.is_mod(it.k) or (w >= 0 and not Bag.owns(p, w))):
			return true
	return false


func _put(p: Dictionary, q: Dictionary) -> void:
	if not sim._powered(q.zone):
		_msg("Горн обесточен. Сначала запусти генератор.", "ffaa55", p.id)
		return
	var c = Bag.cell(p, p.cur)
	if c == null:
		_msg("В руках нет оружия", "ffaa55", p.id)
		return
	var lv := Defs.up_lv(c[2])
	if lv >= Defs.UP_MAX:
		_msg("Это оружие улучшено до предела", "ffaa55", p.id)
		return
	Bag.put(p, p.cur, null)
	Bag.fix(p)
	q.merge(_fresh(q.zone), true)
	q.st = LOADED
	q.gun = [c[0], 1, c[2]]
	q.by = p.id
	q.scrap = Defs.up_need(lv, sim.rk(p, "master"))
	q.core = 1 if lv >= 3 else 0
	_ev(q, "at", "put")


## Вернуть пушку: в свободный слот тому, кто взял, иначе на пол у горна
func _give(q: Dictionary, p) -> void:
	var gun: Array = q.gun
	var zone: int = q.zone
	q.merge(_fresh(zone), true)
	if gun.is_empty():
		return
	if p != null and not Bag.owns(p, Defs.item_weapon(gun[0])):
		for i in [p.cur, 0, 1, 2]:
			if p.slots[i] < 0:
				Bag.put(p, i, gun)
				p.cur = i
				Bag.fix(p)
				sim._ev({"type": "loot", "pid": p.id, "k": gun[0], "a": 1})
				return
	sim._drop([gun[0], 0, gun[2]], mid(sim.bunkers[zone - 1].forge.at) + Vector2(0, 1.6), zone, -1.0)


func _start(q: Dictionary, p: Dictionary) -> void:
	p.scrap -= q.scrap
	if q.core > 0:
		Bag.take(p, Defs.CORE)
	q.st = WORK
	q.steps = plan(Defs.up_lv(q.gun[2]), sim.rng)
	q.i = 0
	q.left = _time(q)
	_msg("Горн запущен! Делай, что он просит, и не дай ему перегреться.", "ffe066")
	_ev(q, "at", "go")


## Дела по порядку: сначала три обязательных, на высоких уровнях ещё одно-два вразнобой
static func plan(lv: int, rng: RandomNumberGenerator) -> Array:
	var out := [WIRE, LAVA, COOL]
	for i in lv / 2:
		out.append((out[-1] + rng.randi_range(1, 2)) % 3)
	return out


func _time(q: Dictionary) -> float:
	return TIME[q.steps[q.i]] - 0.25 * Defs.up_lv(q.gun[2])


func _step_done(q: Dictionary) -> void:
	var k: int = q.steps[q.i]
	q.on |= 1 << k
	q.carry = 0
	q.hold = 0.0
	q.i += 1
	_ev(q, "at" if k == WIRE else PLACE[k], ["plug", "lava", "cool"][k])
	if q.i < q.steps.size():
		# повторное дело: провод снова выбило, лава остыла
		q.on &= ~(1 << q.steps[q.i])
		q.left = _time(q)
		return
	q.st = DONE
	if q.core > 0 and sim.rng.randf() < CORE_KEEP:
		var at := mid(sim.bunkers[q.zone - 1].forge.at)
		sim._drop([Defs.CORE, 1], at + Vector2(1.2, 1.6), q.zone, -1.0)
		_msg("Повезло: ядро босса уцелело, оно лежит у горна!", "ff7df0")
	q.gun[2] = Defs.up_code(Defs.up_lv(q.gun[2]) + 1, Defs.up_mod(q.gun[2]))
	_msg("Готово! %s: уровень %d. Забери из горна." % [Defs.ITEM_NAMES[q.gun[0]], Defs.up_lv(q.gun[2])], "aaff66")
	_ev(q, "at", "done")


func _fail(q: Dictionary) -> void:
	var at := mid(sim.bunkers[q.zone - 1].forge.at)
	sim._ev({"type": "boom", "x": at.x, "y": at.y, "z": q.zone, "r": 1.6})
	_msg("Горн перегрелся! Оружие цело, половина лома сгорела.", "ff7755")
	sim._drop([7, maxi(1, q.scrap / 2)], at + Vector2(-1.2, 1.6), q.zone, -1.0)
	if q.core > 0:
		sim._drop([Defs.CORE, 1], at + Vector2(1.2, 1.6), q.zone, -1.0)
	_give(q, sim.players.get(q.by))


# ------------------------------------------------------------------ цикл

func _here(p, q: Dictionary) -> bool:
	return p != null and p.state == 0 and p.zone == q.zone and p.lift <= 0.0


func update(dt: float) -> void:
	for q in list:
		if q.st == LOADED:
			_load(q, dt)
		elif q.st == WORK:
			_work(q, dt)


func _load(q: Dictionary, dt: float) -> void:
	var b: Dictionary = sim.bunkers[q.zone - 1]
	var o = sim.players.get(q.by)
	if not _here(o, q) or o.pos.distance_to(mid(b.forge.at)) > 4.5:
		_give(q, o)          # отошёл — оружие снова у него
		return
	var who = null
	var held := false
	for p in sim.players.values():
		if _here(p, q) and p.inp.use and near(b, "at", p.pos):
			held = true
			if p.scrap >= q.scrap and Bag.count(p, Defs.CORE) >= q.core:
				who = p
	if not held:
		q.armed = true       # кнопку, которой клали оружие, сначала надо отпустить
	if who == null or not q.armed:
		q.fill = maxf(0.0, q.fill - dt * 2.0)
		return
	q.fill += dt / FILL
	if q.fill >= 1.0:
		_start(q, who)


func _work(q: Dictionary, dt: float) -> void:
	var b: Dictionary = sim.bunkers[q.zone - 1]
	var k: int = q.steps[q.i]
	if k == WIRE:
		if q.carry != 0 and not _here(sim.players.get(q.carry), q):
			q.carry = 0
	else:
		var by := false
		for p in sim.players.values():
			by = by or (_here(p, q) and p.inp.use and near(b, PLACE[k], p.pos))
		q.hold = q.hold + dt / HOLD if by else maxf(0.0, q.hold - dt)
		if q.hold >= 1.0:
			_step_done(q)
			return
	q.left -= dt
	if q.left > 0.0:
		return
	q.miss += 1
	q.carry = 0
	q.hold = 0.0
	if q.miss >= LIVES:
		_fail(q)
		return
	q.left = _time(q)
	sim._txt(mid(b.forge.at), q.zone, "ПЕРЕГРЕВ %d из %d" % [q.miss, LIVES], "ff7755")
	_ev(q, "at", "miss")


## Улетаем с планеты: всё, что лежит в горнах, возвращается хозяевам
func empty_all() -> void:
	for q in list:
		if q.st == IDLE:
			continue
		var p = sim.players.get(q.by)
		if p == null:
			for a in sim.away.values():
				if a.id == q.by:
					p = a
		if p != null:
			if q.st == WORK:
				p.scrap = mini(200, p.scrap + q.scrap)
				if q.core > 0:
					Bag.stow(p, Defs.CORE, 1)
			if not p.slots.has(-1) and not Bag.owns(p, Defs.item_weapon(q.gun[0])):
				# руки заняты: меняем на самое слабое, если пушка из горна лучше
				var low := 0
				for i in Defs.SLOTS:
					if Defs.up_lv(int(p.up.get(p.slots[i], 0))) < Defs.up_lv(int(p.up.get(p.slots[low], 0))):
						low = i
				if Defs.up_lv(int(p.up.get(p.slots[low], 0))) < Defs.up_lv(q.gun[2]):
					Bag.put(p, low, null)
		_give(q, p)


func renamed(old: int, now: int) -> void:
	for q in list:
		if q.by == old:
			q.by = now


## [зона, что с горном, оружие, улучшение, лом, ядра, дело, время 0..1, сделано, всего, промахи, кто несёт провод, удержание, что подключено, засыпано]
func snap() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for q in list:
		var w: bool = q.st == WORK
		o.append_array([q.zone, q.st, Defs.item_weapon(q.gun[0]) if not q.gun.is_empty() else -1, q.gun[2] if not q.gun.is_empty() else 0, q.scrap, q.core,
			q.steps[q.i] if w else -1, q.left / _time(q) if w else 0.0, q.i, q.steps.size(), q.miss, q.carry, q.hold, q.on, q.fill])
	return o


# ------------------------------------------------------------------ для экрана

## Строка снимка для зоны или пусто
static func row(s: Dictionary, zone: int) -> PackedFloat32Array:
	var a: PackedFloat32Array = s.get("fg", PackedFloat32Array())
	for i in range(0, a.size(), N):
		if int(a[i]) == zone:
			return a.slice(i, i + N)
	return PackedFloat32Array()


static func hint(f: PackedFloat32Array, b: Dictionary, g: Grid, pos: Vector2, p: Array) -> String:
	var here := near(b, "at", pos)
	match int(f[1]):
		IDLE:
			if here:
				if g.at(b.gen.x, b.gen.y) != Defs.T.GEN_ON:
					return "Горн обесточен: запусти генератор"
				return "[E] Положить в горн: %s" % Defs.WEAPONS[int(p[Defs.P_W])].name
		LOADED:
			if here:
				if int(p[Defs.P_SCRAP]) < int(f[4]):
					return "Не хватает лома. Отойди, и оружие вернётся"
				if cores(p) < int(f[5]):
					return "Нужно ядро босса. Отойди, и оружие вернётся"
				return "[держи E] Засыпать ресурсы"
		WORK:
			var k := int(f[6])
			if k == WIRE:
				if int(f[11]) == int(p[Defs.P_ID]):
					return "[E] Подключить провод" if here else "Неси провод к горну"
				if int(f[11]) == 0 and near(b, "wire", pos):
					return "[E] Взять провод"
			elif near(b, PLACE[k], pos):
				return ["", "[держи E] Открыть лаву", "[держи E] Качать охлаждение"][k]
		DONE:
			if here:
				return "[E] Забрать оружие"
	return ""


static func cores(p: Array) -> int:
	var n := 0
	var b: PackedInt32Array = p[Defs.P_BAG]
	for i in range(0, b.size(), 3):
		if b[i] == Defs.CORE:
			n += b[i + 1]
	return n
