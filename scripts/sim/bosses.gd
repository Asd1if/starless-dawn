class_name Bosses
extends RefCounted
## Приёмы новых боссов. У каждого свой набор в Defs.ENEMIES[..].atk; работает у хоста.


static func step(sim: Sim, e: Dictionary, tgt: Dictionary, dist: float, dt: float) -> void:
	var d: Dictionary = Defs.ENEMIES[e.type]
	var rng := sim.rng
	if not e.has("at"):
		e["at"] = d.atk.map(func(q): return float(q[1]) * rng.randf_range(0.4, 0.9))
		e["rage"] = false
		e["spin"] = 0.0
		e["spin_t"] = 0.0
		e["sq"] = 0
		e["sq_t"] = 0.0
	if e.get("fake", false):
		e.life = e.get("life", 14.0) - dt
		if e.life <= 0.0:
			e.hp = 0.0
			return
	if d.has("twin") and not e.has("twin") and e.hp < e.maxhp * 0.5:
		_split(sim, e)
	if e.state == 1:
		_deep(sim, e, d, tgt, dt)
		return
	if d.atk[0][0] == "totems":
		var held: bool = sim.enemies.any(func(o): return o.type == Defs.TOTEM and o.hp > 0.0 and o.get("of", -1) == e.id)
		if e.get("guard", false) and not held:
			sim._txt(e.pos, e.zone, "ЩИТ ПАЛ", "ffe066")
		e["guard"] = held
		e.elite = 2 if held else 0
	if e.sq > 0:
		# гроза идёт по пятам: стой на месте — и попадёт
		e.sq_t -= dt
		if e.sq_t <= 0.0:
			e.sq_t = 0.34
			e.sq -= 1
			sim.warn(tgt.pos, e.zone, 1.3, 0.62, e.dmg * 0.8, d.inf)
	if not e.rage and not e.has("fake") and e.hp < e.maxhp * 0.4:
		e.rage = true
		sim._ev({"type": "roar", "k": e.type % 4, "x": e.pos.x, "y": e.pos.y, "z": e.zone})
		sim._msg("%s в ярости!" % d.name, "ff5555")
		sim._ev({"type": "wave", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
	var to: Vector2 = tgt.pos - e.pos
	var dir := to.normalized()
	var spd: float = e.spd * (1.25 if e.rage else 1.0) * (0.75 if e.cold > 0.0 else 1.0)
	if e.charge > 0.0:
		e.charge -= dt
		e.pos = sim._move(e.pos, e.dir * maxf(spd, 2.0) * 3.2 * dt, e.zone, 1.0, true)
	elif e.spin > 0.0:
		pass  # крутит веер снарядов на месте
	elif dist > d.r + 0.4:
		e.pos = sim._move(e.pos, dir * spd * dt, e.zone, 1.0, true)
	_trample(sim, e, dt)
	if d.has("hot"):
		for p in sim.players.values():
			if p.zone == e.zone and p.state == 0 and p.pos.distance_to(e.pos) < d.r + 1.4:
				sim.inflict(p, "burn", 0.8)
	if e.spin > 0.0:
		e.spin -= dt
		e.spin_t -= dt
		if e.spin_t <= 0.0:
			e.spin_t = 0.11
			for i in 3:
				_shot(sim, e, d, Vector2.from_angle(e.spin * 2.4 + TAU * i / 3.0), 8.5, 1.7, 0.45)
	for i in d.atk.size():
		if e.has("fake") and d.atk[i][0] != "fan":
			continue
		e.at[i] -= dt
		if e.at[i] <= 0.0 and e.spin <= 0.0:
			e.at[i] = float(d.atk[i][1]) * (0.65 if e.rage else 1.0)
			_do(sim, e, d, tgt, dist, dir, d.atk[i][0])
	if dist < d.r + 0.6 and e.cd <= 0.0:
		sim._hurt_player(tgt, e.dmg)
		if tgt.id > 0:
			sim.inflict(tgt, d.inf[0], d.inf[1] * 0.6)
		e.cd = 1.0


static func _shot(sim: Sim, e: Dictionary, d: Dictionary, v: Vector2, spd: float, life: float, k: float, home := 0.0) -> void:
	sim.bullets.append({"pos": e.pos + v * (d.r + 0.2), "vel": v * spd, "life": life, "dmg": e.dmg * k, "owner": 0, "team": 1,
		"zone": e.zone, "pierce": 0, "kind": int(d.bk), "hits": [], "ign": false, "inflict": d.inf, "home": home})


static func _do(sim: Sim, e: Dictionary, d: Dictionary, tgt: Dictionary, dist: float, dir: Vector2, what: String) -> void:
	var rng := sim.rng
	match what:
		"ring":
			for i in 14:
				_shot(sim, e, d, Vector2.from_angle(TAU * i / 14.0 + e.t), 8.0, 1.8, 0.5)
		"fan":
			if dist < 16.0:
				for i in 5:
					_shot(sim, e, d, dir.rotated((i - 2) * 0.17), 11.0, 1.5, 0.55)
		"spiral":
			if dist < 16.0:
				e.spin = 2.4
				e.spin_t = 0.0
		"homing":
			if dist < 20.0:
				for i in 3 + (2 if e.rage else 0):
					_shot(sim, e, d, dir.rotated(rng.randf_range(-1.2, 1.2)), 6.5, 3.4, 0.6, 1.9)
		"slam":
			if dist < 7.0:
				sim.warn(e.pos, e.zone, 4.6, 0.95, e.dmg * 1.5, d.inf)
		"rain":
			for p in sim.players.values():
				if p.zone == e.zone and p.state == 0 and p.pos.distance_to(e.pos) < 18.0:
					sim.warn(p.pos + p.vel * 0.35, e.zone, 1.7, 1.0, e.dmg, d.inf)
					for i in 2:
						sim.warn(p.pos + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4)), e.zone, 1.6, 1.25, e.dmg, d.inf)
		"charge":
			if dist > 3.0 and dist < 18.0:
				e.charge = 0.85
				e.dir = dir
				sim._ev({"type": "dash", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
		"blink":
			if dist < 20.0:
				var at: Vector2 = tgt.pos + dir * 3.2
				if not sim._blocked(e.zone, at, 0.5, false):
					sim._ev({"type": "dust", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
					e.pos = at
					sim._ev({"type": "wave", "x": at.x, "y": at.y, "z": e.zone})
					e.cd = maxf(e.cd, 0.6)
		"grid":
			# крест из молний через цель: разбегается от середины
			var turn := rng.randf() * PI * 0.5
			for ax in 2:
				var v := Vector2.from_angle(turn + ax * PI * 0.5)
				for i in range(-4, 5):
					if ax == 0 or i != 0:
						sim.warn(tgt.pos + v * i * 2.3, e.zone, 1.15, 0.85 + absi(i) * 0.10, e.dmg, d.inf)
		"storm":
			if dist < 20.0:
				e.sq = 7 + (3 if e.rage else 0)
				e.sq_t = 0.0
		"dive":
			if dist < 24.0:
				sim._ev({"type": "dive", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
				e.state = 1
				e["deep"] = 2.6
				e["up_at"] = null
				sim._ev({"type": "dust", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
				sim._msg("%s ушёл в глубину. Не стой на месте!" % d.name, "7dfff2")
		"wall":
			# стена воды с одним просветом
			if dist < 18.0:
				var side := dir.orthogonal()
				var gap := rng.randi_range(-4, 3)
				for i in range(-7, 8):
					if i == gap or i == gap + 1:
						continue
					var c: Vector2 = e.pos + side * i * 0.85 + dir * (d.r + 0.2)
					sim.bullets.append({"pos": c, "vel": dir * 7.5, "life": 2.6, "dmg": e.dmg * 0.7, "owner": 0, "team": 1, "zone": e.zone, "pierce": 0, "kind": int(d.bk), "hits": [], "ign": false, "inflict": d.inf, "home": 0.0})
		"vortex":
			var got := false
			for p in sim.players.values():
				if p.zone == e.zone and p.state == 0 and p.pos.distance_to(e.pos) < 13.0:
					sim.tug(p, e.pos, 1.2, 7.0)
					got = true
			if got:
				sim._ev({"type": "wave", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
				sim.warn(e.pos, e.zone, d.r + 2.2, 1.35, e.dmg * 1.4, d.inf)
		"drain":
			for p in sim.players.values():
				if p.zone == e.zone and p.state == 0 and p.pos.distance_to(e.pos) < 7.5 and p.shield_t <= 0.0:
					sim._hurt_player(p, e.dmg * 0.6)
					e.hp = minf(e.maxhp, e.hp + e.maxhp * 0.012)
					sim._txt(e.pos, e.zone, "пьёт кровь", "ff5566")
					sim._ev({"type": "zap", "x": p.pos.x, "y": p.pos.y, "z": e.zone, "p": PackedFloat32Array([e.pos.x, e.pos.y, p.pos.x, p.pos.y])})
		"totems":
			if not e.get("guard", false):
				var n := 0
				for i in 12:
					var at: Vector2 = e.pos + Vector2.from_angle(TAU * i / 12.0 + e.t) * (5.5 + (i % 3))
					if n < 3 and i % 3 == n % 3 and not sim._blocked(e.zone, at, 0.5, false):
						var o := sim.spawn_enemy(Defs.TOTEM, at, e.zone)
						o["of"] = e.id
						n += 1
						sim._ev({"type": "zap", "x": at.x, "y": at.y, "z": e.zone, "p": PackedFloat32Array([e.pos.x, e.pos.y, at.x, at.y])})
				if n > 0:
					e["guard"] = true
					sim._msg("Кукловод за щитом. Сломай тотемы вокруг него!", "ffd27a")
		"clones":
			for i in 2:
				var at: Vector2 = e.pos + Vector2.from_angle(rng.randf() * TAU) * 4.5
				var o := sim.spawn_enemy(e.type, at, e.zone)
				o.maxhp = 60.0 + e.maxhp * 0.02
				o.hp = o.maxhp * e.hp / e.maxhp
				o.dmg *= 0.5
				o["fake"] = true
			sim._ev({"type": "wave", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
		"summon":
			if sim.enemies.size() < 110:
				for i in 3:
					sim.lurk(e.zone, int(d.minion), true, 1.0, e.pos)


## Праматерь на половине здоровья делится надвое; добыча — с последней половины
static func _split(sim: Sim, e: Dictionary) -> void:
	e["twin"] = e.id
	sim._ev({"type": "split", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
	e.maxhp *= 0.5
	e.hp = minf(e.hp, e.maxhp)
	var o := sim.spawn_enemy(e.type, e.pos + Vector2(3.0, 0), e.zone)
	o.maxhp = e.maxhp
	o.hp = e.hp
	o["twin"] = e.id
	sim._ev({"type": "wave", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
	sim._msg("%s разделилась надвое!" % Defs.ENEMIES[e.type].name, "ff44aa")


## Под землёй: плывёт к цели, перед выходом показывает круг
static func _deep(sim: Sim, e: Dictionary, d: Dictionary, tgt: Dictionary, dt: float) -> void:
	e.deep -= dt
	if e.up_at == null:
		e.pos = sim._move(e.pos, (tgt.pos - e.pos).limit_length(1.0) * 7.0 * dt, e.zone, 1.0, true)
		if e.deep <= 0.9:
			e.up_at = tgt.pos
			sim.warn(tgt.pos, e.zone, 3.4, 0.9, e.dmg * 1.6, d.inf, 3.0)
	else:
		e.pos = e.pos.move_toward(e.up_at, 9.0 * dt)
	if e.deep <= 0.0:
		e.state = 0
		e.pos = e.up_at
		sim._ev({"type": "emerge", "x": e.pos.x, "y": e.pos.y, "z": e.zone})
		for i in 12:
			_shot(sim, e, d, Vector2.from_angle(TAU * i / 12.0), 8.0, 1.5, 0.5)


## Босс не обходит препятствия, а ломает их
static func _trample(sim: Sim, e: Dictionary, dt: float) -> void:
	var g: Grid = sim.maps[e.zone]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var x := floori(e.pos.x) + dx
			var y := floori(e.pos.y) + dy
			var t := g.at(x, y)
			if t == Defs.T.TREE or t == Defs.T.PINE or t == Defs.T.BUSH or t == Defs.T.BOULDER or t == Defs.T.CRYSTAL or t == Defs.T.RUIN_WALL:
				sim._set_tile(e.zone, x, y, Defs.T.PEBBLES if t == Defs.T.BOULDER or t == Defs.T.RUIN_WALL else Defs.T.BURNT)
			var s = sim.struct_map.get(Sim._k(e.zone, x, y))
			if s != null:
				sim._hurt_struct(s, 60.0 * dt)
