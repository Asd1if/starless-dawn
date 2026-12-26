class_name Sim
extends RefCounted
## Серверная симуляция. Работает только у хоста; клиенты получают снапшоты.

const FR := 40  # радиус поля путей вокруг игрока
const WALL_COST := 11   # во сколько шагов обхода монстры ценят одну стену
const DX4 := [1, -1, 0, 0]
const DY4 := [0, 0, 1, -1]

var mode := "coop"
var maps: Array = []
var world: Dictionary = {}
var bunkers: Array = []
var hatches: Array = []
var rng := RandomNumberGenerator.new()

var players := {}
var enemies: Array = []
var bullets: Array = []
var pools: Array = []        # лужи кислоты
var items: Array = []
var structs: Array = []
var struct_map := {}
var fires := {}
var events: Array = []
var changes := {}
var next_id := 1

var day := 1
var night := false
var phase_t := 0.0
var nights_survived := 0
var day_attack_t := 40.0
var raid_left := 0
var raid_total := 1
var raid_t := 0.0
var boss_spawned := false
var boss_next := -1     # кто придёт этой ночью
var boss_seen: Array = []   # кто уже приходил: повторяются, только когда придут все
var time := 0.0
var over := false
var winner := 0
var kills := 0
var bosses := 0
var _births: Array = []
var stock := {}        # что лежит в ящиках: Vector3i(x, y, зона) -> [[вид, количество], ...]
var lucky := {}        # ящики, где навык «Чутьё» уже сработал
var crystals := {}     # прочность повреждённых кристаллов
var zst := {}          # зона -> {"key": bool, "hp": {клетка: прочность}}
var flows := {}
var flow_t := 0.0
var fire_t := 0.0
var ehash := {}
var camp: Campaign
var day0 := 1           # день прибытия на планету
var hap: Happen
var forge: Forge
var gear: Gear
var ship: Ship          # есть только в перелётах между планетами
var hull := Ship.fresh(0)   # модули «Зари» и их уровни
var warns: Array = []   # места, куда вот-вот ударит босс
var paid_twin := -1     # разделившийся босс, за которого уже дали добычу
var late: Array = []    # кто ещё ждёт места за краем экрана: [зона, вид, сразу в бой, сила, откуда, срок]
var late_t := 0.0
var away := {}          # ключ -> игрок, у которого оборвалась связь


func setup(cfg: Dictionary, maps_: Array, world_: Dictionary, bunkers_: Array) -> void:
	mode = cfg.mode
	maps = maps_
	world = world_
	bunkers = bunkers_
	hatches = world.hatches
	var carry: Dictionary = cfg.get("carry", {})
	day = int(carry.get("day", 1))
	day0 = day
	nights_survived = int(carry.get("nights", 0))
	kills = int(carry.get("kills", 0))
	bosses = int(carry.get("bosses", 0))
	boss_seen = Array(carry.get("seen", []))
	hull = carry.get("hull", Ship.fresh(int(cfg.get("planet", 0)) if mode == "coop" else 0)).duplicate(true)
	hull.saves = Ship.power(hull, 6)
	if cfg.get("ship", false):
		ship = Ship.new()
	camp = Campaign.new()
	camp.sim = self
	camp.planet = int(cfg.get("planet", 0))
	rng.seed = int(cfg.seed) + 777
	var pids: Array = cfg.players.keys()
	pids.sort()
	var i := 0
	for id in pids:
		var info: Dictionary = cfg.players[id]
		var pos: Vector2 = world.spawn + Vector2((i % 2) * 1.6 - 0.8, (i / 2) * 1.2)
		if mode == "pvp" and pids.size() > 1 and i < hatches.size():
			pos = Vector2(WorldGen.door_pos(hatches[(i * 3) % Quest.SEA], (i * 3) % Quest.SEA)) + Vector2(0.5, 2.5)
		players[int(id)] = _new_player(int(id), info, pos)
		var old: Dictionary = carry.get("players", {}).get(int(id), {})
		for k in old:
			players[int(id)][k] = old[k]
		i += 1
	if is_solo() and carry.is_empty():
		for p in players.values():
			p.medkit = 1
	if ship == null:
		stock = Loot.stock(maps, bunkers, int(cfg.seed))
		_seed_loot()
	zst[0] = {"key": false, "hp": {}}
	for bi in bunkers.size():
		zst[bi + 1] = {"key": false, "hp": {}}
		if ship:
			continue
		if bunkers[bi].valves.is_empty():
			_drop([14, 1], bunkers[bi].key, bi + 1, -1.0)
		_populate_bunker(bi + 1, rng.randi_range(3, 5) + (4 if int(bunkers[bi].get("mood", 0)) == 1 else 0))
	camp.setup(self, int(cfg.get("planet", 0)))
	hap = Happen.new()
	hap.sim = self
	if ship == null:
		hap.setup(self)
	forge = Forge.new()
	forge.setup(self)
	gear = Gear.new()
	gear.setup(self)
	var gone: Dictionary = carry.get("away", {})
	for k in gone:
		away[k] = _new_player(0, {"name": gone[k].name, "color": gone[k].color, "helmet": gone[k].helmet, "look": gone[k].look}, world.spawn)
		away[k].merge(gone[k], true)
	if ship:
		ship.setup(self)
		return
	if mode == "coop":
		# запас с корабля: криоблок даёт аптечки, оранжерея — еду
		for p in players.values() + away.values():
			p.medkit += Ship.power(hull, 1)
			p.food += Ship.power(hull, 3)
		_msg("Найди 5 деталей ракеты, топливо и ракетную станцию.", "9fe8ff")
		_msg(["Приборы ловят обрывки сигнала. Включи три вышки связи.", "Вера: «Подо льдом что-то холоднее самого льда. Нам нужно это сердце».", "Вера: «Тот храм держит огонь в клетке. Без искры не взлетим».", "Вера: «Слышите? Грибы поют. Кажется, они знают дорогу домой».", "Вера: «Батареи пусты. Но тут каждая туча — розетка. Замани молнию в мачты».", "Вера: «На дне спит медуза-маяк. Её свет пробьёт любой туман. Разбуди её».", "Вера: «Планета держит ракету за корни. Выжги три железы и усыпи сердце»."][camp.planet], "ffe066")
	else:
		_msg("Останься последним выжившим!", "9fe8ff")


func _new_player(id: int, info: Dictionary, pos: Vector2) -> Dictionary:
	return {
		"id": id, "name": info.name, "color": int(info.color), "pos": pos, "zone": 0,
		"hp": 100.0, "maxhp": 100.0, "state": 0, "down_t": 0.0, "rev": 0.0,
		"o2": 100.0, "bat": 100.0, "maxbat": 100.0, "food": 2, "scrap": 12, "medkit": 0,
		"ammo": {"light": 0.0, "shells": 0.0, "fuel": 0.0, "cells": 0.0}, "slots": [0, -1, -1], "cur": 0, "w": 0,
		"fire_cd": 0.0, "dash_cd": 0.0, "dash_t": 0.0, "dash_dir": Vector2.RIGHT, "shield_t": 0.0,
		"drone": false, "dpos": pos, "dcd": 0.0, "flash": true,
		"xp": 0, "lvl": 1, "sp": 0, "sk": {"core": 1}, "kills": 0, "hurt": 0.0, "helmet": int(info.get("helmet", 0)), "look": int(info.get("look", 0)), "revs": 0, "trap_cd": 0.0, "leap": 0.0, "leap_to": pos, "fx": {}, "lift": 0.0, "lift_to": 0, "temp": 100.0, "shel": true, "shel_t": 0.0, "bag": [null, null, null, null, null, null, null, null, null, null, null, null], "up": {}, "spin": 0.0, "wind_day": -1, "zap_t": 0.0, "key": str(info.get("key", "")), "seq": 0, "seq_t": 0.0, "walk": 5.6, "vel": Vector2.ZERO, "rammed": [],
		"inp": {"mv": Vector2.ZERO, "aim": pos + Vector2.RIGHT, "fire": false, "use": false},
	}


## Что игрок увозит на следующую планету
func carry_over() -> Dictionary:
	forge.empty_all()
	var pl := {}
	var gone := {}
	for p in players.values() + away.values():
		var c := {}
		for k in ["maxhp", "maxbat", "food", "scrap", "medkit", "ammo", "slots", "cur", "w", "xp", "lvl", "sp", "sk", "kills", "revs", "bag", "up"]:
			c[k] = p[k]
		c["hp"] = p.maxhp
		c["bat"] = p.maxbat
		if players.has(p.id) and players[p.id] == p:
			pl[p.id] = c
		else:
			for k in ["name", "color", "helmet", "look", "key"]:
				c[k] = p[k]
			gone[p.key] = c
	return {"players": pl, "away": gone, "day": day, "nights": nights_survived, "kills": kills, "bosses": bosses, "seen": boss_seen, "hull": hull}


## Сложность: дни на этой планете плюс надбавка за саму планету
func threat() -> int:
	return day - day0 + 1 + camp.planet * 3 / 2


func is_solo() -> bool:
	return players.size() == 1 and mode == "coop"


func ammo_max(p: Dictionary, key: String) -> float:
	return Defs.AMMO_MAX[key] * (1.0 + 0.15 * rk(p, "belt"))


func rk(p: Dictionary, id: String) -> int:
	return p.sk.get(id, 0)


## Сколько раз приём улучшен: первое очко только открывает его
func up(p: Dictionary, id: String) -> int:
	return maxi(0, rk(p, id) - 1)


# ------------------------------------------------------------------ события

func _ev(d: Dictionary) -> void:
	events.append(d)


func _msg(text: String, col := "ffffff", pid := 0) -> void:
	_ev({"type": "msg", "text": text, "c": col, "pid": pid})


func _txt(pos: Vector2, zone: int, text: String, col := "ffffff") -> void:
	_ev({"type": "txt", "x": pos.x, "y": pos.y, "z": zone, "text": text, "c": col})


func _set_tile(zone: int, x: int, y: int, t: int) -> void:
	maps[zone].put(x, y, t)
	if not changes.has(zone):
		changes[zone] = PackedInt32Array()
	changes[zone].append_array(PackedInt32Array([x, y, t]))


static func _k(zone: int, x: int, y: int) -> int:
	return zone * 262144 + y * 512 + x


# ------------------------------------------------------------------ ввод

func set_input(id: int, d: Dictionary) -> void:
	if players.has(id):
		players[id].inp = d
		players[id].seq = int(d.get("seq", 0))
		players[id].seq_t = time


func remove_player(id: int) -> void:
	if not players.has(id):
		return
	var p: Dictionary = players[id]
	players.erase(id)
	flows.erase(id)
	if mode == "coop" and p.key != "" and not over:
		away[p.key] = p
		p.drone = false
		p.inp = {"mv": Vector2.ZERO, "aim": p.pos + Vector2.RIGHT, "fire": false, "use": false}
		_msg("У %s пропала связь. Место и вещи сохранены." % p.name, "ffaa55")
	else:
		_msg("%s отключился" % p.name, "aaaaaa")


## Игрок вернулся после обрыва: тот же человек, но номер соединения новый
func come_back(key: String, id: int, info: Dictionary) -> bool:
	if not away.has(key):
		return false
	var p: Dictionary = away[key]
	away.erase(key)
	var old: int = p.id
	p.id = id
	p.name = info.name
	p.color = info.color
	if p.lift > 0.0:
		p.lift = 0.0
	if p.get("aboard", false) and ship == null and camp.stage < Campaign.LAUNCH:
		# пока его не было, старт отменили
		camp.unboard(p)
	if _blocked(p.zone, p.pos, 0.3, false):
		p.pos = bunkers[p.zone - 1].entry if p.zone > 0 else world.spawn
	players[id] = p
	for s in structs:
		if s.owner == old:
			s.owner = id
	for q in hap.spots:
		if q.get("by", 0) == old and old != 0:
			q.by = id
	if old != 0:
		forge.renamed(old, id)
	p.shield_t = maxf(p.shield_t, 3.0)
	_msg("%s снова в игре!" % p.name, "aaff66")
	return true

func action(pid: int, a: String) -> void:
	var p = players.get(pid)
	if p == null or over:
		return
	if a.begins_with("hack:") and p.state == 0:
		_hack(p, a == "hack:ok")
		return
	if a.begins_with("skill:"):
		_buy(p, a.substr(6))
		return
	if a.begins_with("view:"):
		# половина экрана игрока в клетках: монстры появляются только за его краем
		p["eye"] = Vector2(clampi(int(a.get_slice(":", 1)), 12, 80), clampi(int(a.get_slice(":", 2)), 10, 50))
		return
	if a.begins_with("ping:"):
		_ping(p, a)
		return
	if p.state != 0 or p.lift > 0.0:
		return
	if p.get("aboard", false):
		# из ракеты можно только выйти
		if a == "interact":
			if ship:
				ship.unboard(p)
			elif camp.active() and camp.stage == Campaign.LAUNCH:
				camp.unboard(p)
		return
	if a.begins_with("tune:") or a.begins_with("radio:"):
		camp.quest.answer(p, a)
		return
	if a.begins_with("use:"):
		_use_at(p, a.split(":"))
		return
	if a.begins_with("ammo:"):
		Bag.drop_ammo(self, p, clampi(int(a.get_slice(":", 1)), 0, 9999))
		return
	if Defs.LOCKED.has(a) and rk(p, a) < 1:
		_msg("%s ещё не открыт: навык «%s»" % [Defs.LOCKED[a], Defs.SKILLS[Defs.skill_index(a)].name], "ffaa55", p.id)
		return
	var w := a.split(":")
	if ship and w[0] in ["bar", "tur", "camp", "raze"]:
		_msg("На корабле строят только модули", "ffaa55", p.id)
		return
	if w[0] in ["bar", "tur", "camp", "raze"]:
		# клетку выбирает игрок: метка у него на экране; без координат — по прицелу
		var c := aim_cell(p.pos, p.inp.aim, REACH)
		if w.size() == 3:
			c = Vector2i(int(w[1]), int(w[2]))
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(p.pos) > REACH + 1.5:
				return
		if w[0] == "raze":
			_raze(p, c, w.size() == 3)
		else:
			_build(p, ["bar", "tur", "camp"].find(w[0]), c)
		return
	match a:
		"dash":
			if p.dash_cd <= 0.0:
				var d: Vector2 = p.inp.mv
				if d.length() < 0.1:
					d = p.inp.aim - p.pos
				p.dash_dir = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
				p.dash_t = 0.16
				p.pull_t = 0.0
				p.tide_t = 2.0 if rk(p, "tide") > 0 else 0.0
				p.leap = 0.0
				if p.zone == 0:
					var far := leap_dist(maps[0], p.pos, p.dash_dir, 9.0 + rk(p, "dash"), camp.planet)
					if far > 0.0 and not _leap_hits_struct(p.pos, p.dash_dir, far):
						# перелёт через воду
						p.dash_t = far / 24.0
						p.leap = p.dash_t
						p.leap_to = p.pos + p.dash_dir * far
				p.dash_cd = _dash_cd(p)
				p.fx.erase("root")
				p.rammed = []
				_ev({"type": "dash", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
				if rk(p, "frost") > 0:
					_chill(p, 1.5 + rk(p, "frost"), 2.0)
		"shield":
			if p.shield_t <= 0.0:
				if p.bat < 25.0:
					_msg("Мало батареи для щита (нужно 25)", "ffaa55", p.id)
				else:
					p.bat -= 25.0
					p.shield_t = 2.5 + 0.7 * up(p, "shield")
					if rk(p, "spore") > 0:
						_chill(p, 5.0, p.shield_t + 1.5 * rk(p, "spore"))
					var push := 9.0 + 3.0 * up(p, "shield")
					for e in enemies:
						if e.zone == p.zone and e.pos.distance_to(p.pos) < 3.2 and not Defs.ENEMIES[e.type].get("boss", false):
							e.kb += (e.pos - p.pos).normalized() * push
					_ev({"type": "wave", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
		"interact":
			_interact(p)
		"eat":
			if p.food <= 0:
				_msg("Нет еды", "ffaa55", p.id)
			elif p.hp >= p.maxhp:
				_msg("Ты не ранен", "aaaaaa", p.id)
			else:
				p.food -= 1
				var heal := 35.0 * (1.0 + 0.25 * rk(p, "food"))
				p.hp = minf(p.maxhp, p.hp + heal)
				_txt(p.pos, p.zone, "+%d ♥" % int(heal), "ff7799")
		"drone":
			if p.drone:
				p.drone = false
			elif p.bat > 5.0:
				p.drone = true
				p.dpos = p.pos
			else:
				_msg("Батарея пуста — дрон не взлетит", "ffaa55", p.id)
		"flash":
			p.flash = not p.flash
		"gun":
			Bag.drop_gun(self, p)
		"stim":
			if Bag.take(p, 18):
				_stim(p)
			else:
				_msg("Нет стимуляторов", "ffaa55", p.id)
		"wn", "wp":
			var step := 1 if a == "wn" else -1
			for i in range(1, Defs.SLOTS):
				var si: int = posmod(p.cur + step * i, Defs.SLOTS)
				if p.slots[si] >= 0:
					_select(p, si)
					break
		_:
			if a.begins_with("w:"):
				_select(p, int(a.substr(2)))


func _select(p: Dictionary, slot: int) -> void:
	if slot >= 0 and slot < Defs.SLOTS and p.slots[slot] >= 0:
		p.cur = slot
		p.w = p.slots[slot]


## Метка на карте: "ping:вид:x:y", координаты в десятых долях клетки
func _ping(p: Dictionary, a: String) -> void:
	var q := a.split(":")
	if q.size() != 3 or mode != "coop":
		return
	var pos := Vector2(int(q[1]), int(q[2])) * 0.1
	pos = pos.clamp(Vector2.ZERO, Vector2(maps[p.zone].w, maps[p.zone].h))
	_ev({"type": "ping", "pid": 0, "by": p.id, "x": pos.x, "y": pos.y, "z": p.zone})


func _chill(p: Dictionary, r: float, sec: float) -> void:
	for e in enemies:
		if e.zone == p.zone and e.hp > 0.0 and e.pos.distance_to(p.pos) < r:
			e.cold = maxf(e.cold, sec)


func _stim(p: Dictionary) -> void:
	var b: Array = Defs.STATUS[4 + rng.randi() % 3]
	inflict(p, b[0], 22.0)
	_txt(p.pos, p.zone, "СТИМУЛЯТОР: %s" % b[1], "ff7df0")


func gain_xp(p: Dictionary, amt: float) -> void:
	p.xp += roundi(amt * (1.0 + 0.08 * rk(p, "wise")))
	while p.xp >= Defs.xp_need(p.lvl):
		p.xp -= Defs.xp_need(p.lvl)
		p.lvl += 1
		p.sp += 1
		_txt(p.pos, p.zone, "НОВЫЙ УРОВЕНЬ! [K]", "aaff66")
		if p.lvl == 2:
			_msg("Есть очко навыков — открой дерево навыков", "aaff66", p.id)


## Красный круг на земле, через sec секунд сюда ударит
func warn(pos: Vector2, zone: int, r: float, sec: float, dmg: float, inf: Array, sk := 1.0) -> void:
	warns.append({"pos": pos, "zone": zone, "r": r, "t": sec, "dmg": dmg, "inf": inf, "sk": sk})
	_ev({"type": "warn", "x": pos.x, "y": pos.y, "z": zone, "r": r, "l": sec})


func _warns(dt: float) -> void:
	var keep := []
	for w in warns:
		w.t -= dt
		if w.t > 0.0:
			keep.append(w)
			continue
		_ev({"type": "boom", "x": w.pos.x, "y": w.pos.y, "z": w.zone, "r": w.r * 0.8})
		for p in players.values():
			if p.zone == w.zone and p.state == 0 and p.pos.distance_to(w.pos) < w.r + 0.2 and p.dash_t <= 0.0:
				_hurt_player(p, w.dmg)
				if not w.inf.is_empty():
					inflict(p, w.inf[0], w.inf[1])
		if w.zone == 0 and w.pos.distance_to(camp.pad) < w.r + 1.5:
			camp.hurt_rocket(w.dmg)
		for s in structs:
			if s.zone == w.zone and s.pos.distance_to(w.pos) < w.r:
				_hurt_struct(s, w.dmg * w.get("sk", 1.0))
	warns = keep


## Меняет оружие в руках на лежащее рядом; старое остаётся на земле
func _swap_weapon(p: Dictionary, at := Vector2.INF) -> bool:
	for i in items.size():
		var it: Dictionary = items[i]
		var wi := _item_weapon(it.k)
		if at != Vector2.INF and it.pos.distance_to(at) > 0.3:
			continue
		if wi < 0 or it.zone != p.zone or Bag.owns(p, wi) or it.pos.distance_to(p.pos) > 1.5:
			continue
		var old = Bag.cell(p, p.cur)
		Bag.put(p, p.cur, [it.k, 1, it.get("u", 0)])
		Bag.fix(p)
		if it.amt > 0:
			_gain_ammo(p, wi)
		items.remove_at(i)
		if old != null:
			_drop([old[0], 0, old[2]], it.pos, p.zone, -1.0).no = p.id
		_txt(p.pos, p.zone, Defs.WEAPONS[wi].name, "ffffff")
		return true
	return false


static func is_mod(k: int) -> bool:
	return k >= Defs.MOD0 and k < Defs.CORE


## Модуль с земли сразу встаёт в оружие из рук, прежний остаётся на его месте
func _set_mod(p: Dictionary, at := Vector2.INF) -> bool:
	var best = null
	for it in items:
		if at != Vector2.INF and it.pos.distance_to(at) > 0.3:
			continue
		if is_mod(it.k) and it.zone == p.zone and it.pos.distance_to(p.pos) < 1.5 and (best == null or it.pos.distance_to(p.pos) < best.pos.distance_to(p.pos)):
			best = it
	var c = Bag.cell(p, p.cur)
	if best == null or c == null:
		return false
	var m: int = best.k - Defs.MOD0
	var was := Defs.up_mod(c[2])
	if was == m:
		_msg("Такой модуль уже стоит в этом оружии", "ffaa55", p.id)
		return true
	p.up[p.slots[p.cur]] = Defs.up_code(Defs.up_lv(c[2]), m)
	best.amt -= 1
	if best.amt <= 0:
		items.erase(best)
	if was >= 0:
		_drop([Defs.MOD0 + was, 1], best.pos, p.zone, -1.0)
	_txt(p.pos, p.zone, "%s: %s" % [Defs.ITEM_NAMES[c[0]], Defs.MODS[m].name.to_lower()], "aaff66")
	_ev({"type": "craft", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
	return true


static func _item_weapon(k: int) -> int:
	return Defs.item_weapon(k)


func _gain_ammo(p: Dictionary, wi: int, k := 1.0) -> void:
	var key: String = Defs.WEAPONS[wi].ammo
	if key != "":
		p.ammo[key] = minf(ammo_max(p, key), p.ammo[key] + Defs.WEAPON_BONUS[wi] * k)


## Куда долетит рывок через воду: расстояние до берега или 0, если воды нет либо не дотянуться
static func leap_dist(g: Grid, from: Vector2, dir: Vector2, maxd: float, planet: int) -> float:
	var wet := false
	var d := 0.25
	while d <= maxd:
		var q := from + dir * d
		var x := floori(q.x)
		var y := floori(q.y)
		var fl := g.flags(x, y)
		var water: bool = fl & Defs.F_WATER != 0 or (planet == 2 and g.at(x, y) == Defs.T.SHALLOW)
		if water:
			wet = true
		elif fl & Defs.F_SOLID:
			return 0.0
		elif wet:
			# берег: нужно место под ноги целиком
			var land := q + dir * 0.45
			var ok := true
			for o in [Vector2(-0.31, -0.31), Vector2(0.31, -0.31), Vector2(-0.31, 0.31), Vector2(0.31, 0.31)]:
				if not g.walkable(floori(land.x + o.x), floori(land.y + o.y)):
					ok = false
			if ok:
				return d + 0.45
		d += 0.25
	return 0.0


func _leap_hits_struct(from: Vector2, dir: Vector2, far: float) -> bool:
	var d := 0.0
	while d <= far:
		var q := from + dir * d
		if struct_map.has(_k(0, floori(q.x), floori(q.y))):
			return true
		d += 0.4
	return struct_map.has(_k(0, floori(from.x + dir.x * far), floori(from.y + dir.y * far)))


func _dash_cd(p: Dictionary) -> float:
	return 1.8 * (1.0 - 0.12 * rk(p, "dash"))


func _buy(p: Dictionary, id: String) -> void:
	var si := Defs.skill_index(id)
	if si < 0 or p.sp <= 0:
		return
	var s: Dictionary = Defs.SKILLS[si]
	var r := rk(p, id)
	if r >= s.max:
		return
	if Defs.skill_lack(s, func(q): return rk(p, q)) != "" or int(s.get("pl", 0)) > camp.planet:
		return
	p.sk[id] = r + 1
	p.sp -= 1
	if id == "hp":
		p.maxhp += 15.0
		p.hp += 15.0
	elif id == "bat":
		p.maxbat += 20.0
		p.bat += 20.0
	_txt(p.pos, p.zone, s.name + "!", "aaff66")
	if r == 0 and Defs.LOCKED.has(id):
		_msg("%s открыт!" % Defs.LOCKED[id], "aaff66", p.id)


func _interact(p: Dictionary) -> void:
	if camp.quest.use(p):
		return
	if hap.use(p) or forge.use(p) or _set_mod(p):
		return
	if _swap_weapon(p):
		return
	if gear.use(p):
		return
	if _use_lift(p):
		return
	var c := Vector2i(floori(p.pos.x), floori(p.pos.y))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _use_tile(p, c + Vector2i(dx, dy)):
				return


## Вид от первого лица: игрок сам выбрал взглядом, что трогать. w = [use, вид, x*10, y*10]
func _use_at(p: Dictionary, w: PackedStringArray) -> void:
	if w.size() != 4:
		return
	var at := Vector2(int(w[2]), int(w[3])) / 10.0
	if at.distance_to(p.pos) > 4.0:
		return
	match w[1]:
		"q": camp.quest.use(p)
		"s": hap.use(p, at)
		"f": forge.use(p, true)
		"m": _set_mod(p, at)
		"w": _swap_weapon(p, at)
		"g": gear.use(p, at)
		"l": _use_lift(p)
		"t":
			var q := Vector2i(at.floor())
			var d := q - Vector2i(p.pos.floor())
			if absi(d.x) < 2 and absi(d.y) < 2:
				_use_tile(p, q)


func _use_lift(p: Dictionary) -> bool:
	if not in_cabin(p):
		return false
	if p.zone > 0:
		_ride(p, 0)
		return true
	var i := hatches.find(lift_cell(0, p.pos))
	if camp.quest.sea_locked(i):
		_msg("Шлюз заперт изнутри. Включи три вышки и узнай, кто там.", "ffaa55", p.id)
	else:
		_ride(p, i + 1)
	return true


func _use_tile(p: Dictionary, q: Vector2i) -> bool:
	var g: Grid = maps[p.zone]
	if g.at(q.x, q.y) >= Defs.T.TOWER_OFF:
		if g.at(q.x, q.y) != Defs.T.LOCK and g.at(q.x, q.y) != Defs.T.LOCK_ON:
			camp.quest.interact(p, q, g.at(q.x, q.y))
			return true
	match g.at(q.x, q.y):
		Defs.T.CRATE, Defs.T.CRATE_GUN, Defs.T.CRATE_MED, Defs.T.CRATE_ENG:
			_open_crate(p.zone, q, p)
			return true
		Defs.T.STATION_OFF:
			if camp.active():
				camp.use_station(p, q)
			return true
		Defs.T.ROCKET:
			if camp.active():
				camp.use_rocket(p)
			return true
		Defs.T.GEN_OFF:
			_start_generator(p, q)
			return true
		Defs.T.DOOR:
			if not bunkers[p.zone - 1].valves.is_empty():
				_msg("За дверью вода. Открой все вентили: осталось %d." % Quest.valves_shut(bunkers[p.zone - 1], maps[p.zone]), "ffaa55", p.id)
			elif zst[p.zone].key:
				_open_vault(p.zone, "Ключ-карта принята. Хранилище открыто!")
			else:
				_msg("Заперто. Нужна ключ-карта или взлом терминала.", "ffaa55", p.id)
			return true
		Defs.T.MED:
			if not _powered(p.zone):
				_msg("Медстанция обесточена.", "ffaa55", p.id)
			else:
				_set_tile(p.zone, q.x, q.y, Defs.T.MED_USED)
				p.hp = p.maxhp
				p.bat = minf(p.maxbat, p.bat + 50.0)
				_txt(p.pos, p.zone, "ЗДОРОВ", "ff7799")
				_ev({"type": "wave", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
			return true
		Defs.T.TERM:
			if not _powered(p.zone):
				_msg("Терминал обесточен.", "ffaa55", p.id)
			else:
				_ev({"type": "hack", "pid": p.id})
			return true
	return false


func _powered(zone: int) -> bool:
	var c: Vector2i = bunkers[zone - 1].gen
	return maps[zone].at(c.x, c.y) == Defs.T.GEN_ON


func _start_generator(p: Dictionary, c: Vector2i) -> void:
	_set_tile(p.zone, c.x, c.y, Defs.T.GEN_ON)
	_ev({"type": "lever", "x": c.x + 0.5, "y": c.y + 0.5, "z": p.zone})
	for l in bunkers[p.zone - 1].lamps:
		_set_tile(p.zone, l.x, l.y, Defs.T.LAMP)
	_msg("Генератор запущен: свет, медстанция и терминал работают. Шум разбудил монстров!", "aaff66")
	_ev({"type": "wave", "x": c.x + 0.5, "y": c.y + 0.5, "z": p.zone})
	_populate_bunker(p.zone, 2 + mini(6, threat() / 2), true)


func _open_vault(zone: int, text: String) -> void:
	for d in bunkers[zone - 1].doors:
		_set_tile(zone, d.x, d.y, Defs.T.DOOR_OPEN)
		_ev({"type": "door", "x": d.x + 0.5, "y": d.y + 0.5, "z": zone})
		_ev({"type": "dust", "x": d.x + 0.5, "y": d.y + 0.5, "z": zone})
	_msg(text, "aaff66")


## Итог мини-игры взлома, её проходит клиент
func _hack(p: Dictionary, ok: bool) -> void:
	if p.zone == 0:
		return
	var c: Vector2i = bunkers[p.zone - 1].term
	if maps[p.zone].at(c.x, c.y) != Defs.T.TERM or p.pos.distance_to(Vector2(c) + Vector2(0.5, 0.5)) > 2.6 or not _powered(p.zone):
		return
	if not ok:
		_msg("Сбой взлома: удар током и сигнал тревоги!", "ff5555", p.id)
		_hurt_player(p, 12.0, true)
		_populate_bunker(p.zone, 2, true)
		return
	_set_tile(p.zone, c.x, c.y, Defs.T.TERM_DONE)
	_ev({"type": "terminal", "x": c.x + 0.5, "y": c.y + 0.5, "z": p.zone})
	gear.hacked(p.zone)
	for t in bunkers[p.zone - 1].traps:
		if maps[p.zone].at(t.x, t.y) == Defs.T.TRAP:
			_set_tile(p.zone, t.x, t.y, Defs.T.TRAP_OFF)
	for v in bunkers[p.zone - 1].valves:
		if maps[p.zone].at(v.x, v.y) == Defs.T.VALVE_OFF:
			_msg("Терминал взломан: ловушки отключены, один вентиль открылся сам.", "aaff66")
			camp.quest.open_valve(p.zone, v)
			return
	if not bunkers[p.zone - 1].valves.is_empty():
		_msg("Терминал взломан: ловушки отключены.", "aaff66")
		return
	_open_vault(p.zone, "Терминал взломан: ловушки отключены, хранилище открыто!")


## Деревья, гигантские грибы и валуны рушатся под огнём и взрывами
const FELL := {Defs.T.TREE: 60.0, Defs.T.PINE: 60.0, Defs.T.BOULDER: 150.0, Defs.T.RUIN_WALL: 220.0}

func _chop(x: int, y: int, t: int, dmg: float) -> void:
	var ck := Vector2i(x, y)
	crystals[ck] = crystals.get(ck, FELL[t]) - dmg
	var at := Vector2(x + 0.5, y + 0.5)
	if crystals[ck] > 0.0:
		_ev({"type": "chip", "x": at.x, "y": at.y, "z": 0})
		return
	crystals.erase(ck)
	var stony: bool = t == Defs.T.BOULDER or t == Defs.T.RUIN_WALL
	_set_tile(0, x, y, Defs.T.PEBBLES if stony else Defs.T.GRASS)
	_ev({"type": "fell", "x": at.x, "y": at.y, "z": 0, "k": 1 if stony else 0})
	if rng.randf() < 0.25:
		_drop([7, 2], at, 0, -1.0)


## Урон по клетке: бочки взрываются, яйца лопаются, треснувшая стена рушится
func _hit_tile(zone: int, x: int, y: int, dmg: float) -> void:
	var t: int = maps[zone].at(x, y)
	if zone == 0:
		if t == Defs.T.CRYSTAL:
			var ck := Vector2i(x, y)
			crystals[ck] = crystals.get(ck, 45.0) - dmg
			if crystals[ck] <= 0.0:
				crystals.erase(ck)
				_set_tile(0, x, y, Defs.T.PEBBLES)
				_drop([3, rng.randi_range(8, 16)], Vector2(x + 0.5, y + 0.5), 0, -1.0)
				if rng.randf() < 0.5:
					_drop([6, 30], Vector2(x + 0.7, y + 0.9), 0, -1.0)
				_ev({"type": "wave", "x": x + 0.5, "y": y + 0.5, "z": 0})
		if FELL.has(t):
			_chop(x, y, t, dmg)
		if t != Defs.T.BARREL:
			return
	var full := 25.0 if t == Defs.T.BARREL else (18.0 if t == Defs.T.EGG else 70.0)
	if t != Defs.T.BARREL and t != Defs.T.EGG and t != Defs.T.CRACK:
		return
	var hp: Dictionary = zst[zone].hp
	var k := y * 512 + x
	hp[k] = hp.get(k, full) - dmg
	if hp[k] > 0.0:
		return
	hp.erase(k)
	var pos := Vector2(x + 0.5, y + 0.5)
	if t == Defs.T.BARREL:
		_set_tile(zone, x, y, Defs.T.FLOOR if zone > 0 else Defs.T.HFLOOR)
		_explode(pos, zone, 3.2, 90.0)
	elif t == Defs.T.EGG:
		_hatch_egg(zone, x, y, 1)
	else:
		for c in bunkers[zone - 1].cracks:
			_set_tile(zone, c.x, c.y, Defs.T.FLOOR)
			_ev({"type": "dust", "x": c.x + 0.5, "y": c.y + 0.5, "z": zone})
		_msg("За стеной тайник!", "ffe066")


func _hatch_egg(zone: int, x: int, y: int, n: int) -> void:
	_set_tile(zone, x, y, Defs.T.SLIME)
	_ev({"type": "die", "x": x + 0.5, "y": y + 0.5, "z": zone, "t": 0})
	for i in n:
		spawn_enemy(0, Vector2(x + 0.5, y + 0.5), zone)


## Ловушки и яйца рядом с игроком
func _bunker_hazards(p: Dictionary, dt: float) -> void:
	p.trap_cd -= dt
	var g: Grid = maps[p.zone]
	var c := Vector2i(floori(p.pos.x), floori(p.pos.y))
	if g.at(c.x, c.y) == Defs.T.TRAP and fmod(time, 2.4) < 1.1 and p.trap_cd <= 0.0:
		p.trap_cd = 0.5
		# ловушка бьёт в духе планеты
		_hurt_player(p, 12.0 if camp.planet != 4 else 18.0)
		match camp.planet:
			1: inflict(p, "slow", 1.6)
			2: inflict(p, "burn", 1.6)
			3: inflict(p, "poison", 2.5)
			5: inflict(p, "slow", 1.2)
			6: inflict(p, "root", 0.7)
		_txt(p.pos, p.zone, ["ТОК!", "МОРОЗ!", "ОГОНЬ!", "СПОРЫ!", "РАЗРЯД!", "СТРУЯ!", "ШИПЫ!"][camp.planet], "8fe8ff")
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if g.at(c.x + dx, c.y + dy) == Defs.T.EGG and rng.randf() < dt * 0.7:
				_hatch_egg(p.zone, c.x + dx, c.y + dy, 2)


const LIFT_T := 5.6


## Лифт забирает всех, кто стоит рядом
func _ride(p: Dictionary, to: int) -> void:
	for q in players.values():
		if q.state == 0 and q.zone == p.zone and q.lift <= 0.0 and in_cabin(q):
			q.lift = LIFT_T
			q.lift_to = to


## Клетка лифта в зоне игрока
func lift_cell(zone: int, pos: Vector2) -> Vector2i:
	if zone > 0:
		return bunkers[zone - 1].ladder
	var best: Vector2i = hatches[0]
	for h in hatches:
		if Vector2(h).distance_to(pos) < Vector2(best).distance_to(pos):
			best = h
	return best


## Стоит ли игрок внутри кабины
func in_cabin(p: Dictionary) -> bool:
	var c := lift_cell(p.zone, p.pos)
	return p.pos.x > c.x - 1.0 and p.pos.x < c.x + 2.0 and p.pos.y > c.y - 1.0 and p.pos.y < c.y + 1.15


func _lift_step(p: Dictionary, dt: float) -> void:
	var was: float = p.lift
	p.lift = maxf(0.0, was - dt)
	p.vel = Vector2.ZERO
	if was > LIFT_T * 0.5 and p.lift <= LIFT_T * 0.5:
		var off := Vector2(rng.randf_range(-0.5, 0.5), 0.0) if players.size() > 1 else Vector2.ZERO
		var from: int = p.zone
		p.zone = p.lift_to
		p.pos = Vector2(bunkers[p.zone - 1].ladder if p.zone > 0 else hatches[from - 1]) + Vector2(0.5, 0.45) + off
		p.dpos = p.pos
		if p.zone > 0:
			if bunkers[p.zone - 1].theme == 4:
				_msg("Подводная база. Насосы стоят, воздуха нет: быстро к генератору!" if not _powered(p.zone) else "Подводная база. Насосы работают.", "9fe8ff", p.id)
				return
			var mood := clampi(int(bunkers[p.zone - 1].get("mood", 0)), 0, 4)
			_msg("Бункер №%d · %s%s. Кислород пополняется." % [p.zone, BunkerGen.title(bunkers[p.zone - 1].theme, camp.planet), (": " + BunkerGen.MOODS[mood]) if mood > 0 else ""], "9fe8ff", p.id)
			if not _powered(p.zone):
				_msg("Темно. Найди генератор и запусти его.", "ffd27a", p.id)


## Наложить состояние: длится не меньше уже действующего
func inflict(p: Dictionary, st: String, sec: float) -> void:
	if p.has("rocket") or p.has("sprout") or p.get("aboard", false) or p.state != 0 or p.lift > 0.0 or p.shield_t > 0.0:
		return
	if float(p.fx.get(st, 0.0)) <= 0.0:
		for q in Defs.STATUS:
			if q[0] == st:
				_txt(p.pos, p.zone, q[1], q[2].to_html(false))
	if st in ["slow", "root", "burn", "poison"]:
		sec *= 1.0 - 0.18 * rk(p, "free")
	p.fx[st] = maxf(float(p.fx.get(st, 0.0)), sec)


func has_fx(p: Dictionary, st: String) -> bool:
	return float(p.fx.get(st, 0.0)) > 0.0


func _tick_fx(p: Dictionary, dt: float) -> void:
	for k in p.fx.keys():
		p.fx[k] -= dt
		if p.fx[k] <= 0.0:
			p.fx.erase(k)
	if has_fx(p, "burn"):
		_hurt_player(p, 4.5 * dt * (1.0 - 0.15 * rk(p, "slag")), true)
	if has_fx(p, "poison"):
		_hurt_player(p, 2.6 * dt, true)


## Клетки вокруг c, до которых открывший реально дойдёт: стены и постройки не перешагиваем
func _reach_cells(zone: int, from: Vector2, c: Vector2i, r: int) -> Array:
	var g: Grid = maps[zone]
	var start := Vector2i(floori(from.x), floori(from.y))
	var seen := {start: true}
	var q: Array = [start]
	var out: Array = []
	while not q.is_empty():
		var k: Vector2i = q.pop_front()
		out.append(k)
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = k + o
			if seen.has(n) or absi(n.x - c.x) > r or absi(n.y - c.y) > r:
				continue
			seen[n] = true
			if g.walkable(n.x, n.y) and not struct_map.has(_k(zone, n.x, n.y)):
				q.append(n)
	return out


## Содержимое ящика сразу попадает к игроку. Что не влезло — остаётся внутри, ящик можно открыть позже.
## В коопе свою долю получает каждый, кто рядом. Оружие при занятых слотах кладём на пол для обмена.
func _open_crate(zone: int, c: Vector2i, p: Dictionary) -> void:
	var key := Vector3i(c.x, c.y, zone)
	var left: Array = stock.get(key, [])
	if not lucky.has(key):
		lucky[key] = true
		for i in rk(p, "luck"):
			if rng.randf() < 0.35:
				left.append([[0, 40], [7, 6], [4, 1], [18, 1]][rng.randi() % 4].duplicate())
	var keep: Array = []
	for q in left:
		if _item_weapon(q[0]) >= 0 or q[0] >= Defs.MOD0:
			if not _apply(p, {"k": q[0], "amt": q[1], "id": -1}):
				var best := p.pos as Vector2
				for k in _reach_cells(zone, p.pos, c, 2):
					var at := Vector2(k) + Vector2(0.5, 0.5)
					if at.distance_to(p.pos) > 0.9 and (best == p.pos or at.distance_to(p.pos) < best.distance_to(p.pos)):
						best = at
				_drop(q, best, zone, -1.0)
			continue
		if mode == "coop":
			for m in players.values():
				if m != p and m.state == 0 and m.zone == zone and m.pos.distance_to(p.pos) < 14.0:
					_apply(m, {"k": q[0], "amt": q[1], "id": -1})
		var it := {"k": q[0], "amt": q[1], "id": -1}
		if not _apply(p, it):
			keep.append([q[0], it.amt])
	_ev({"type": "dust", "x": c.x + 0.5, "y": c.y + 0.5, "z": zone})
	if keep.is_empty():
		stock.erase(key)
		_set_tile(zone, c.x, c.y, Defs.T.CRATE_OPEN)
	else:
		stock[key] = keep
		var names: Array = keep.map(func(q): return "%s %d" % [Defs.ITEM_NAMES[q[0]].to_lower(), q[1]])
		_msg("Не влезло, осталось в ящике: " + ", ".join(names), "ffd27a", p.id)


const REACH := 3.5      # как далеко от себя можно строить и сносить


## Клетка под прицелом, но не дальше reach и не под ногами
static func aim_cell(pos: Vector2, aim: Vector2, reach: float) -> Vector2i:
	var d := aim - pos
	if d.length() < 0.01:
		d = Vector2.RIGHT
	var q := pos + d.limit_length(reach)
	if Vector2i(q.floor()) == Vector2i(pos.floor()):
		q = pos + d.normalized() * 1.45
	return Vector2i(q.floor())


## Годится ли место: пол, не люк, и до него не через стену
static func can_place(g: Grid, pos: Vector2, c: Vector2i) -> bool:
	return c != Vector2i(pos.floor()) and g.walkable(c.x, c.y) and g.at(c.x, c.y) != Defs.T.HATCH and g.at(c.x, c.y) != Defs.T.LADDER and clear_line(g, pos, Vector2(c) + Vector2(0.5, 0.5))


func _cost(p: Dictionary, type: int) -> int:
	var b := rk(p, "build")
	return [maxi(1, 4 - b), 15 - 2 * b, maxi(2, 6 - b)][type]


## Снести свою постройку; at = false — ближайшую (кнопка на телефоне). Лома вернётся столько, сколько в ней осталось прочности
func _raze(p: Dictionary, c: Vector2i, at: bool) -> void:
	var hit = null
	for s in structs:
		if s.owner != p.id or s.zone != p.zone or s.hp <= 0.0:
			continue
		if at:
			if s.cell == c:
				hit = s
		elif s.pos.distance_to(p.pos) < REACH and (hit == null or s.pos.distance_to(p.pos) < hit.pos.distance_to(p.pos)):
			hit = s
	if hit == null:
		_msg("Рядом нет твоих построек", "ffaa55", p.id)
		return
	var back := floori(_cost(p, hit.type) * hit.hp / hit.maxhp + 0.001)
	p.scrap += back
	structs.erase(hit)
	struct_map.erase(_k(hit.zone, hit.cell.x, hit.cell.y))
	_ev({"type": "dust", "x": hit.pos.x, "y": hit.pos.y, "z": hit.zone})
	if back > 0:
		_txt(hit.pos, hit.zone, "+%d лома" % back, "ffd27a")


## Повторное нажатие на своей или чужой постройке: чинит до 40% прочности за раз, цена — по доле починенного
func _repair(p: Dictionary, s: Dictionary) -> void:
	var part: float = minf(0.4, 1.0 - s.hp / s.maxhp)
	if part < 0.01:
		return
	var cost := maxi(1, roundi(_cost(p, s.type) * part))
	if p.scrap < cost:
		_msg("Для починки нужно %d лома" % cost, "ffaa55", p.id)
		return
	p.scrap -= cost
	s.hp = minf(s.maxhp, s.hp + s.maxhp * part)
	_txt(s.pos, s.zone, "починка -%d" % cost, "aaff66")
	_ev({"type": "repair", "x": s.pos.x, "y": s.pos.y, "z": s.zone})


func _build(p: Dictionary, type: int, c: Vector2i) -> void:
	var old = struct_map.get(_k(p.zone, c.x, c.y))
	if old != null and old.type != 2 and type != 2:
		_repair(p, old)
		return
	var b := rk(p, "build")
	var cost := _cost(p, type)
	if type == 2 and camp.planet != Defs.CAMP_PLANET:
		_msg("Костёр нужен только на ледяной планете", "ffaa55", p.id)
		return
	if type == 2 and p.zone > 0:
		_msg("Костёр разводят на поверхности", "ffaa55", p.id)
		return
	if p.scrap < cost:
		_msg("Нужно %d металлолома" % cost, "ffaa55", p.id)
		return
	if type == 1:
		var n := 0
		for s in structs:
			if s.type == 1 and s.owner == p.id:
				n += 1
		var top := Defs.TURRETS + rk(p, "nest")
		if n >= top:
			_msg("Максимум турелей: %d." % top + (" Больше даёт навык «Гарнизон»." if rk(p, "nest") < 4 else ""), "ffaa55", p.id)
			return
	var ok := can_place(maps[p.zone], p.pos, c) and not struct_map.has(_k(p.zone, c.x, c.y))
	if ok:
		for q in players.values():
			if q.zone == p.zone and Vector2i(floori(q.pos.x), floori(q.pos.y)) == c:
				ok = false
	if not ok:
		_msg("Здесь нельзя строить", "ffaa55", p.id)
		return
	p.scrap -= cost
	var mhp: float = [90.0, 90.0, 60.0][type] * (1.0 + (0.2 if type == 0 else 0.3) * b) * (1.0 + (0.15 * rk(p, "hive") if type == 1 else 0.0))
	var s := {"id": next_id, "type": type, "cell": c, "pos": Vector2(c) + Vector2(0.5, 0.5), "zone": p.zone,
		"hp": mhp, "maxhp": mhp, "owner": p.id, "cd": 0.0, "ang": 0.0, "life": 150.0}
	next_id += 1
	structs.append(s)
	struct_map[_k(p.zone, c.x, c.y)] = s
	_ev({"type": "dust", "x": s.pos.x, "y": s.pos.y, "z": p.zone})


# ------------------------------------------------------------------ лут

## Лут на поверхности: у руин по списку получше, в поле по списку попроще. Раскладка случайная, состав — нет
func _seed_loot() -> void:
	var i := 0
	for spot in world.loot:
		_drop(Loot.RUIN[i % Loot.RUIN.size()], Vector2(spot) + Vector2(0.5, 0.5), 0, -1.0)
		i += 1
	var g: Grid = maps[0]
	var extra := 24 if mode == "pvp" else 56
	var placed := 0
	var tries := 0
	while placed < extra and tries < 4000:
		tries += 1
		var x := rng.randi_range(10, g.w - 11)
		var y := rng.randi_range(10, g.h - 11)
		if not g.walkable(x, y) or g.at(x, y) == Defs.T.SHALLOW:
			continue
		_drop(Loot.FIELD[placed % Loot.FIELD.size()], Vector2(x + 0.5, y + 0.5), 0, -1.0)
		placed += 1
	# стартовый набор у корабля
	_drop([4, 1], world.spawn + Vector2(2.0, 0.5), 0, -1.0)
	_drop([7, 8], world.spawn + Vector2(-2.0, 0.5), 0, -1.0)


## Вещь никогда не остаётся в стене, скале или воде: сдвигаем на ближайшую проходимую клетку
func _drop(loot: Array, pos: Vector2, zone: int, life: float) -> Dictionary:
	var g: Grid = maps[zone]
	var c := Vector2i(floori(pos.x), floori(pos.y))
	if not g.walkable(c.x, c.y):
		var best := 1e9
		var to := pos
		for r in range(1, 9):
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if maxi(absi(dx), absi(dy)) == r and g.walkable(c.x + dx, c.y + dy):
						var q := Vector2(c.x + dx + 0.5, c.y + dy + 0.5)
						if q.distance_to(pos) < best:
							best = q.distance_to(pos)
							to = q
			if best < 1e8:
				break
		pos = to
	var it := {"id": next_id, "k": int(loot[0]), "amt": int(loot[1]), "u": int(loot[2]) if loot.size() > 2 else 0, "pos": pos, "zone": zone, "life": life, "no": 0}
	items.append(it)
	next_id += 1
	return it


## Сколько ещё влезет вида k
func _room(p: Dictionary, k: int) -> int:
	match k:
		0, 1, 2, 3:
			return maxi(0, int(ammo_max(p, Defs.AMMO_KEYS[k]) - p.ammo[Defs.AMMO_KEYS[k]]))
		4: return maxi(0, 15 - p.food)
		5: return 100 if p.o2 < 99.0 else 0
		6: return 100 if p.bat < p.maxbat - 1.0 else 0
		7: return maxi(0, 200 - p.scrap)
		8: return maxi(0, 2 - p.medkit)
	return 0


## Подобрать предмет. true — взят целиком; если влезла часть, остаток остаётся в it.amt
func _apply(p: Dictionary, it: Dictionary) -> bool:
	var k: int = it.k
	var a: int = it.amt
	var col := "ffe066"
	var text := ""
	if k == 6 and it.id < 0 and _room(p, 6) == 0:
		# батарея из ящика при полном заряде разбирается на лом
		k = 7
		a = mini(4, _room(p, 7))
		p.scrap += a
		_ev({"type": "loot", "pid": p.id, "k": 7, "a": a})
		return true
	if k == 7 and rk(p, "trade") > 0:
		# прибавка только когда влезает всё: иначе остаток рос бы при каждом заходе
		var more := ceili(a * (1.0 + 0.1 * rk(p, "trade")))
		if more <= _room(p, 7):
			a = more
	if k <= 8:
		var t := mini(a, _room(p, k))
		if t <= 0:
			return false
		match k:
			0, 1, 2, 3: p.ammo[Defs.AMMO_KEYS[k]] += t
			4: p.food += t
			5: p.o2 = minf(100.0, p.o2 + t)
			6: p.bat = minf(p.maxbat, p.bat + t)
			7: p.scrap += t
			8: p.medkit += t
		_ev({"type": "loot", "pid": p.id, "k": k, "a": t})
		it.amt = 0 if k == 5 or k == 6 else a - t
		return it.amt <= 0
	elif is_mod(k):
		return false          # модуль ставят в оружие на E
	elif k == 18 or k == Defs.CORE:
		var rest := Bag.stow(p, k, a)
		if rest == a:
			return false
		it.amt = rest
		_ev({"type": "loot", "pid": p.id, "k": k, "a": a - rest})
		return rest <= 0
	elif k == 15 or k == 16:
		camp.picked(it, p)
		text = Defs.ITEM_NAMES[k].to_upper()
		col = "ffd960"
	elif k == 14:
		if p.zone > 0:
			zst[p.zone].key = true
			_msg("%s нашёл ключ-карту. Она открывает хранилище этого бункера." % p.name, "7dfff2")
		text = "КЛЮЧ-КАРТА"
		col = "7dfff2"
	else:
		# оружие: в свободный слот, а если занято — ждёт обмена на E
		var wi := _item_weapon(k)
		var w: Dictionary = Defs.WEAPONS[wi]
		if Bag.owns(p, wi):
			if a == 0 or w.ammo == "" or p.ammo[w.ammo] >= ammo_max(p, w.ammo):
				return false
			text = "+%s" % Defs.AMMO_NAMES[Defs.AMMO_KEYS.find(w.ammo)]
			_gain_ammo(p, wi)
		else:
			var free: int = p.slots.find(-1)
			if free < 0:
				return false
			Bag.put(p, free, [k, 1, it.get("u", 0)])
			_select(p, free)
			text = "%s!" % w.name
			col = "ffffff"
			_msg("%s нашёл: %s [%d]" % [p.name, w.name, free + 1], "ffe066", 0 if mode == "coop" else p.id)
			if a > 0:
				_gain_ammo(p, wi)
	_ev({"type": "loot", "pid": p.id, "k": k, "a": 1})
	return true


# ------------------------------------------------------------------ главный цикл

func update(dt: float) -> void:
	if over:
		return
	time += dt
	if ship == null:
		_phase(dt)
	_build_hash()
	_flow(dt)
	for p in players.values():
		_player(p, dt)
	_structs(dt)
	_enemies(dt)
	for q in _births:
		for i in 2 if q.size() < 3 else 1:
			var b := spawn_enemy(0 if q.size() < 3 else q[2], q[0] + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)), q[1])
			if _blocked(b.zone, b.pos, 0.3, false):
				b.pos = q[0]
			if q.size() > 3:
				b["sewn"] = true
		_ev({"type": "dust", "x": q[0].x, "y": q[0].y, "z": q[1]})
	_births.clear()
	_bullets(dt)
	_pools(dt)
	_fires(dt)
	_items(dt)
	if ship:
		ship.update(dt)
		_cleanup()
		return
	_spawning(dt)
	_warns(dt)
	hap.update(dt)
	forge.update(dt)
	gear.update(dt)
	camp.update(dt)
	_cleanup()
	_check_over()


func _alive_count() -> int:
	var n := 0
	for p in players.values():
		if p.state == 0:
			n += 1
	return n


func _phase(dt: float) -> void:
	phase_t += dt
	if not night and phase_t >= Defs.DAY_LEN:
		night = true
		phase_t = 0.0
		raid_total = _raid_count(threat())
		raid_left = raid_total
		raid_t = 4.0
		boss_spawned = false
		_msg("☾ НОЧЬ %d — РЕЙД ПРИБЛИЖАЕТСЯ!" % day, "ff5555")
		if (day - day0 + 1) % 5 == 0:
			boss_next = _pick_boss()
			_msg("Земля дрожит... идёт %s!" % Defs.ENEMIES[boss_next].name.to_upper(), "ff44aa")
	elif night and phase_t >= Defs.NIGHT_LEN:
		night = false
		phase_t = 0.0
		nights_survived += 1
		day += 1
		day_attack_t = 35.0
		_msg("☼ РАССВЕТ. Пережито ночей: %d" % nights_survived, "ffe066")
		if mode == "coop":
			_dawn_refill()


## Босс рейда — наугад из всех, без повторов, пока не придут все
func _pick_boss() -> int:
	var pool: Array = Defs.RAID_BOSS.filter(func(b): return not boss_seen.has(b))
	if pool.is_empty():
		boss_seen.clear()
		pool = Defs.RAID_BOSS.duplicate()
	var b: int = pool[rng.randi() % pool.size()]
	boss_seen.append(b)
	return b


func _raid_count(n: int) -> int:
	return int((10.0 + 6.0 * (n - 1) + 0.35 * n * n) * (0.7 + 0.3 * maxi(1, _alive_count())))


## На рассвете перезаряжаются только медстанции. Ящики не пополняются, зачищенные бункеры остаются пустыми
func _dawn_refill() -> void:
	for bi in bunkers.size():
		var md: Vector2i = bunkers[bi].med
		if maps[bi + 1].at(md.x, md.y) == Defs.T.MED_USED:
			_set_tile(bi + 1, md.x, md.y, Defs.T.MED)


func _populate_bunker(zone: int, n: int, alarm := false) -> void:
	var spawns: Array = bunkers[zone - 1].spawns
	for k in n:
		var pos: Vector2 = spawns[rng.randi() % spawns.size()] + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var nat: Array = Defs.NATIVE[camp.planet]
		var types := [0, 2, 3, nat[0], nat[0]] if threat() < 3 else [0, 1, 2, 4, nat[0], nat[0], nat[1], nat[1], nat[2]]
		var type: int = types[rng.randi() % types.size()]
		if on_screen(pos, zone):
			lurk(zone, type, alarm)
		else:
			spawn_enemy(type, pos, zone).asleep = not alarm


func _pick_type(n: int) -> int:
	# местные виды планеты: с каждым днём их больше и они сильнее
	var local := day - day0 + 1
	var pl: int = camp.planet if camp else 0
	var nat: Array = Defs.NATIVE[pl]
	if rng.randf() < minf(0.52, 0.12 + 0.08 * local):
		var k := mini(local, nat.size())
		return nat[mini(rng.randi() % k, rng.randi() % k)] if rng.randf() < 0.6 else nat[rng.randi() % k]
	var w := [10.0, 2.0 if n >= 2 else 0.0, 2.0 if n == 1 else 4.0, 3.0, 3.0 if n >= 4 else 0.0, 3.0 if n >= 3 else 0.0]
	var total := 0.0
	for i in w.size():
		w[i] *= Defs.MIX[pl][i]
		total += w[i]
	var r := rng.randf() * total
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			return i
	return 0


func spawn_enemy(type: int, pos: Vector2, zone: int) -> Dictionary:
	var d: Dictionary = Defs.ENEMIES[type]
	var mult := 1.0 + 0.14 * (threat() - 1)
	var hp: float = d.hp * mult
	if d.get("boss", false):
		hp = d.hp * (1.0 + 0.55 * mini(camp.planet, 4) + 0.2 * maxi(0, camp.planet - 4) + 0.5 * maxi(0, threat() / 5 - 1)) * (0.7 + 0.3 * maxi(1, _alive_count()))
	var e := {"id": next_id, "type": type, "pos": pos, "zone": zone, "hp": hp, "maxhp": hp,
		"spd": d.spd * (1.0 + 0.02 * mini(12, threat() - 1)), "dmg": d.dmg * (1.0 + 0.07 * (threat() - 1)),
		"cd": rng.randf() * 0.5, "state": 1 if d.get("burrow", false) else 0, "burn": 0.0, "hit": 0.0,
		"kb": Vector2.ZERO, "t": rng.randf() * 10.0, "a1": 3.0, "a2": 7.0, "charge": 0.0, "dir": Vector2.ZERO,
		"cold": 0.0, "stuck": 0.0, "surf": 0.0, "last": 0, "goal": false, "asleep": false, "elite": 0, "haste": 0.0, "sp_t": rng.randf_range(2.0, 5.0), "exploded": false, "wander": Vector2.ZERO}
	next_id += 1
	# редкие усиленные особи
	if not d.get("boss", false) and not d.has("still") and threat() >= 3 and rng.randf() < minf(0.16, 0.02 * threat()):
		e.elite = rng.randi_range(1, 4)
		e.maxhp *= 2.2 if e.elite == 2 else 1.5
		e.hp = e.maxhp
		if e.elite == 1:
			e.spd *= 1.4
		elif e.elite == 4:
			e.dmg *= 1.6
	enemies.append(e)
	return e


## Видит ли кто-нибудь эту точку: экран у каждого свой, m — запас на рост зверя
func on_screen(pos: Vector2, zone: int, m := 5.0) -> bool:
	for p in players.values():
		var q: Dictionary = p
		if p.state == 2:
			# погибший смотрит за первым живым
			for o in players.values():
				if o.state != 2:
					q = o
					break
		if q.zone != zone:
			continue
		var eye: Vector2 = p.get("eye", Vector2(33, 19))
		if absf(pos.x - q.pos.x) < eye.x + m and absf(pos.y - q.pos.y) < eye.y + m:
			return true
	return false


## Дойдёт ли зверь оттуда до кого-нибудь
func _reaches(zone: int, x: int, y: int) -> bool:
	for id in flows:
		if (id == -1 and zone != 0) or (id != -1 and (not players.has(id) or players[id].zone != zone)):
			continue
		var f: Dictionary = flows[id]
		var fx: int = x - f.ox
		var fy: int = y - f.oy
		if fx >= 0 and fy >= 0 and fx < f.n and fy < f.n and f.dist[fy * f.n + fx] >= 0:
			return true
	return false


## Место на поверхности за краем всех экранов, по возможности на расстоянии rmin..rmax от точки
func hidden_point(center: Vector2, rmin: float, rmax: float, any_tile := false, m := 5.0) -> Vector2:
	var g: Grid = maps[0]
	var best := center + Vector2(rmin, 0)
	var bd := 1e9
	for i in 400:
		var q := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(rmin, rmax + i * 0.4)
		var x := floori(q.x)
		var y := floori(q.y)
		if x < 3 or y < 3 or x >= g.w - 3 or y >= g.h - 3 or not (any_tile or g.walkable(x, y)):
			continue
		q = Vector2(x + 0.5, y + 0.5)
		if on_screen(q, 0, m):
			continue
		if any_tile or _reaches(0, x, y):
			return q
		if q.distance_to(center) < bd:
			bd = q.distance_to(center)
			best = q
	return best


## Зверь приходит из-за края экрана; если в бункере весь пол на виду — ждёт, пока отвернутся
func lurk(zone: int, type: int, alarm := true, power := 1.0, from := Vector2.INF) -> void:
	if late.size() < 60:
		late.append([zone, type, alarm, power, from, time + 60.0])


func _late(dt: float) -> void:
	late_t -= dt
	if late.is_empty() or late_t > 0.0:
		return
	late_t = 0.3
	var keep: Array = []
	for q in late:
		var pos = null
		if q[0] == 0:
			pos = hidden_point(q[4], 10.0, 24.0)
		else:
			var g: Grid = maps[q[0]]
			for i in 60:
				var x := rng.randi_range(2, g.w - 3)
				var y := rng.randi_range(2, g.h - 3)
				if g.walkable(x, y) and _reaches(q[0], x, y) and not on_screen(Vector2(x + 0.5, y + 0.5), q[0], 3.0):
					pos = Vector2(x + 0.5, y + 0.5)
					break
		if pos == null:
			if time < q[5]:
				keep.append(q)
			continue
		var e := spawn_enemy(q[1], pos, q[0])
		e.asleep = not q[2]
		e.hp *= q[3]
		e.maxhp *= q[3]
	late = keep


func _spawning(dt: float) -> void:
	_late(dt)
	if night:
		if (day - day0 + 1) % 5 == 0 and not boss_spawned and phase_t > 8.0:
			boss_spawned = true
			var p = _random_alive(true)
			var pos: Vector2 = world.crash
			if p != null:
				pos = hidden_point(p.pos, 34.0, 40.0, true, 9.0)
			var bs := spawn_enemy(boss_next if boss_next >= 0 else _pick_boss(), pos, 0)
			_ev({"type": "roar", "k": bs.type % 4, "x": pos.x, "y": pos.y, "z": 0})
		if raid_left > 0:
			raid_t -= dt
			if raid_t <= 0.0:
				var grp := mini(raid_left, rng.randi_range(2, 4 + day / 2))
				if camp.defended() and rng.randf() < 0.6:
					camp.raid_at_pad(grp)
				else:
					_spawn_group(grp, true)
				raid_left -= grp
				raid_t = maxf(1.0, Defs.NIGHT_LEN * 0.65 * grp / maxf(1.0, raid_total))
	else:
		day_attack_t -= dt
		if day_attack_t <= 0.0:
			day_attack_t = rng.randf_range(28.0, 45.0)
			_spawn_group(2 + threat() / 2, false)


func _random_alive(overworld_only := false):
	var list := []
	for p in players.values():
		if p.state == 0 and (not overworld_only or p.zone == 0):
			list.append(p)
	if list.is_empty():
		return null
	return list[rng.randi() % list.size()]


func _spawn_point(center: Vector2, rmin: float, rmax: float, any_tile := false) -> Vector2:
	var g: Grid = maps[0]
	for i in 30:
		var a := rng.randf() * TAU
		var r := rng.randf_range(rmin, rmax)
		var q := center + Vector2(cos(a), sin(a)) * r
		var x := floori(q.x)
		var y := floori(q.y)
		if x < 3 or y < 3 or x >= g.w - 3 or y >= g.h - 3:
			continue
		if any_tile or g.walkable(x, y):
			return Vector2(x + 0.5, y + 0.5)
	return center + Vector2(rmin, 0)


func _spawn_group(n: int, raid: bool) -> void:
	if enemies.size() > 130:
		return
	var p = _random_alive()
	if p == null:
		return
	if p.zone == 0:
		var c := hidden_point(p.pos, 30.0, 40.0)
		for i in n:
			var t := _pick_type(threat())
			var pos := c + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
			if not maps[0].walkable(floori(pos.x), floori(pos.y)):
				pos = c
			spawn_enemy(t, pos, 0)
	elif raid:
		# монстры спускаются в бункер через люк
		var b: Dictionary = bunkers[p.zone - 1]
		for i in maxi(1, n / 2):
			if on_screen(b.entry, p.zone):
				lurk(p.zone, _pick_type(threat()))
			else:
				spawn_enemy(_pick_type(threat()), b.entry + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), p.zone)
		_msg("Что-то лезет в люк!", "ff7755", p.id)


# ------------------------------------------------------------------ игроки

func _player(p: Dictionary, dt: float) -> void:
	if p.get("aboard", false):
		# сидит в ракете или капсуле
		p.vel = Vector2.ZERO
		p.dpos = p.pos
		return
	if p.state == 2:
		return
	if p.state == 1:
		p.down_t -= dt
		var helper := false
		var rescuer = null
		for q in players.values():
			if q != p and q.state == 0 and q.zone == p.zone and q.pos.distance_to(p.pos) < 1.9 and q.inp.use:
				helper = true
				rescuer = q
		if helper:
			p.rev += dt * (1.0 + 0.35 * rk(rescuer, "medic"))
			if p.rev >= 3.0:
				p.state = 0
				p.hp = p.maxhp * (0.4 + 0.12 * rk(rescuer, "medic"))
				rescuer.revs += 1
				p.rev = 0.0
				_msg("%s снова в строю!" % p.name, "aaff66")
		else:
			p.rev = maxf(0.0, p.rev - dt)
		if p.down_t <= 0.0 and p.state == 1:
			p.state = 2
			_msg("%s погиб." % p.name, "ff5555")
		return
	if p.lift > 0.0:
		_lift_step(p, dt)
		return
	var inp: Dictionary = p.inp
	_tick_fx(p, dt)
	if p.state != 0:
		return
	p.fire_cd -= dt
	p.dash_cd -= dt
	p.shield_t -= dt
	p.hurt -= dt
	var heavy: bool = Defs.WEAPONS[p.w].has("heavy") and inp.fire
	p.spin = clampf(p.spin + dt * (1.2 if heavy else -2.0), 0.0, 1.0)
	if p.shield_t > 0.0 and rk(p, "zap") > 0:
		_zap_dome(p, dt)
	var g: Grid = maps[p.zone]
	var cx := floori(p.pos.x)
	var cy := floori(p.pos.y)
	var tile := g.at(cx, cy)
	var tm: float = Defs.TILES[tile][4]
	if tm <= 0.0:
		tm = 1.0
	if p.dash_t > 0.0:
		p.dash_t -= dt
		if p.leap > 0.0:
			p.pos = p.leap_to - p.dash_dir * 24.0 * maxf(0.0, p.dash_t)
			if p.dash_t <= 0.0:
				p.leap = 0.0
				_ev({"type": "dust", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
		else:
			p.pos = slide(maps[p.zone], struct_map, p.zone, p.pos, p.dash_dir * 24.0 * dt)
		p.vel = p.dash_dir * 7.0
		if rk(p, "ram") > 0:
			for e in _near(p.zone, p.pos):
				if e.state != 1 and not p.rammed.has(e.id) and e.pos.distance_to(p.pos) < 1.1:
					p.rammed.append(e.id)
					_hurt_enemy(e, 25.0 * rk(p, "ram"), p.id, p.dash_dir * 9.0)
	else:
		var mv: Vector2 = inp.mv
		if mv.length() > 1.0:
			mv = mv.normalized()
		var k := 0.0 if has_fx(p, "root") else 1.0
		if has_fx(p, "slow"):
			k *= 0.58
		if has_fx(p, "haste"):
			k *= 1.35
		if p.get("tide_t", 0.0) > 0.0:
			p.tide_t -= dt
			k *= 1.0 + 0.08 * rk(p, "tide")
		if p.spin > 0.0:
			k *= 1.0 - 0.3 * p.spin
		p.walk = 5.6 * k * camp.quest.slow(p) * (1.0 + 0.035 * rk(p, "speed")) * (0.75 if p.temp < 25.0 and camp.planet > 0 else 1.0)
		var spd: float = p.walk * tm
		if tile == Defs.T.ICE:
			# на льду заносит
			p.vel = p.vel.lerp(mv * spd * 1.25, minf(1.0, dt * 2.2))
		else:
			p.vel = mv * spd
		p.pos = slide(maps[p.zone], struct_map, p.zone, p.pos, p.vel * dt)
		if p.get("pull_t", 0.0) > 0.0:
			# удильщик, кракен или вихрь тащит к себе; рывок вырывает
			p.pull_t -= dt
			var pv: Vector2 = p.pull_to - p.pos
			if pv.length() > 1.2:
				p.pos = slide(maps[p.zone], struct_map, p.zone, p.pos, pv.normalized() * p.pull_v * dt)
	if tile == Defs.T.FIRE and p.leap <= 0.0:
		_hurt_player(p, 8.0 * dt * (1.0 - 0.15 * rk(p, "slag")), true)
	if camp.planet == 2 and tile == Defs.T.SHALLOW and p.leap <= 0.0:
		_hurt_player(p, 7.0 * dt * (1.0 - 0.15 * rk(p, "slag")), true)
	camp.climate(p, dt)
	# кислород и батарея
	if p.zone > 0:
		_bunker_hazards(p, dt)
		if bunkers[p.zone - 1].theme == 4 and not _powered(p.zone):
			# на дне без насосов воздуха нет
			p.o2 = maxf(0.0, p.o2 - 1.0 * (1.0 - 0.15 * rk(p, "lungs")) * dt)
		else:
			p.o2 = minf(100.0, p.o2 + 15.0 * dt)
		camp.quest.work(p, dt)
	else:
		p.o2 = maxf(0.0, p.o2 - 0.42 * (1.0 - 0.15 * rk(p, "lungs")) * (1.0 - 0.01 * Ship.power(hull, 5)) * dt)
	if p.o2 <= 0.0:
		_hurt_player(p, 4.0 * dt, true)
	if rk(p, "regen") > 0 and not has_fx(p, "poison"):
		p.hp = minf(p.maxhp, p.hp + 0.5 * rk(p, "regen") * dt)
	if rk(p, "scar") > 0 and p.hp < p.maxhp * 0.5 and not has_fx(p, "poison"):
		p.hp += 0.8 * rk(p, "scar") * dt
	p.thirst_t = maxf(0.0, p.get("thirst_t", 0.0) - dt)
	var drain := 0.0
	if p.flash and (night or p.zone > 0):
		drain += 0.18
	if p.drone:
		drain += 0.45
	p.bat = maxf(0.0, p.bat - drain * dt)
	if p.bat <= 0.0:
		p.drone = false
	if p.drone:
		_drone(p, dt)
	else:
		p.dpos = p.pos
	if inp.fire and p.fire_cd <= 0.0 and p.dash_t <= 0.0 and p.state == 0:
		_shoot(p)


func _hurt_player(p: Dictionary, amt: float, ignore_shield := false) -> void:
	if p.has("rocket"):
		camp.hurt_rocket(amt)
		return
	if p.has("sprout"):
		p.hp -= amt
		return
	if p.state != 0 or p.lift > 0.0 or p.get("aboard", false):
		return
	if not ignore_shield and (p.shield_t > 0.0 or p.dash_t > 0.0):
		return
	if not ignore_shield and amt >= 1.0 and rng.randf() < 0.05 * rk(p, "dodge"):
		_txt(p.pos, p.zone, "мимо", "ffffff")
		return
	if not ignore_shield:
		if p.vel.length() < 0.4:
			amt *= 1.0 - 0.08 * rk(p, "still")
		amt *= 1.0 - 0.05 * rk(p, "armor")
		if p.hp > p.maxhp * 0.8:
			amt *= 1.0 - 0.07 * rk(p, "press")
		if has_fx(p, "guard"):
			amt *= 0.6
	p.hp -= amt
	if amt >= 1.0:
		p.hurt = 0.15
	if p.hp > 0.0:
		return
	p.hp = 0.0
	if rk(p, "wind") > 0 and p.wind_day != day:
		p.wind_day = day
		p.hp = p.maxhp * 0.5
		p.temp = maxf(p.temp, 60.0)
		_msg("Второе дыхание! %s держится." % p.name, "aaff66")
		_ev({"type": "wave", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
	elif int(hull.saves) > 0:
		hull.saves -= 1
		p.hp = p.maxhp * 0.5
		p.shield_t = maxf(p.shield_t, 2.0)
		_msg("Живой блок «Зари» удержал %s! Осталось спасений: %d" % [p.name, hull.saves], "ff7799")
		_ev({"type": "wave", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
	elif p.medkit > 0:
		p.medkit -= 1
		p.hp = p.maxhp * 0.6
		_msg("Аптечка спасла %s!" % p.name, "ff7799")
		_ev({"type": "wave", "x": p.pos.x, "y": p.pos.y, "z": p.zone})
	elif mode == "coop" and players.size() > 1:
		p.state = 1
		p.down_t = 30.0
		p.rev = 0.0
		p.drone = false
		_msg("%s ранен! Подойди и держи E, чтобы поднять." % p.name, "ff9955")
	else:
		p.state = 2
		p.drone = false
		_msg("%s погиб." % p.name, "ff5555")


func _shoot(p: Dictionary) -> void:
	var wi: int = p.w
	var w: Dictionary = Defs.WEAPONS[wi]
	var key: String = w.ammo
	var u: int = p.up.get(wi, 0)
	var mod := Defs.up_mod(u)
	var last := 0.12 * rk(p, "last") if p.hp < p.maxhp * 0.4 else 0.0
	if key != "":
		if p.ammo[key] < w.per:
			p.fire_cd = 0.4
			_msg("Нет боеприпасов: %s. Колесо — сменить оружие" % w.name, "ffaa55", p.id)
			return
		if rng.randf() >= 0.07 * rk(p, "ammo") + (0.35 if mod == 3 else 0.0):
			p.ammo[key] -= w.per
	var rate: float = w.rate * (1.0 + 0.08 * rk(p, "rof") + last) * (1.25 if mod == 4 else 1.0)
	if w.has("heavy"):
		rate *= lerpf(0.3, 1.0, p.spin)
	p.fire_cd = 1.0 / rate
	var aim: Vector2 = p.inp.aim - p.pos
	if aim.length() < 0.01:
		aim = Vector2.RIGHT
	var dir := aim.normalized()
	var dmg: float = w.dmg * (1.0 + 0.01 * Ship.power(hull, 2)) * (1.0 + 0.10 * rk(p, "dmg") + last + (0.06 * rk(p, "thirst") if p.get("thirst_t", 0.0) > 0.0 else 0.0)) * (1.0 + 0.12 * Defs.up_lv(u)) * (1.15 if mod == 5 else 1.0) * (1.4 if has_fx(p, "rage") else 1.0)
	var far := 1.25 if mod == 5 else 1.0
	var origin: Vector2 = p.pos + dir * 0.4
	if w.has("melee"):
		_saw(p, dir, w.melee * (1.0 + 0.04 * Defs.up_lv(u)), dmg, mod)
		return
	if w.kind != 3 and not w.has("cold"):
		_ev({"type": "flash", "x": origin.x, "y": origin.y, "z": p.zone, "k": w.kind, "w": wi})
	if w.has("cone"):
		_shout(p, dir, w.cone * far, dmg, mod)
		return
	if w.has("chain"):
		_chain(p, origin, dir, w.range * far, dmg, w.chain + rk(p, "pierce"), mod)
		return
	if w.get("hitscan", false):
		_beam(p, origin, dir, w.range * far, dmg, w.pierce + rk(p, "pierce"), w.kind, mod)
		return
	var pel: int = w.pel
	var spread: float = w.spread * (0.5 if mod == 5 else 1.0)
	var boom: float = w.get("blast", 0.0) * (1.0 + 0.15 * rk(p, "blast"))
	for i in pel:
		var dd := dir.rotated(rng.randf_range(-spread, spread))
		var spd: float = w.spd * (rng.randf_range(0.85, 1.1) if pel > 1 else 1.0)
		var life: float = w.life * far * (rng.randf_range(0.8, 1.1) if pel > 1 else 1.0)
		if wi == 7 or w.has("lob") or w.has("well"):
			life = clampf(aim.length() / spd, 0.15, life)   # граната падает там, куда целился
		bullets.append({"pos": origin, "vel": dd * spd, "life": life,
			"dmg": dmg, "owner": p.id, "team": 0, "zone": p.zone, "pierce": 0 if boom > 0.0 else w.pierce + rk(p, "pierce"),
			"kind": w.kind, "hits": [], "ign": w.get("ign", false), "m": mod, "blast": boom, "home": w.get("home", 0.0), "cold": w.has("cold")})
		var b: Dictionary = bullets[-1]
		for k in ["back", "hook", "bounce", "well", "pool"]:
			if w.has(k):
				b[k] = w[k]
		if w.has("drop"):
			b["drop"] = w.drop
		if w.has("back"):
			b["turn"] = life * 0.5
		if w.has("hook") or w.has("bounce"):
			b.pierce = w.pierce
	if w.kind == 20:
		# старая мина гаснет, когда кладёшь лишнюю
		var mine := bullets.filter(func(q): return q.kind == 20 and q.owner == p.id)
		if mine.size() > Defs.MINES:
			bullets.erase(mine[0])


## Рупор: звук отбрасывает всех перед собой
func _shout(p: Dictionary, dir: Vector2, r: float, dmg: float, mod: int) -> void:
	_ev({"type": "shout", "x": p.pos.x, "y": p.pos.y, "z": p.zone, "a": dir.angle(), "r": r})
	for e in enemies:
		if e.zone != p.zone or e.hp <= 0.0 or e.state == 1:
			continue
		var d: Vector2 = e.pos - p.pos
		var l := d.length()
		if l < r and (l < 0.8 or absf(d.angle_to(dir)) < 0.55) and _los(p.zone, p.pos, e.pos):
			_strike(e, dmg * (1.0 - 0.4 * l / r), p.id, d.normalized() * 15.0, mod)
			e.cd = maxf(e.cd, 0.6)
	# чужие снаряды в этом конусе рассыпаются
	for b in bullets:
		if b.team == 1 and b.zone == p.zone and b.pos.distance_to(p.pos) < r and absf((b.pos - p.pos).angle_to(dir)) < 0.55:
			b.life = 0.0
			b.blast = 0.0
	if mode == "pvp":
		for q in players.values():
			if q != p and q.state == 0 and q.zone == p.zone and q.pos.distance_to(p.pos) < r and absf((q.pos - p.pos).angle_to(dir)) < 0.55 and _los(p.zone, p.pos, q.pos):
				_hurt_player(q, dmg * 0.6)
	for i in range(1, int(r * 2.0)):
		var c := Vector2i((p.pos + dir * i * 0.5).floor())
		if maps[p.zone].flags(c.x, c.y) & Defs.F_OPAQUE:
			_hit_tile(p.zone, c.x, c.y, dmg)
			break


## Кислота разъедает всех, кто в ней стоит
func _spill(b: Dictionary) -> void:
	pools.append({"pos": b.pos, "z": b.zone, "r": b.pool, "t": 4.5, "dmg": b.dmg, "by": b.owner, "m": b.get("m", -1)})
	_ev({"type": "acid", "x": b.pos.x, "y": b.pos.y, "z": b.zone, "r": b.pool, "l": 4.5})


func _pools(dt: float) -> void:
	for q in pools:
		q.t -= dt
		for e in enemies:
			if e.zone == q.z and e.hp > 0.0 and e.state != 1 and not Defs.ENEMIES[e.type].get("fly", false) and e.pos.distance_to(q.pos) < q.r + 0.2:
				_hurt_enemy(e, q.dmg * dt, q.by)
				e.cold = maxf(e.cold, 0.25)
				if q.m == 0:
					e.burn = maxf(e.burn, 0.5)
		if mode == "pvp":
			for p in players.values():
				if p.id != q.by and p.state == 0 and p.zone == q.z and p.pos.distance_to(q.pos) < q.r:
					_hurt_player(p, q.dmg * 0.5 * dt)
	pools = pools.filter(func(q): return q.t > 0.0)


## Диск летит обратно к хозяину. Вернёт false, если долетел
func _homeward(b: Dictionary, dt: float) -> bool:
	if b.turn > 0.0:
		b.turn -= dt
		if b.turn <= 0.0:
			b.hits.clear()
		return true
	b.life = 1.0
	b.pierce = 99
	var p = players.get(b.owner)
	if p == null or p.zone != b.zone:
		return false
	var d: Vector2 = p.pos - b.pos
	b["gone"] = b.get("gone", 0.0) + dt
	b.vel = d.normalized() * (17.0 + b.gone * 12.0)
	return d.length() > 0.7 and b.gone < 4.0


## Воронка затягивает всё, что рядом
func _suck(b: Dictionary, dt: float) -> void:
	for e in enemies:
		var d: Vector2 = b.pos - e.pos
		if e.zone == b.zone and e.hp > 0.0 and e.state != 1 and d.length() < b.well and d.length() > 0.3 and not Defs.ENEMIES[e.type].has("still"):
			var k := 0.25 if Defs.ENEMIES[e.type].get("boss", false) else 1.0
			e.pos = _move(e.pos, d.normalized() * minf(d.length(), 8.0 * k * dt), e.zone, Defs.ENEMIES[e.type].r, Defs.ENEMIES[e.type].get("fly", false))


## Попадание по врагу с учётом крита и модуля оружия
func _strike(e: Dictionary, dmg: float, src: int, kb: Vector2, mod := -1, cold := false) -> void:
	dmg = _crit(src, dmg)
	_hurt_enemy(e, dmg, src, kb)
	match mod:
		0: e.burn = 3.0
		1: e.cold = maxf(e.cold, 1.6)
		2:
			var p = players.get(src)
			if p != null and p.state == 0:
				p.hp = minf(p.maxhp, p.hp + dmg * 0.04)
	if cold:
		e.cold = 1.6
	var who = players.get(src)
	if who != null and rk(who, "arc") > 0 and rng.randf() < 0.05 * rk(who, "arc"):
		var pts := PackedFloat32Array([e.pos.x, e.pos.y])
		for o in enemies:
			if pts.size() < 6 and o != e and o.zone == e.zone and o.hp > 0.0 and o.state != 1 and o.pos.distance_to(e.pos) < 5.0:
				_hurt_enemy(o, maxf(12.0, dmg * 0.6), src)
				pts.append_array([o.pos.x, o.pos.y])
		if pts.size() > 2:
			_ev({"type": "zap", "x": e.pos.x, "y": e.pos.y, "z": e.zone, "p": pts})


## Плазмопила: дуга перед собой
func _saw(p: Dictionary, dir: Vector2, r: float, dmg: float, mod: int) -> void:
	_ev({"type": "slash", "x": p.pos.x, "y": p.pos.y, "z": p.zone, "a": dir.angle(), "r": r})
	for e in enemies:
		if e.zone != p.zone or e.hp <= 0.0 or e.state == 1:
			continue
		var d: Vector2 = e.pos - p.pos
		if d.length() < r + Defs.ENEMIES[e.type].r and (d.length() < 0.8 or absf(d.angle_to(dir)) < 0.95) and _los(p.zone, p.pos, e.pos):
			_strike(e, dmg, p.id, dir * 4.0, mod)
	if mode == "pvp":
		for q in players.values():
			if q != p and q.state == 0 and q.zone == p.zone and q.pos.distance_to(p.pos) < r + 0.3 and absf((q.pos - p.pos).angle_to(dir)) < 0.95:
				_hurt_player(q, dmg * 0.6)
	var seen := {}
	for i in range(1, 9):
		var c := Vector2i((p.pos + dir * r * i / 8.0).floor())
		if not seen.has(c):
			seen[c] = true
			_hit_tile(p.zone, c.x, c.y, dmg)
			if maps[p.zone].flags(c.x, c.y) & Defs.F_OPAQUE:
				break


## Молния: бьёт ближайшего к прицелу и прыгает дальше
func _chain(p: Dictionary, o: Vector2, dir: Vector2, r: float, dmg: float, jumps: int, mod: int) -> void:
	var pts := PackedFloat32Array([o.x, o.y])
	var hit := []
	var from := o
	for j in jumps:
		var best = null
		var bd := 1e9
		for e in enemies:
			if e.zone != p.zone or e.hp <= 0.0 or e.state == 1 or hit.has(e.id):
				continue
			var d: Vector2 = e.pos - from
			var l := d.length()
			if l > (r if j == 0 else 4.8) or (j == 0 and l > 1.0 and absf(d.angle_to(dir)) > 0.45):
				continue
			if l < bd and _los(p.zone, from, e.pos):
				bd = l
				best = e
		if best == null:
			break
		hit.append(best.id)
		_strike(best, dmg * pow(0.85, j), p.id, dir, mod)
		from = best.pos
		pts.append_array([from.x, from.y])
	if hit.is_empty():
		var end := o
		for i in int(r * 0.6 / 0.4):
			var q := end + dir * 0.4
			if maps[p.zone].flags(floori(q.x), floori(q.y)) & Defs.F_OPAQUE:
				_hit_tile(p.zone, floori(q.x), floori(q.y), dmg)
				break
			end = q
			if mode == "pvp":
				for m in players.values():
					if m != p and m.state == 0 and m.zone == p.zone and m.pos.distance_to(end) < 0.7 and not hit.has(-m.id):
						hit.append(-m.id)
						_hurt_player(m, dmg * 0.6)
		pts.append_array([end.x, end.y])
	_ev({"type": "zap", "x": o.x, "y": o.y, "z": p.zone, "p": pts})


## Навык «Грозовой купол»
func _zap_dome(p: Dictionary, dt: float) -> void:
	p.zap_t -= dt
	if p.zap_t > 0.0:
		return
	p.zap_t = 0.45
	var n := 0
	for e in enemies:
		if n < 3 and e.zone == p.zone and e.hp > 0.0 and e.state != 1 and e.pos.distance_to(p.pos) < 4.2:
			n += 1
			_hurt_enemy(e, 10.0 * rk(p, "zap"), p.id, (e.pos - p.pos).normalized() * 2.0)
			_ev({"type": "zap", "x": p.pos.x, "y": p.pos.y, "z": p.zone, "p": PackedFloat32Array([p.pos.x, p.pos.y - 0.4, e.pos.x, e.pos.y])})


## Взрыв от оружия игрока: своих не ранит
func _blast(pos: Vector2, zone: int, r: float, dmg: float, src: int, mod := -1) -> void:
	_ev({"type": "boom", "x": pos.x, "y": pos.y, "z": zone, "r": r})
	for e in enemies:
		if e.zone == zone and e.hp > 0.0 and e.state != 1:
			var d: float = maxf(0.0, e.pos.distance_to(pos) - Defs.ENEMIES[e.type].r)
			if d < r:
				_strike(e, dmg * (1.0 - 0.5 * d / r), src, (e.pos - pos).normalized() * 5.0, mod)
	if mode == "pvp":
		for q in players.values():
			if q.id != src and q.state == 0 and q.zone == zone and q.pos.distance_to(pos) < r:
				_hurt_player(q, dmg * 0.5)
	var c := Vector2i(pos.floor())
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_hit_tile(zone, c.x + dx, c.y + dy, dmg)


func _crit(owner: int, dmg: float) -> float:
	var p = players.get(owner)
	if p != null and rng.randf() < 0.07 * rk(p, "crit"):
		return dmg * 2.5
	return dmg


func _beam(p: Dictionary, o: Vector2, dir: Vector2, length: float, dmg: float, pierce: int, kind: int, mod := -1) -> void:
	var g: Grid = maps[p.zone]
	var pos := o
	var end := o
	var hit: Array = []
	var n := int(length / 0.25)
	var stop := false
	for i in n:
		pos += dir * 0.25
		var cx := floori(pos.x)
		var cy := floori(pos.y)
		if not g.inb(cx, cy) or g.flags(cx, cy) & Defs.F_OPAQUE:
			_hit_tile(p.zone, cx, cy, dmg)
			break
		end = pos
		for e in _near(p.zone, pos):
			if e.hp <= 0.0 or e.state == 1 or hit.has(e.id):
				continue
			if pos.distance_to(e.pos) < Defs.ENEMIES[e.type].r + 0.3:
				hit.append(e.id)
				_strike(e, dmg, p.id, dir * 2.0, mod)
				if hit.size() > pierce:
					stop = true
					break
		if not stop and mode == "pvp":
			for q in players.values():
				if q != p and q.state == 0 and q.zone == p.zone and pos.distance_to(q.pos) < 0.45 and not hit.has(-q.id):
					hit.append(-q.id)
					_hurt_player(q, dmg * 0.6)
		if stop:
			break
	_ev({"type": "beam", "x": o.x, "y": o.y, "x1": end.x, "y1": end.y, "z": p.zone, "k": kind})


func _drone(p: Dictionary, dt: float) -> void:
	var off := Vector2(cos(time * 1.6 + p.id), sin(time * 1.6 + p.id)) * 1.6
	p.dpos = p.dpos.lerp(p.pos + off, minf(1.0, dt * 5.0))
	p.dcd -= dt
	if p.dcd > 0.0:
		return
	var r := up(p, "drone")
	var t = _nearest_enemy(p.zone, p.dpos, 8.0)
	if t == null:
		p.dcd = 0.2
		return
	var dir: Vector2 = (t.pos - p.dpos).normalized()
	bullets.append({"pos": p.dpos, "vel": dir * 24.0, "life": 0.5, "dmg": 6.0 * (1.0 + 0.4 * r), "owner": p.id, "team": 0,
		"zone": p.zone, "pierce": 0, "kind": 6, "hits": [], "ign": false})
	p.dcd = 1.0 / (2.0 * (1.0 + 0.5 * r))


func _nearest_enemy(zone: int, pos: Vector2, maxd: float):
	var best = null
	var bd := maxd
	for e in enemies:
		if e.zone != zone or e.state == 1 or e.hp <= 0.0:
			continue
		var d: float = e.pos.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	return best


func _nearest_player(zone: int, pos: Vector2):
	var best = null
	var bd := 1e9
	for p in players.values():
		if p.state != 0 or p.zone != zone or p.get("aboard", false):
			continue
		var d: float = p.pos.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = p
	return best


# ------------------------------------------------------------------ постройки

func _structs(dt: float) -> void:
	for s in structs:
		if s.type == 2:
			s.life -= dt
			if s.life <= 0.0:
				s.hp = 0.0
			continue
		if s.type != 1:
			continue
		s.cd -= dt
		if s.cd > 0.0:
			continue
		var t = _nearest_enemy(s.zone, s.pos, 9.0)
		if t == null:
			s.cd = 0.25
			continue
		var dir: Vector2 = (t.pos - s.pos).normalized()
		s.ang = dir.angle()
		var owner = players.get(s.owner)
		var b := rk(owner, "build") if owner != null else 0
		bullets.append({"pos": s.pos + dir * 0.5, "vel": dir * 26.0, "life": 0.5, "dmg": 7.0 * (1.0 + 0.3 * b) * (1.0 + 0.01 * Ship.power(hull, 4)) * (1.0 + (0.2 * rk(owner, "hive") if owner != null else 0.0)), "owner": s.owner,
			"team": 0, "zone": s.zone, "pierce": 0, "kind": 5, "hits": [], "ign": false})
		s.cd = 1.0 / 3.0


func _hurt_struct(s: Dictionary, amt: float) -> void:
	var was: float = s.hp
	s.hp -= amt
	if was > 0.0 and s.hp <= 0.0:
		_ev({"type": "wallbreak", "x": s.pos.x, "y": s.pos.y, "z": s.zone})


## Удар монстра по постройке; навык «Заземление» бьёт в ответ
func _gnaw(e: Dictionary, s: Dictionary, amt: float) -> void:
	_ev({"type": "gnaw", "x": s.pos.x, "y": s.pos.y, "z": s.zone})
	_hurt_struct(s, amt)
	var o = players.get(s.owner)
	if o != null and rk(o, "ground") > 0:
		_hurt_enemy(e, 8.0 * rk(o, "ground"), o.id)
		_ev({"type": "zap", "x": s.pos.x, "y": s.pos.y, "z": s.zone, "p": PackedFloat32Array([s.pos.x, s.pos.y, e.pos.x, e.pos.y])})


# ------------------------------------------------------------------ враги

func _build_hash() -> void:
	ehash.clear()
	for e in enemies:
		var cx := floori(e.pos.x)
		var cy := floori(e.pos.y)
		if Defs.ENEMIES[e.type].get("boss", false):
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					_hash_add(_k(e.zone, cx + dx, cy + dy), e)
		else:
			_hash_add(_k(e.zone, cx, cy), e)


func _hash_add(k: int, e: Dictionary) -> void:
	var a = ehash.get(k)
	if a == null:
		ehash[k] = [e]
	else:
		a.append(e)


func _near(zone: int, pos: Vector2) -> Array:
	var res := []
	var cx := floori(pos.x)
	var cy := floori(pos.y)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var a = ehash.get(_k(zone, cx + dx, cy + dy))
			if a != null:
				res.append_array(a)
	return res


func _flow(dt: float) -> void:
	flow_t -= dt
	if flow_t > 0.0:
		return
	flow_t = 0.35
	flows.clear()
	for p in players.values():
		if p.state == 0:
			flows[p.id] = _bfs(p)
	if camp.defended():
		flows[-1] = _bfs(camp.pad_zone)


func _bfs(p: Dictionary) -> Dictionary:
	var n := FR * 2 + 1
	var ox := floori(p.pos.x) - FR
	var oy := floori(p.pos.y) - FR
	var dist := PackedInt32Array()
	dist.resize(n * n)
	dist.fill(-1)
	var g: Grid = maps[p.zone]
	var q := PackedInt32Array()
	q.resize(n * n)
	var head := 0
	var tail := 0
	var s := FR * n + FR
	dist[s] = 0
	q[0] = s
	tail = 1
	var zk: int = p.zone * 262144
	# клетки с постройками встают во вторую очередь: их проще обойти, чем грызть, но если обход длинный — грызут
	# начатую стену доламывают: чем сильнее побита, тем короче кажется путь через неё
	var wall := PackedInt32Array()
	var wh := 0
	while head < tail or wh < wall.size():
		var c: int
		if wh < wall.size() and (head >= tail or dist[q[head]] >= wall[wh + 1]):
			c = wall[wh]
			dist[c] = wall[wh + 1]
			wh += 2
		else:
			c = q[head]
			head += 1
		var cx := c % n
		var cy := c / n
		var cd := dist[c] + 1
		for dir in 4:
			var nx: int = cx + DX4[dir]
			var ny: int = cy + DY4[dir]
			if nx < 0 or ny < 0 or nx >= n or ny >= n:
				continue
			var ni := ny * n + nx
			if dist[ni] != -1:
				continue
			var wx := ox + nx
			var wy := oy + ny
			if wx < 0 or wy < 0 or wx >= g.w or wy >= g.h or (Defs.TILES[g.t[wy * g.w + wx]][3] & Defs.F_SOLID):
				dist[ni] = -2
				continue
			var st = struct_map.get(zk + wy * 512 + wx)
			if st != null:
				dist[ni] = -3
				var far := cd + (WALL_COST if st.hp >= st.maxhp else 1 + int(5.0 * st.hp / st.maxhp))
				var at := wall.size()
				while at > wh and wall[at - 1] > far:
					at -= 2
				wall.insert(at, far)
				wall.insert(at, ni)
				continue
			dist[ni] = cd
			q[tail] = ni
			tail += 1
	return {"ox": ox, "oy": oy, "n": n, "dist": dist}


func _dir_to(e: Dictionary, tp: Vector2, fid: int) -> Vector2:
	var direct: Vector2 = (tp - e.pos).normalized()
	var f = flows.get(fid)
	if f == null:
		return direct
	var n: int = f.n
	var ex := floori(e.pos.x)
	var ey := floori(e.pos.y)
	var cx: int = ex - f.ox
	var cy: int = ey - f.oy
	if cx < 1 or cy < 1 or cx >= n - 1 or cy >= n - 1:
		return direct
	var dist: PackedInt32Array = f.dist
	var cur := dist[cy * n + cx]
	if cur <= 1:
		return direct
	var best := cur
	var bx := 0
	var by := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var v := dist[(cy + dy) * n + cx + dx]
			if v < 0:
				continue
			if dx != 0 and dy != 0 and (dist[cy * n + cx + dx] < 0 or dist[(cy + dy) * n + cx] < 0):
				continue
			if v < best:
				best = v
				bx = dx
				by = dy
	if best == cur:
		return direct
	return (Vector2(ex + bx + 0.5, ey + by + 0.5) - e.pos).normalized()


func _move(pos: Vector2, v: Vector2, zone: int, r: float, fly: bool, swim := false) -> Vector2:
	var np := pos
	var tx := Vector2(pos.x + v.x, pos.y)
	if not _blocked(zone, tx, r, fly, swim):
		np.x = tx.x
	var ty := Vector2(np.x, pos.y + v.y)
	if not _blocked(zone, ty, r, fly, swim):
		np.y = ty.y
	return np


## Шаг игрока: скользит вдоль стен и огибает углы. Общий для хоста и для предсказания у гостя.
## structs — занятые постройками клетки (ключ _k)
static func slide(g: Grid, structs: Dictionary, zone: int, pos: Vector2, v: Vector2) -> Vector2:
	const R := 0.3
	# из клетки, которую уже задеваем, можно выйти, но не зайти в неё глубже: иначе проходишь сквозь стену
	var free := _sunk(g, structs, zone, pos, R) + 0.0005
	var n := maxi(1, ceili(v.length() / 0.2))
	var st := v / n
	for i in n:
		for ax in 2:
			var d := Vector2(st.x, 0) if ax == 0 else Vector2(0, st.y)
			if d == Vector2.ZERO:
				continue
			if _sunk(g, structs, zone, pos + d, R) <= free:
				pos += d
				continue
			# упёрлись самым краем: чуть сдвигаемся вбок, чтобы не цепляться за угол
			var side := Vector2(0, 1) if ax == 0 else Vector2(1, 0)
			if absf(v.dot(side)) > 0.4 * d.length() * n:
				continue
			for s in [0.24, -0.24]:
				if _sunk(g, structs, zone, pos + d + side * s, R) <= free and _sunk(g, structs, zone, pos + side * s, R) <= free:
					pos += side * signf(s) * minf(0.24, d.length() * 0.8)
					break
	return pos


## Насколько глубоко квадрат игрока сидит в препятствиях: 0 — свободен
static func _sunk(g: Grid, structs: Dictionary, zone: int, p: Vector2, r: float) -> float:
	var deep := 0.0
	for c in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var q := Vector2i((p + c).floor())
		if q.x < 1 or q.y < 1 or q.x >= g.w - 1 or q.y >= g.h - 1:
			return 9.0
		if Defs.TILES[g.t[q.y * g.w + q.x]][3] & Defs.F_SOLID or structs.has(_k(zone, q.x, q.y)):
			deep = maxf(deep, minf(minf(p.x + r, q.x + 1.0) - maxf(p.x - r, q.x), minf(p.y + r, q.y + 1.0) - maxf(p.y - r, q.y)))
	return deep


func _blocked(zone: int, p: Vector2, r: float, fly: bool, swim := false) -> bool:
	var g: Grid = maps[zone]
	for corner in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var cx := floori(p.x + corner.x)
		var cy := floori(p.y + corner.y)
		if cx < 1 or cy < 1 or cx >= g.w - 1 or cy >= g.h - 1:
			return true
		if fly:
			continue
		var fl: int = Defs.TILES[g.t[cy * g.w + cx]][3]
		if fl & Defs.F_SOLID and not (swim and fl & Defs.F_WATER):
			return true
		if struct_map.has(_k(zone, cx, cy)):
			return true
	return false


func _hurt_enemy(e: Dictionary, amt: float, src: int, kb := Vector2.ZERO) -> void:
	if e.hp <= 0.0 or e.state == 1:
		return
	var who = players.get(src) if src != 0 else null
	if e.get("ward", 0.0) > 0.0:
		amt *= 0.45
	if e.get("guard", false):
		amt *= 0.04       # щит держат тотемы
	if kb != Vector2.ZERO and Defs.ENEMIES[e.type].has("shell") and kb.dot(e.get("face", Vector2.ZERO)) < 0.0:
		amt *= 0.25       # в лоб панцирь почти не пробить: заходи сбоку
		_ev({"type": "spark", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
	if who != null:
		if e.hp < e.maxhp * 0.34:
			amt *= 1.0 + 0.10 * rk(who, "exec")
		if e.burn > 0.0:
			amt *= 1.0 + 0.12 * rk(who, "ember")
		if e.elite > 0 or Defs.ENEMIES[e.type].get("boss", false):
			amt *= 1.0 + 0.08 * rk(who, "giant")
	e.hp -= amt
	e.hit = 0.12
	if src != 0:
		e.last = src
	if kb != Vector2.ZERO and not Defs.ENEMIES[e.type].get("boss", false) and not Defs.ENEMIES[e.type].has("still"):
		e.kb += kb


func _enemies(dt: float) -> void:
	for e in enemies:
		if e.hp <= 0.0:
			continue
		var d: Dictionary = Defs.ENEMIES[e.type]
		var fly: bool = d.get("fly", false)
		e.t += dt
		e.hit = maxf(0.0, e.hit - dt)
		e.cd -= dt
		e.haste = maxf(0.0, e.haste - dt)
		e.cold = maxf(0.0, e.cold - dt)
		var spd: float = e.spd * (1.4 if e.haste > 0.0 else 1.0) * (0.5 if e.cold > 0.0 else 1.0)
		if d.has("aura") or d.has("brood") or d.has("heat") or d.has("ward"):
			_special(e, d, dt)
		var tw: String = Defs.TWIST[camp.planet] if e.type < 6 else ""
		e["ward"] = maxf(0.0, e.get("ward", 0.0) - dt)
		if e.burn > 0.0:
			e.burn -= dt
			if tw != "ember":
				_hurt_enemy(e, 5.0 * dt, 0)
		if tw == "regen":
			e["calm"] = 0.0 if e.hit > 0.0 else e.get("calm", 0.0) + dt
			if e.calm > 2.5 and e.hp < e.maxhp:
				e.hp = minf(e.maxhp, e.hp + e.maxhp * 0.06 * dt)
		if d.has("still"):
			continue
		if e.get("reel", 0.0) > 0.0:
			e.reel -= dt
			e.pos = _move(e.pos, e.reel_v * dt, e.zone, d.r, fly)
			e.cd = maxf(e.cd, 0.4)
		if e.kb.length() > 0.05:
			e.pos = _move(e.pos, e.kb * dt, e.zone, d.r, fly)
			e.kb *= pow(0.02, dt)
		var tgt = _nearest_player(e.zone, e.pos)
		if e.goal and camp.defended() and (tgt == null or tgt.pos.distance_to(e.pos) > 6.0):
			tgt = camp.pad_zone
		tgt = camp.quest.bait(e, tgt)
		if e.asleep and tgt != null:
			# сторож дремлет, пока не подойдут или не ранят
			if tgt.pos.distance_to(e.pos) < 12.0 or e.hp < e.maxhp:
				e.asleep = false
			else:
				tgt = null
		if tgt == null:
			# бродит
			if rng.randf() < dt * 0.5:
				e.wander = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			e.pos = _move(e.pos, e.wander * spd * 0.25 * dt, e.zone, d.r, fly)
			continue
		var to: Vector2 = tgt.pos - e.pos
		var dist := to.length()
		if tgt.id == -1:
			dist = maxf(0.0, dist - 2.2)
		if d.get("boss", false):
			Bosses.step(self, e, tgt, dist, dt)
			continue
		if e.state == 1:
			# под землёй: движется сквозь всё
			e.pos = _move(e.pos, to.normalized() * spd * 0.85 * dt, e.zone, d.r, true)
			if dist < 2.3:
				e.state = 0
				e.surf = 6.0
				_ev({"type": "dust", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
			continue
		if d.get("burrow", false):
			e.surf -= dt
			if e.surf <= 0.0 and dist > 5.0:
				e.state = 1
		if _trick(e, d, tgt, to, dist, spd, dt):
			continue
		if d.get("ranged", false) and dist < (11.0 if d.has("lob") else 8.0) and (d.has("lob") or _los(e.zone, e.pos, tgt.pos)):
			if dist < 4.0:
				e.pos = _move(e.pos, -to.normalized() * spd * 0.7 * dt, e.zone, d.r, fly)
			else:
				var side := Vector2(-to.y, to.x).normalized() * sin(e.t * 1.3)
				e.pos = _move(e.pos, side * spd * 0.4 * dt, e.zone, d.r, fly)
			if e.cd <= 0.0:
				var lead: Vector2 = tgt.pos + tgt.inp.mv * 1.2 * (dist / 12.0)
				var sd: Vector2 = (lead - e.pos).normalized()
				if d.has("lob"):
					# навесом: через стены, прямо под ноги
					var at: Vector2 = tgt.pos + tgt.inp.mv * 1.6 + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
					warn(at, e.zone, d.lob, 1.05, e.dmg, d.get("inflict", []), 1.5)
					e.cd = 3.0
					continue
				var vol: int = d.get("volley", 1)
				for i in vol:
					var v := sd.rotated((i - (vol - 1) * 0.5) * 0.20)
					bullets.append({"pos": e.pos + v * 0.4, "vel": v * 12.0, "life": 1.0, "dmg": e.dmg, "owner": 0, "team": 1,
						"zone": e.zone, "pierce": 0, "kind": 4, "hits": [], "ign": false, "inflict": d.get("inflict", [])})
				e.cd = 1.7 if vol == 1 else 2.4
			continue
		var dir := _dir_to(e, tgt.pos, tgt.id)
		dir = _wits(e, d, tgt, to, dist, dir, dt)
		if fly:
			dir = dir.rotated(sin(e.t * 3.0 + e.id) * 0.5)
		var g: Grid = maps[e.zone]
		var here := g.at(floori(e.pos.x), floori(e.pos.y))
		var tm: float = Defs.TILES[here][4]
		if tw == "swim":
			var nxt := e.pos + to.normalized() * 0.9 as Vector2
			if here == Defs.T.SHALLOW or (g.flags(floori(e.pos.x), floori(e.pos.y)) | g.flags(floori(nxt.x), floori(nxt.y))) & Defs.F_WATER:
				dir = to.normalized()
				tm = 1.3
		if tm <= 0.0 or fly:
			tm = 1.0
		if d.has("shell"):
			e["face"] = e.get("face", dir).lerp(dir, minf(1.0, dt * 2.5))
		var old: Vector2 = e.pos
		e.pos = _move(e.pos, dir * spd * tm * dt, e.zone, d.r, fly, tw == "swim")
		# раздвигаемся с соседями
		if not fly:
			var a = ehash.get(_k(e.zone, floori(e.pos.x), floori(e.pos.y)))
			if a != null and a.size() > 1:
				for o in a:
					if o == e or o.state == 1:
						continue
					var dv: Vector2 = e.pos - o.pos
					var l := dv.length()
					if l < 0.55 and l > 0.001:
						e.pos = _move(e.pos, dv / l * (0.55 - l) * 0.5, e.zone, d.r, false)
		var moved: float = (e.pos - old).length()
		if moved < spd * dt * 0.3:
			e.stuck += dt
		else:
			e.stuck = 0.0
		# атака построек, если упёрлись
		if e.stuck > 0.3 and e.cd <= 0.0:
			var ahead: Vector2 = e.pos + dir * (d.r + 0.6)
			var s = struct_map.get(_k(e.zone, floori(ahead.x), floori(ahead.y)))
			if s == null:
				# упёрся в угол: берётся за ближайшую постройку сбоку
				for o in [Vector2(dir.x, 0), Vector2(0, dir.y)]:
					var q: Vector2 = e.pos + (o.normalized() if o.length() > 0.05 else Vector2.ZERO) * (d.r + 0.6)
					if s == null:
						s = struct_map.get(_k(e.zone, floori(q.x), floori(q.y)))
			if s != null and d.get("boom", false):
				e.exploded = true
				e.hp = 0.0
				_explode(e.pos, e.zone, 2.6, e.dmg)
			elif s != null:
				_gnaw(e, s, e.dmg * d.get("sdmg", 1.0))
				e.cd = 0.9
				_ev({"type": "hit", "x": s.pos.x, "y": s.pos.y, "z": e.zone})
		# атака игрока
		if dist < d.r + 0.6:
			if d.get("boom", false):
				e.exploded = true
				e.hp = 0.0
				_explode(e.pos, e.zone, 2.6, e.dmg)
			elif e.cd <= 0.0:
				_hurt_player(tgt, e.dmg)
				e.cd = 0.85
				if tgt.id > 0 and rk(tgt, "icearm") > 0:
					e.cold = maxf(e.cold, 1.0 * rk(tgt, "icearm"))
				if tgt.id > 0 and rk(tgt, "thorn") > 0:
					_hurt_enemy(e, 10.0 * rk(tgt, "thorn"), tgt.id)
				if d.has("inflict") and tgt.id != -1:
					inflict(tgt, d.inflict[0], d.inflict[1])
				if tw == "chill" and tgt.id != -1:
					inflict(tgt, "slow", 0.8)
				if e.elite == 3 or d.has("leech"):
					e.hp = minf(e.maxhp, e.hp + e.dmg * 2.0)
				if tw == "thirst":
					e.hp = minf(e.maxhp, e.hp + e.maxhp * 0.25)
					e.haste = 1.6


## Соображалка: грызут турель под боком, окружают, а не бегут цепочкой, уходят с линии огня
func _wits(e: Dictionary, d: Dictionary, tgt: Dictionary, to: Vector2, dist: float, dir: Vector2, dt: float) -> Vector2:
	e["wit"] = e.get("wit", rng.randf() * 0.5) - dt
	if e.wit <= 0.0:
		e.wit = 0.5
		e["gun"] = null
		if dist > 6.0 and not d.get("fly", false):
			for s in structs:
				if s.type == 1 and s.zone == e.zone and s.hp > 0.0 and s.pos.distance_to(e.pos) < 5.0 and _los(e.zone, e.pos, s.pos):
					e.gun = s
					break
	var gun = e.get("gun")
	if gun != null and gun.hp > 0.0:
		return (gun.pos - e.pos).normalized()
	if tgt.id <= 0:
		return dir
	if dist > 2.6 and dist < 9.0 and dir.dot(to.normalized()) > 0.95:
		# треть стаи заходит слева, треть справа
		var side: int = int(e.id) % 3 - 1
		dir = dir.rotated(side * 0.62 * clampf((dist - 2.6) / 3.0, 0.0, 1.0))
	if e.get("dodge", 0.0) > 0.0:
		e.dodge -= dt
		return dir.rotated(1.25 * e.dside)
	if d.spd > 3.2 and dist > 3.5 and dist < 11.0 and tgt.inp.fire and rng.randf() < 1.1 * dt:
		var aim: Vector2 = tgt.inp.aim - tgt.pos
		if aim.length() > 0.1 and aim.normalized().dot(-to.normalized()) > 0.96:
			e["dodge"] = 0.35
			e["dside"] = 1.0 if rng.randf() < 0.5 else -1.0
	return dir


## Приёмы местных зверей: прыжок, скачок, рывок-таран, язык. true — ход потрачен
func _trick(e: Dictionary, d: Dictionary, tgt: Dictionary, to: Vector2, dist: float, spd: float, dt: float) -> bool:
	if not (d.has("leap") or d.has("blink") or d.has("ram") or d.has("pull")):
		return false
	var man: bool = tgt.id > 0
	var dir := to.normalized()
	e["tr"] = e.get("tr", rng.randf_range(0.5, 2.0)) - dt
	if d.has("leap"):
		var fl: float = e.get("fl", 0.0)
		if fl > 0.0:
			e.fl = fl - dt
			e.pos = e.from.lerp(e.to, clampf(1.0 - e.fl / 0.8, 0.0, 1.0))
			return true
		if man and dist > 2.6 and dist < 8.5 and e.tr <= 0.0:
			var at: Vector2 = tgt.pos + tgt.inp.mv * 1.4
			e.tr = 4.2
			if not _blocked(e.zone, at, d.r, false):
				e["fl"] = 0.8
				e["from"] = e.pos
				e["to"] = at
				e.cd = maxf(e.cd, 1.4)
				warn(at, e.zone, 1.7, 0.8, e.dmg, d.inflict, 2.0)
				return true
	elif d.has("blink"):
		if dist > 3.0 and dist < 13.0 and e.tr <= 0.0:
			e.tr = rng.randf_range(1.8, 2.8)
			var at: Vector2 = e.pos + dir.rotated(rng.randf_range(-0.7, 0.7)) * minf(4.2, dist - 0.8)
			if not _blocked(e.zone, at, d.r, false):
				_ev({"type": "zap", "x": e.pos.x, "y": e.pos.y, "z": e.zone, "p": PackedFloat32Array([e.pos.x, e.pos.y, at.x, at.y])})
				e.pos = at
				return true
	elif d.has("ram"):
		if e.charge > 0.0:
			e.charge -= dt
			var was: Vector2 = e.pos
			e.pos = _move(e.pos, e.dir * spd * 4.6 * dt, e.zone, d.r, false)
			if man and dist < d.r + 0.7 and e.cd <= 0.0:
				_hurt_player(tgt, e.dmg * 1.5)
				e.cd = 1.0
				e.charge = 0.0
			if (e.pos - was).length() < spd * dt:
				var hit = struct_map.get(_k(e.zone, floori(e.pos.x + e.dir.x * 1.2), floori(e.pos.y + e.dir.y * 1.2)))
				if hit != null:
					_gnaw(e, hit, e.dmg * 6.0)
				_ev({"type": "dust", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
				e.charge = 0.0
			return true
		if e.get("wind", 0.0) > 0.0:
			# замирает и роет землю: успей отскочить
			e.wind -= dt
			if e.wind <= 0.0:
				e.charge = 0.8
				e.dir = dir
				_ev({"type": "dash", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
			return true
		if dist > 2.5 and dist < 9.0 and e.tr <= 0.0 and _los(e.zone, e.pos, tgt.pos):
			e.tr = 5.0
			e["wind"] = 0.6
			return true
	elif man and dist > 2.0 and dist < 8.0 and e.tr <= 0.0 and _los(e.zone, e.pos, tgt.pos):
		e.tr = 4.0
		tug(tgt, e.pos, 0.7, 7.5)
	return false


## Тянет игрока к точке; щит и рывок спасают
func tug(p: Dictionary, to: Vector2, sec: float, v: float) -> void:
	if p.id <= 0 or p.shield_t > 0.0 or p.dash_t > 0.0:
		return
	p["pull_t"] = sec
	p["pull_to"] = to
	p["pull_v"] = v
	_ev({"type": "zap", "x": p.pos.x, "y": p.pos.y, "z": p.zone, "p": PackedFloat32Array([to.x, to.y, p.pos.x, p.pos.y])})


## Особые способности: вожак ускоряет стаю, матка лечит и рожает, голем обжигает рядом
func _special(e: Dictionary, d: Dictionary, dt: float) -> void:
	e.sp_t -= dt
	if e.sp_t > 0.0:
		return
	e.sp_t = 0.5
	if d.has("heat"):
		for p in players.values():
			if p.zone == e.zone and p.state == 0 and p.pos.distance_to(e.pos) < 2.6:
				inflict(p, "burn", 1.2)
		return
	for o in enemies:
		if o != e and o.zone == e.zone and o.hp > 0.0 and o.pos.distance_to(e.pos) < 7.0:
			if d.has("aura"):
				o.haste = 0.8
			elif d.has("ward"):
				if not Defs.ENEMIES[o.type].has("ward"):
					o["ward"] = 0.8
			else:
				o.hp = minf(o.maxhp, o.hp + 4.0)
	if d.has("brood"):
		e.t2 = e.get("t2", 0.0) + 0.5
		if e.t2 >= 6.0 and enemies.size() < 110:
			e.t2 = 0.0
			_births.append([e.pos, e.zone])


## Что зверь делает, умирая: у обычных — по планете, у пузырника и рядом со сшивателем — своё
func _last_gasp(e: Dictionary, d: Dictionary) -> void:
	if d.has("split"):
		for i in int(d.split):
			_births.append([e.pos + Vector2.from_angle(TAU * i / d.split) * 0.5, e.zone, 0])
	if d.get("boss", false) or d.has("still"):
		return
	for o in enemies:
		if Defs.ENEMIES[o.type].has("raise") and o != e and o.hp > 0.0 and o.zone == e.zone and o.pos.distance_to(e.pos) < 9.0 and time >= o.get("sew", 0.0) and not e.has("sewn") and enemies.size() < 110:
			o["sew"] = time + 1.6
			_births.append([e.pos, e.zone, 0, true])
			_ev({"type": "zap", "x": o.pos.x, "y": o.pos.y, "z": e.zone, "p": PackedFloat32Array([o.pos.x, o.pos.y, e.pos.x, e.pos.y])})
			break
	var tw: String = Defs.TWIST[camp.planet] if e.type < 6 else ""
	if tw in ["ember", "spore", "static"]:
		for p in players.values():
			var far: float = p.pos.distance_to(e.pos)
			if p.zone != e.zone or p.get("aboard", false) or p.state != 0 or p.shield_t > 0.0 or p.dash_t > 0.0:
				continue
			if tw == "static" and far < 3.4:
				_hurt_player(p, 4.0 + 0.3 * threat())
				_ev({"type": "zap", "x": p.pos.x, "y": p.pos.y, "z": p.zone, "p": PackedFloat32Array([e.pos.x, e.pos.y, p.pos.x, p.pos.y])})
			elif tw != "static" and far < 1.9:
				inflict(p, "burn" if tw == "ember" else "poison", 1.6 if tw == "ember" else 2.4)


func _los(zone: int, a: Vector2, b: Vector2) -> bool:
	return clear_line(maps[zone], a, b)


static func clear_line(g: Grid, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(d.length() / 0.5) + 1
	for i in range(1, n):
		var p := a + d * (float(i) / n)
		if g.flags(floori(p.x), floori(p.y)) & Defs.F_OPAQUE:
			return false
	return true


func _explode(pos: Vector2, zone: int, radius: float, dmg: float) -> void:
	_ev({"type": "boom", "x": pos.x, "y": pos.y, "z": zone, "r": radius})
	for e in enemies:
		if e.zone == zone and e.hp > 0.0:
			var d: float = e.pos.distance_to(pos)
			if d < radius:
				_hurt_enemy(e, dmg * 0.5 * (1.0 - d / (radius + 1.0)), 0, (e.pos - pos).normalized() * 6.0)
	for p in players.values():
		if p.zone == zone:
			var d: float = p.pos.distance_to(pos)
			if d < radius:
				_hurt_player(p, dmg * (1.0 - d / (radius + 1.0)))
	if zone == 0 and pos.distance_to(camp.pad) < radius + 1.5:
		camp.hurt_rocket(dmg * 0.5)
	for s in structs:
		if s.zone == zone and s.pos.distance_to(pos) < radius:
			_hurt_struct(s, dmg * 1.5)
	var cx := floori(pos.x)
	var cy := floori(pos.y)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if rng.randf() < 0.5:
				_ignite(zone, cx + dx, cy + dy)
	if true:
		var rr := int(radius)
		for dy in range(-rr, rr + 1):
			for dx in range(-rr, rr + 1):
				if dx * dx + dy * dy <= radius * radius:
					_hit_tile(zone, cx + dx, cy + dy, dmg)


func _kill(e: Dictionary) -> void:
	var d: Dictionary = Defs.ENEMIES[e.type]
	if e.has("fake"):
		_ev({"type": "dust", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
		return
	kills += 1
	_last_gasp(e, d)
	if e.type == Defs.TOTEM:
		_ev({"type": "totem", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
	_ev({"type": "die", "x": e.pos.x, "y": e.pos.y, "z": e.zone, "t": e.type})
	var p = players.get(e.last)
	if p != null:
		p.kills += 1
		if rk(p, "thirst") > 0:
			p["thirst_t"] = 3.0
		if p.state == 0 and rk(p, "leech") > 0:
			p.hp = minf(p.maxhp, p.hp + rk(p, "leech"))
		if rng.randf() < 0.05 * rk(p, "forage"):
			_drop([4, 1], e.pos, e.zone, 60.0)
		if rk(p, "mycel") > 0:
			for m in players.values():
				if m.state == 0 and m.zone == e.zone and m.pos.distance_to(p.pos) < 12.0:
					m.hp = minf(m.maxhp, m.hp + 1.5 * rk(p, "mycel"))
		if not e.exploded and not d.get("boss", false) and rng.randf() < 0.07 * rk(p, "boom"):
			e.exploded = true
			_ev({"type": "boom", "x": e.pos.x, "y": e.pos.y, "z": e.zone, "r": 1.8})
			for o in enemies:
				if o != e and o.zone == e.zone and o.hp > 0.0 and o.pos.distance_to(e.pos) < 2.4:
					_hurt_enemy(o, 40.0, p.id)
		if not d.get("boss", false):
			gain_xp(p, d.xp)
	if d.has("shards"):
		for i in 9:
			var dv := Vector2.from_angle(TAU * i / 9.0 + e.t)
			bullets.append({"pos": e.pos + dv * 0.5, "vel": dv * 8.0, "life": 0.9, "dmg": e.dmg * 0.6, "owner": 0, "team": 1, "zone": e.zone, "pierce": 0, "kind": 8, "hits": [], "ign": false, "inflict": ["slow", 2.0]})
	if d.get("boom", false) and not e.exploded:
		e.exploded = true
		_explode(e.pos, e.zone, 2.0, e.dmg * 0.6)
	if e.has("twin") and paid_twin == e.twin:
		return       # обе половины пали разом: добыча уже выдана
	if d.get("boss", false) and e.has("twin") and enemies.any(func(o): return o != e and o.hp > 0.0 and o.get("twin", -1) == e.twin):
		_msg("Одна половина пала. Добей вторую, пока не срослась!", "ffe066")
		return
	if d.get("boss", false):
		paid_twin = e.get("twin", -1)
		bosses += 1
		_msg("ПОВЕРЖЕН: %s!" % d.name.to_upper(), "ffe066")
		for m in players.values():
			if mode == "coop" or m.id == e.last:
				gain_xp(m, d.xp)
		hap.boss_down(e)
		_drop([Defs.CORE, 2 if Defs.RAID_BOSS.has(e.type) else 1], e.pos + Vector2(0, 0.6), e.zone, -1.0)
		_drop([Defs.MOD0 + rng.randi() % 6, 1], e.pos + Vector2(1.0, 0.2), e.zone, -1.0)
		for i in 8:
			_drop(Loot.RUIN[2 + rng.randi() % 12], e.pos + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)), e.zone, -1.0)
		_drop([Defs.weapon_item(rng.randi_range(1, Defs.WEAPONS.size() - 1)), 1], e.pos, e.zone, -1.0)
		return
	var r := rng.randf()
	var life := 60.0
	if e.elite > 0:
		_drop([18, 1], e.pos, e.zone, 60.0)
		if rng.randf() < 0.16:
			_drop([Defs.MOD0 + rng.randi() % 6, 1], e.pos + Vector2(0.6, 0), e.zone, -1.0)
	if e.has("prize"):
		for q in [[Defs.MOD0 + rng.randi() % 6, 1], [7, 22], [Defs.weapon_item(rng.randi_range(1, Defs.WEAPONS.size() - 1)), 1]]:
			_drop(q, e.pos + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)), e.zone, -1.0)
	if r < 0.33:
		_drop([7, rng.randi_range(1, 3)], e.pos, e.zone, life)
	elif r < 0.45:
		var k := rng.randi_range(0, 3)
		_drop([k, [20, 4, 30, 8][k]], e.pos, e.zone, life)
	elif r < 0.51:
		_drop([4, 1], e.pos, e.zone, life)
	elif r < 0.55:
		_drop([5, 25], e.pos, e.zone, life)
	elif r < 0.59:
		_drop([6, 25], e.pos, e.zone, life)


# ------------------------------------------------------------------ пули

func _bullets(dt: float) -> void:
	var alive := []
	for b in bullets:
		b.life -= dt
		if b.has("back") and not _homeward(b, dt):
			continue
		if b.has("well"):
			_suck(b, dt)
		if b.life <= 0.0:
			if b.has("drop"):
				# долетела и легла: воронка крутится, мина ждёт
				b.life = b.drop
				b.erase("drop")
				b.vel = Vector2.ZERO
				b["lie"] = true
				alive.append(b)
				continue
			if b.has("pool"):
				_spill(b)
				continue
			if b.get("blast", 0.0) > 0.0:
				_blast(b.pos, b.zone, b.blast, b.dmg, b.owner, b.m)
			continue
		if b.get("home", 0.0) > 0.0:
			_steer(b, dt)
		var g: Grid = maps[b.zone]
		var steps := maxi(1, int(ceil(b.vel.length() * dt / 0.4)))
		var sv: Vector2 = b.vel * dt / steps
		var dead := false
		for s in steps:
			b.pos += sv
			var cx := floori(b.pos.x)
			var cy := floori(b.pos.y)
			if not g.inb(cx, cy):
				dead = true
				break
			var fl := g.flags(cx, cy)
			if fl & Defs.F_OPAQUE and b.get("back", false):
				if b.turn > 0.0:
					# упёрся — сразу назад; обратно летит поверх стен
					_hit_tile(b.zone, cx, cy, b.dmg)
					_ev({"type": "spark", "x": b.pos.x - sv.x, "y": b.pos.y - sv.y, "z": b.zone})
					b.pos -= sv
					b.turn = 0.0
					b.hits.clear()
					break
			elif fl & Defs.F_OPAQUE and (b.get("bounce", 0) > 0 or b.has("drop")):
				var was: Vector2 = b.pos - sv
				b.pos = was
				if b.has("drop"):
					b.life = 0.0
					break
				_hit_tile(b.zone, cx, cy, b.dmg)
				if g.flags(cx, floori(was.y)) & Defs.F_OPAQUE:
					b.vel.x = -b.vel.x
				if g.flags(floori(was.x), cy) & Defs.F_OPAQUE:
					b.vel.y = -b.vel.y
				if b.vel.normalized().dot(sv.normalized()) > 0.99:
					b.vel = -b.vel
				b.bounce -= 1
				b.dmg *= 1.15       # каждый отскок бьёт больнее
				b.hits.clear()
				_ev({"type": "spark", "x": was.x, "y": was.y, "z": b.zone})
				break
			elif fl & Defs.F_OPAQUE:
				if b.team == 0:
					_hit_tile(b.zone, cx, cy, b.dmg)
				elif b.zone == 0 and g.at(cx, cy) == Defs.T.ROCKET:
					camp.hurt_rocket(b.dmg)
				if b.ign and fl & Defs.F_FLAM:
					_ignite(b.zone, cx, cy)
				elif b.kind != 3:
					_ev({"type": "spark", "x": b.pos.x - sv.x, "y": b.pos.y - sv.y, "z": b.zone})
				dead = true
				break
			if b.ign and fl & Defs.F_FLAM and rng.randf() < 0.04:
				_ignite(b.zone, cx, cy)
			if b.team == 0 and not b.has("well") and not (b.kind == 20 and b.has("drop")):
				for e in _near(b.zone, b.pos):
					if e.hp <= 0.0 or e.state == 1 or b.hits.has(e.id):
						continue
					if b.pos.distance_to(e.pos) < Defs.ENEMIES[e.type].r + (0.9 if b.has("lie") else 0.25):
						if b.get("blast", 0.0) > 0.0 or b.has("pool"):
							dead = true
							break
						var push: Vector2 = b.vel.normalized() * 1.5
						if b.has("hook"):
							var own = players.get(b.owner)
							if own != null:
								# гарпун подтаскивает добычу вплотную
								var pull: Vector2 = own.pos - e.pos
								_ev({"type": "rope", "x": e.pos.x, "y": e.pos.y, "z": b.zone, "x1": own.pos.x, "y1": own.pos.y})
								if not Defs.ENEMIES[e.type].get("boss", false) and not Defs.ENEMIES[e.type].has("still"):
									e["reel"] = 0.35
									e["reel_v"] = pull * (1.0 - 1.5 / maxf(1.5, pull.length())) / 0.35
						_strike(e, b.dmg, b.owner, push, b.get("m", -1), b.get("cold", false))
						if b.ign:
							e.burn = 3.0
						b.hits.append(e.id)
						if b.kind != 3:
							_ev({"type": "hit", "x": b.pos.x, "y": b.pos.y, "z": b.zone})
						if b.hits.size() > b.pierce:
							dead = true
							break
				if not dead and mode == "pvp":
					for q in players.values():
						if q.id != b.owner and q.state == 0 and q.zone == b.zone and b.pos.distance_to(q.pos) < 0.45:
							_hurt_player(q, b.dmg * 0.6)
							dead = true
							break
			else:
				var st = struct_map.get(_k(b.zone, cx, cy))
				if st != null:
					_hurt_struct(st, b.dmg)
					dead = true
				else:
					for q in players.values():
						if q.state == 0 and q.zone == b.zone and b.pos.distance_to(q.pos) < 0.45:
							_hurt_player(q, b.dmg)
							var inf: Array = b.get("inflict", [])
							if not inf.is_empty():
								inflict(q, inf[0], inf[1])
							dead = true
							break
			if dead:
				break
		if not dead:
			alive.append(b)
		elif b.has("pool"):
			b.pos -= sv
			_spill(b)
		elif b.get("blast", 0.0) > 0.0:
			_blast(b.pos - sv, b.zone, b.blast, b.dmg, b.owner, b.m)
	bullets = alive


## Самонаводящийся снаряд плавно доворачивает к ближайшей цели
func _steer(b: Dictionary, dt: float) -> void:
	var t = _nearest_enemy(b.zone, b.pos, 9.0) if b.team == 0 else _nearest_player(b.zone, b.pos)
	if t == null:
		return
	var turn: float = clampf(b.vel.angle_to(t.pos - b.pos), -b.home * dt, b.home * dt)
	b.vel = b.vel.rotated(turn)


# ------------------------------------------------------------------ огонь

func _ignite(zone: int, x: int, y: int) -> void:
	var g: Grid = maps[zone]
	if not g.inb(x, y) or not (g.flags(x, y) & Defs.F_FLAM):
		return
	if fires.size() > 260:
		return
	var k := _k(zone, x, y)
	if fires.has(k):
		return
	fires[k] = {"z": zone, "x": x, "y": y, "t": rng.randf_range(2.0, 3.5)}
	_set_tile(zone, x, y, Defs.T.FIRE)


func _fires(dt: float) -> void:
	if fires.is_empty():
		return
	fire_t -= dt
	var spread := fire_t <= 0.0
	if spread:
		fire_t = 0.4
	for k in fires.keys():
		var f: Dictionary = fires[k]
		f.t -= dt
		if spread:
			for dir in 4:
				if rng.randf() < 0.09:
					_ignite(f.z, f.x + DX4[dir], f.y + DY4[dir])
		var a = ehash.get(k)
		if a != null:
			for e in a:
				_hurt_enemy(e, 10.0 * dt, 0)
				e.burn = maxf(e.burn, 1.5)
		if f.t <= 0.0:
			_set_tile(f.z, f.x, f.y, Defs.T.BURNT)
			fires.erase(k)


# ------------------------------------------------------------------ предметы и уборка

func _items(dt: float) -> void:
	var keep := []
	for it in items:
		if it.life > 0.0:
			it.life -= dt
			if it.life <= 0.0:
				continue
		var taken := false
		for p in players.values():
			if it.no == p.id:
				# только что выброшенное не прилипает обратно, пока не отойдёшь
				if p.zone != it.zone or p.pos.distance_to(it.pos) > 2.2 + 0.9 * rk(p, "magnet"):
					it.no = 0
				continue
			if p.state == 0 and p.zone == it.zone and p.pos.distance_to(it.pos) < 0.85 + 0.9 * rk(p, "magnet"):
				if _apply(p, it):
					taken = true
					break
		if not taken:
			keep.append(it)
	items = keep


func _cleanup() -> void:
	var keep := []
	for e in enemies:
		if e.hp <= 0.0:
			_kill(e)
		else:
			keep.append(e)
	enemies = keep
	var ks := []
	for s in structs:
		if s.hp <= 0.0:
			struct_map.erase(_k(s.zone, s.cell.x, s.cell.y))
			_ev({"type": "boom", "x": s.pos.x, "y": s.pos.y, "z": s.zone, "r": 1.0})
		else:
			ks.append(s)
	structs = ks


func _check_over() -> void:
	if players.is_empty():
		return
	var alive := 0
	var standing := 0
	var last := 0
	for p in players.values():
		if p.state == 0:
			alive += 1
		if p.state != 2:
			standing += 1
			last = p.id
	if mode == "pvp" and players.size() > 1:
		if standing <= 1:
			over = true
			winner = last if standing == 1 else 0
	elif alive == 0:
		over = true
	if over:
		_msg("ИГРА ОКОНЧЕНА", "ff5555")


# ------------------------------------------------------------------ снапшот

func _fx_bytes(p: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	for q in Defs.STATUS:
		b.append(clampi(ceili(float(p.fx.get(q[0], 0.0))), 0, 255))
	return b


func snapshot() -> Dictionary:
	var pl := []
	for p in players.values():
		var fl := (1 if p.shield_t > 0.0 else 0) | (2 if p.dash_t > 0.0 else 0) | (4 if p.flash else 0) | (8 if p.drone else 0) | (16 if p.get("pull_t", 0.0) > 0.0 else 0) | (32 if p.get("aboard", false) else 0)
		var sk := PackedByteArray()
		for s in Defs.SKILLS:
			sk.append(p.sk.get(s.id, 0))
		pl.append([p.id, p.pos.x, p.pos.y, p.zone, p.hp, p.maxhp, p.state, p.inp.aim.x, p.inp.aim.y, p.w, fl,
			p.down_t, p.o2, p.bat, p.maxbat, p.food, p.scrap, p.medkit,
			p.ammo.light, p.ammo.shells, p.ammo.fuel, p.ammo.cells, (p.slots[0] + 1) | ((p.slots[1] + 1) << 6) | ((p.slots[2] + 1) << 12), p.xp, p.lvl, p.sp, sk, p.kills,
			p.rev, p.dpos.x, p.dpos.y, p.color, p.hurt, p.name, p.helmet, p.revs,
			clampf(p.dash_cd / _dash_cd(p), 0.0, 1.0), p.temp, maxf(0.0, p.shield_t), 1 if p.shel else 0, p.cur, p.lift if p.lift_to > 0 else -p.lift, _fx_bytes(p), p.look, clampf(1.0 - p.dash_t / p.leap, 0.01, 1.0) if p.leap > 0.0 else 0.0, Bag.bytes(p), Bag.ups(p)])
	var en := PackedFloat32Array()
	for e in enemies:
		en.append_array([e.type, e.pos.x, e.pos.y, e.zone, e.hp / e.maxhp, e.state, (1.0 if e.hit > 0.0 else (2.0 if e.burn > 0.0 else (3.0 if e.cold > 0.0 else 0.0))) + e.elite * 10.0 + (5.0 if e.haste > 0.0 else 0.0), e.id])
	var bu := PackedFloat32Array()
	for b in bullets:
		bu.append_array([b.kind, b.pos.x, b.pos.y, b.zone, b.vel.x, b.vel.y])
	var it := PackedFloat32Array()
	for i in items:
		it.append_array([i.k, i.pos.x, i.pos.y, i.zone])
	var st := PackedFloat32Array()
	var who := {}       # хозяин постройки виден по цвету скафандра
	for q in players.values():
		who[q.id] = q.color
	for s in structs:
		st.append_array([s.type, s.pos.x, s.pos.y, s.zone, s.hp / s.maxhp, s.ang, who.get(s.owner, -1)])
	return {"tm": [day, 1 if night else 0, phase_t, nights_survived, time, 1 if over else 0, winner, raid_left, kills, bosses],
		"pl": pl, "en": en, "bu": bu, "it": it, "st": st, "fx": events.duplicate(), "cp": camp.snap(), "ev": hap.snap(), "fg": forge.snap(), "gr": gear.snap(), "dk": hap.dark}
