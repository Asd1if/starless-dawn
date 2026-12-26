class_name Saves
extends RefCounted
## Сохранение кампании: по одному на одиночную игру и на свою комнату. Пишет только хост.

const VER := 1
const SIM_SKIP := ["mode", "maps", "world", "bunkers", "hatches", "rng", "camp", "hap", "forge", "gear", "ship", "players", "away", "ehash", "flows", "events", "changes", "bullets", "pools", "struct_map", "warns", "_births", "over", "winner"]
const CAMP_SKIP := ["sim", "quest", "pad_zone", "launched", "meteors"]
const QUEST_SKIP := ["sim", "boss"]
const HAP_SKIP := ["sim"]
const FORGE_SKIP := ["sim"]


static func path(solo: bool) -> String:
	return "user://save_%s%s.bin" % ["solo" if solo else "room", "_test" if Net._is_test() else ""]


static func _vars(o: Object, skip: Array) -> Dictionary:
	var d := {}
	for q in o.get_property_list():
		if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not skip.has(q.name):
			var v = o.get(q.name)
			if not (v is Object):
				d[q.name] = v
	return d


static func state(sim: Sim) -> Dictionary:
	var pl := []
	for p in sim.players.values() + sim.away.values():
		pl.append(p)
	return {"sim": _vars(sim, SIM_SKIP), "camp": _vars(sim.camp, CAMP_SKIP), "quest": _vars(sim.camp.quest, QUEST_SKIP), "hap": _vars(sim.hap, HAP_SKIP), "forge": _vars(sim.forge, FORGE_SKIP), "gear": _vars(sim.gear, FORGE_SKIP),
		"boss": sim.camp.quest.boss.get("id", -1), "rng": sim.rng.state, "players": pl}


static func write(game) -> bool:
	var sim: Sim = game.sim
	if sim == null or sim.mode != "coop" or sim.over or not sim.hap or (Net._is_test() and not Net.debug.has("savetest")):
		return false
	var names := []
	for p in sim.players.values():
		names.append(p.name)
	var body := {"seed": int(game.cfg.seed), "planet": sim.camp.planet, "map": WorldGen.pack(game.world, game.bunkers), "ship": sim.ship != null, "state": state(sim)}
	var raw := var_to_bytes(body)
	var tmp := path(Net.is_solo) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"ver": VER, "planet": sim.camp.planet, "day": sim.day, "names": names, "ship": sim.ship != null, "n": raw.size()})
	f.store_var(raw.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	# сначала целиком новый файл, потом подмена: вылет посреди записи не портит сохранение
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path(Net.is_solo))) == OK


## Короткие сведения для кнопки «Продолжить»; пусто — сохранения нет
static func info(solo: bool) -> Dictionary:
	if not FileAccess.file_exists(path(solo)):
		return {}
	var f := FileAccess.open(path(solo), FileAccess.READ)
	if f == null or f.get_length() < 16:
		return {}
	var h = f.get_var()
	if not (h is Dictionary) or h.get("ver") != VER or int(h.get("planet", -1)) < 0 or int(h.planet) >= Defs.PLANETS.size():
		return {}
	return h


static func read(solo: bool) -> Dictionary:
	var h := info(solo)
	if h.is_empty():
		return {}
	var f := FileAccess.open(path(solo), FileAccess.READ)
	f.get_var()
	var z = f.get_var()
	var n := int(h.get("n", 0))
	if not (z is PackedByteArray) or n <= 0 or n > 64 << 20:
		return {}
	var d = bytes_to_var(z.decompress(n, FileAccess.COMPRESSION_ZSTD))
	if not (d is Dictionary and d.get("state") is Dictionary and WorldGen.packed_ok(d.get("map"))):
		return {}
	return d


static func erase(solo: bool) -> void:
	if (not Net._is_test() or Net.debug.has("savetest")) and FileAccess.file_exists(path(solo)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(solo)))


## Возвращает мир к сохранённому виду. sim уже создан обычным setup на сохранённой карте
static func apply(sim: Sim, d: Dictionary) -> void:
	for q in [[sim, "sim"], [sim.camp, "camp"], [sim.camp.quest, "quest"], [sim.hap, "hap"], [sim.forge, "forge"], [sim.gear, "gear"]]:
		for k in d.get(q[1], {}):
			q[0].set(k, d[q[1]][k])
	sim.rng.state = d.rng
	# в старых сохранениях ещё есть торговец и верстаки
	sim.hap.spots = sim.hap.spots.filter(func(h): return h.kind >= Happen.CARGO)
	sim.events.clear()
	for e in sim.enemies:
		if e.id == int(d.boss):
			sim.camp.quest.boss = e
	sim.struct_map.clear()
	for s in sim.structs:
		sim.struct_map[Sim._k(s.zone, floori(s.pos.x), floori(s.pos.y))] = s
	var saved := {}
	var low := 99
	for p in d.players:
		if p.sk.has("dash"):     # раньше первое очко только открывало рывок, и уровней было больше
			p.sk.dash = mini(p.sk.dash, Defs.SKILLS[Defs.skill_index("dash")].max)
		p.erase("aboard")
		saved[p.key] = p
		low = mini(low, p.lvl)
	if Net.is_solo and saved.size() == 1:
		# в одиночной игре человек один, ключ не важен
		saved = {sim.players.values()[0].key: saved.values()[0]}
	for id in sim.players.keys():
		var now: Dictionary = sim.players[id]
		if not saved.has(now.key):
			# новый человек в старой кампании не должен начинать с нуля
			now.lvl = low
			now.sp = low - 1
			continue
		var p: Dictionary = saved[now.key]
		saved.erase(now.key)
		var old: int = p.id
		for k in p:
			now[k] = p[k]
		now.id = id
		if Net.is_solo:
			now.key = str(Net.keys.get(1, ""))
		for s in sim.structs:
			if s.owner == old and not s.has("moved"):
				s.owner = id
				s["moved"] = true
		for h in sim.hap.spots + sim.forge.list:
			if h.get("by", 0) == old and not h.has("moved"):
				h.by = id
				h["moved"] = true
	for s in sim.structs + sim.hap.spots + sim.forge.list:
		s.erase("moved")
	# модули раньше лежали в кармане: выкладываем их под ноги, теперь они ставятся прямо с земли
	for p in sim.players.values():
		for i in p.bag.size():
			if p.bag[i] != null and Sim.is_mod(p.bag[i][0]):
				sim._drop([p.bag[i][0], p.bag[i][1]], p.pos + Vector2.from_angle(i * 1.1) * 1.2, p.zone, -1.0)
				p.bag[i] = null
	sim.away.clear()
	for k in saved:
		sim.away[k] = saved[k]
	sim._msg("Кампания продолжается: %s, день %d." % [Defs.PLANETS[sim.camp.planet].name, sim.day], "aaff66")
