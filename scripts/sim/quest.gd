class_name Quest
extends RefCounted
## Своя история у каждой планеты. Пока она не пройдена, ракета не взлетит.
##   Вердана — три вышки связи, разговор по рации, подводная база;
##   Криос   — стержни для бура, пар, страж подо льдом;
##   Пирос   — зеркальный храм и бег с Огненным сердцем;
##   Миазма  — хор поющих грибов и живой Росток;
##   Вольтара — заманить молнию в три мачты и донести заряд;
##   Абиссаль — жемчуг для раковины и поход за медузой-маяком;
##   Сангвина — выжечь железы и усыпить сердце планеты.
## Работает у хоста, клиентам уходит snap().

const T := Defs.T
static var SEA := 10            # номер подводной базы в списке бункеров Верданы: сразу после обычных
const BOLT_HOLD := 40.0         # сколько мачта держит заряд
const BEAT := 3.4               # удары сердца
const TOWER_T := 25.0
const DRILL_T := 45.0
const SPROUT_HP := 320.0
# виды объектов для отрисовки: [вид, x, y, доп]
enum { O_ROD, O_ICE, O_FIRE, O_SPROUT, O_LIT, O_CHARGE, O_JELLY }

var sim: Sim
var pl := 0
var on := false
var stage := 0
var done := false
var n := 0                      # счётчик: вышки, стержни, замки, мелодии
var known := {}
# Вердана
var towers: Array = []          # {"c", "on", "t"}: t > 0 — передатчик греется
var wave_t := 0.0
# Криос
var rods: Array = []            # {"pos", "by", "in"}
var prog := 0.0
var heat := 0.0
var boss := {}
var core := Vector2.ZERO
# Пирос
var ori := PackedByteArray()
var beam: Array = []
var by := 0
var left := 0.0
var full := 1.0
var met := 0.0
# Миазма
var seq: Array = []
var play := -1.0                # >= 0: гриб-мать поёт, идёт время
var sung := -1
var hit := 0
var lit := {}                   # номер гриба -> сколько ещё светится
var sprout := {}
var crumbs: Array = []
var lead := 0
# Абиссаль
var jelly := {}                 # {"pos", "i"}: плывёт по дороге way
var way := PackedVector2Array()
# Сангвина
var glands: Array = []          # {"c", "id"}; id 0 — выжжена
var odd := false


func setup(s: Sim, planet: int) -> void:
	sim = s
	pl = planet
	on = sim.mode == "coop" and sim.world.has("quest")
	if not on:
		return
	var q: Dictionary = sim.world.quest
	match pl:
		0:
			for c in q.towers:
				towers.append({"c": c, "on": false, "t": 0.0})
			_know_tower()
		1:
			for c in q.rods:
				rods.append({"pos": _mid(c), "by": 0, "in": false})
				sim.camp._guard(Vector2(c), 2)
		2:
			ori = q.ori.duplicate()
			sim.camp._guard(Vector2(q.temple) + Vector2(0, 7), 3)
			_trace()
		3:
			sim.camp._guard(Vector2(q.choir), 2)
		4:
			for c in q.towers:
				towers.append({"c": c, "on": false, "t": 0.0})
			sim.camp._guard(Vector2(q.choir) + Vector2(0, 6), 2)
		5:
			for c in q.rods:
				rods.append({"pos": _mid(c), "by": 0, "in": false})
				sim.camp._guard(Vector2(c), 2)
		6:
			for c in q.glands:
				var e := sim.spawn_enemy(Defs.GLAND, _mid(c), 0)
				glands.append({"c": c, "id": e.id})


static func _mid(c) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


func _msg(t: String, c := "7dfff2", pid := 0) -> void:
	sim._msg(t, c, pid)


func _finish(text: String) -> void:
	done = true
	stage = 9
	_msg(text, "aaff66")
	sim._txt(sim.camp.pad if pl >= 3 else (sim.world.crash if pl == 2 else core), 0, "ГОТОВО!", "aaff66")


## Волна монстров вокруг точки
func _wave(c: Vector2, k: int) -> void:
	if sim.enemies.size() > 120:
		return
	var p := sim.hidden_point(c, 17.0, 24.0)
	for i in k:
		var at := p + Vector2(sim.rng.randf_range(-1.5, 1.5), sim.rng.randf_range(-1.5, 1.5))
		sim.spawn_enemy(sim._pick_type(sim.threat()), at if sim.maps[0].walkable(floori(at.x), floori(at.y)) else p, 0)


func _near_alive(c: Vector2, r: float) -> bool:
	for p in sim.players.values():
		if p.state == 0 and p.zone == 0 and p.pos.distance_to(c) < r:
			return true
	return false


func carrying(id: int) -> bool:
	if by == id:
		return true
	for r in rods:
		if r.by == id:
			return true
	return false


# ------------------------------------------------------------------ кнопка E

## Вещи, которые носят в руках: проверяются раньше всего остального
func use(p: Dictionary) -> bool:
	if not on or p.zone != 0:
		return false
	if (pl == 1 or pl == 5) and stage == 0:
		for r in rods:
			if r.by == p.id:
				r.by = 0
				if p.pos.distance_to(_mid(sim.world.quest.drill)) < 3.4:
					r.in = true
					n += 1
					r.pos = _mid(sim.world.quest.drill)
					sim._ev({"type": "wave", "x": r.pos.x, "y": r.pos.y, "z": 0})
					if n < 3:
						_msg(("Жемчужина в раковине: %d из 3" if pl == 5 else "Стержень в буре: %d из 3") % n, "ffb066")
					elif pl == 5:
						_wake()
					else:
						stage = 1
						wave_t = 6.0
						_msg("Бур «Прометей» ожил! Следи за давлением: жми E у бура, пока шкала не дошла до края.", "ffe066")
				return true
		for r in rods:
			if r.by == 0 and not r.in and r.pos.distance_to(p.pos) < 1.7:
				r.by = p.id
				wave_t = 10.0
				_msg("Жемчужина сияет: на свет сплываются хищники. Неси к раковине." if pl == 5 else "Стержень греет, но светится: монстры его видят. Неси к буру.", "ffb066", p.id)
				return true
	return false


func interact(p: Dictionary, c: Vector2i, t: int) -> void:
	if t == T.POD:
		_pod(p, c)
		return
	if not on:
		return
	if pl > 3:
		_far(p, t)
		return
	match t:
		T.TOWER_OFF:
			for w in towers:
				if w.c == c and w.t <= 0.0:
					sim._ev({"type": "tune", "pid": p.id})
				elif w.c == c:
					_msg("Передатчик греется: %d%%. Не подпускай монстров." % int(w.t / TOWER_T * 100.0), "9fe8ff", p.id)
		T.TOWER_ON:
			if stage == 1:
				sim._ev({"type": "radio", "pid": p.id})
			elif stage == 0:
				_msg("Сигнал слабый: включено вышек %d из 3" % n, "ffaa55", p.id)
			else:
				_msg("Вера: «Я здесь. Жду вас внизу»." if not done else "В эфире тихо: Вера уже с вами.", "9fe8ff", p.id)
		T.DRILL:
			if stage == 0:
				_msg("Буру нужны три стержня: есть %d. Они светятся в снегу." % n, "ffaa55", p.id)
			elif stage == 1:
				if heat < 0.35:
					_msg("Рано, давление ещё низкое", "aaaaaa", p.id)
				else:
					heat = 0.0
					var d := _mid(sim.world.quest.drill)
					sim._ev({"type": "wave", "x": d.x, "y": d.y, "z": 0})
					sim._txt(p.pos, 0, "ПАР СБРОШЕН", "aaffee")
					for e in sim.enemies:
						if e.zone == 0 and e.pos.distance_to(d) < 5.0 and not Defs.ENEMIES[e.type].get("boss", false):
							e.kb += (e.pos - d).normalized() * 11.0
							sim._hurt_enemy(e, 25.0, p.id)
		T.MIRROR:
			var i: int = sim.world.quest.mirrors.find(c)
			if i >= 0 and stage == 0:
				ori[i] = 1 - ori[i]
				sim._ev({"type": "note", "k": i % 4, "x": c.x + 0.5, "y": c.y + 0.5, "z": 0})
				_trace()
				_check_lock()
		T.ALTAR:
			if stage == 0:
				_msg("Алтарь закрыт. Направь луч на три замка в стенах: есть %d." % n, "ffaa55", p.id)
			elif stage == 1:
				_take_heart(p)
		T.MOTHER:
			if stage == 0:
				_sing()
			elif stage == 1 and sprout.is_empty():
				_hatch()
		T.SHROOM:
			var i: int = sim.world.quest.shrooms.find(c)
			if i >= 0:
				_touch(p, i)


## Кнопка E на трёх дальних планетах
func _far(p: Dictionary, t: int) -> void:
	if t == T.TOWER_OFF or t == T.TOWER_ON:
		_msg("Мачта ждёт молнию. Красный круг идёт за тобой: встань рядом и отскочи." if t == T.TOWER_OFF else "Мачта заряжена. Заряди все три, пока она не остыла.", "9fe8ff", p.id)
	elif t != T.MOTHER:
		return
	elif pl == 4:
		if stage == 0:
			_msg("Катушка молчит: заряжено мачт %d из 3" % n, "ffaa55", p.id)
		elif stage == 1:
			stage = 2
			by = p.id
			core = p.pos
			met = 2.0
			_msg("Заряд у тебя! Молнии чуют его. Неси к ракете и не стой на месте.", "ffe066")
	elif pl == 5 and stage == 0:
		_msg("Раковина закрыта. Ей нужны три жемчужины: есть %d." % n, "ffaa55", p.id)
	elif pl == 6 and stage == 0:
		_msg("Сердце защищают железы: осталось %d. Они на карте." % (3 - n), "ffaa55", p.id)
	elif pl == 6 and stage == 1:
		stage = 2
		prog = 0.0
		heat = 0.0
		wave_t = 8.0
		_msg("Инъектор вошёл! Держись рядом с сердцем: оно бьётся то внутрь, то наружу.", "ff5555")


## Молния ударила: рядом мачта — она заряжена
func struck(at: Vector2) -> void:
	if not on or pl != 4 or stage != 0:
		return
	for w in towers:
		if _mid(w.c).distance_to(at) > 2.7:
			continue
		if not w.on:
			w.on = true
			n += 1
			sim._set_tile(0, w.c.x, w.c.y, T.TOWER_ON)
			sim._ev({"type": "wave", "x": w.c.x + 0.5, "y": w.c.y + 0.5, "z": 0})
		w.t = BOLT_HOLD
		if n < 3:
			_msg("Мачта поймала молнию: %d из 3. Заряд держится %d секунд." % [n, int(BOLT_HOLD)], "7dfff2")
		else:
			stage = 1
			_msg("Все три мачты гудят! Забери заряд из катушки.", "ffe066")


func _wake() -> void:
	stage = 1
	jelly = {"pos": _mid(sim.world.quest.choir) + Vector2(0, 2.6), "i": 0.0}
	way = _road(Vector2i(jelly.pos), Vector2i(sim.camp.pad) + Vector2i(0, 3))
	wave_t = 9.0
	for g in sim.camp.goals:
		if g.kind == 2:
			g.known = true
	_msg("Медуза-маяк проснулась! Она плывёт к ракете, пока ты рядом и врагов вокруг неё нет.", "7dfff2")


## Дорога пешком от a до b
func _road(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var g: Grid = sim.maps[0]
	var from := PackedInt32Array()
	from.resize(g.w * g.h)
	from.fill(-1)
	var q := PackedInt32Array([b.y * g.w + b.x])
	from[q[0]] = q[0]
	var head := 0
	var goal := a.y * g.w + a.x
	while head < q.size() and from[goal] < 0:
		var c := q[head]
		head += 1
		for o in [1, -1, g.w, -g.w]:
			var k: int = c + o
			if k > 0 and k < from.size() and from[k] < 0 and not (g.flags(k % g.w, k / g.w) & Defs.F_SOLID):
				from[k] = c
				q.append(k)
	var out := PackedVector2Array()
	var c := goal
	while from[c] >= 0 and from[c] != c:
		out.append(Vector2(c % g.w + 0.5, c / g.w + 0.5))
		c = from[c]
	if out.is_empty():
		out.append(Vector2(a) + Vector2(0.5, 0.5))
	out.append(sim.camp.pad)
	return out


## Свет медузы защищает от давления
func sheds(at: Vector2) -> bool:
	return not jelly.is_empty() and jelly.pos.distance_to(at) < 7.0


func _up_coil(dt: float) -> void:
	var c := _mid(sim.world.quest.choir)
	if stage == 0:
		for w in towers:
			if w.on:
				w.t -= dt
				if w.t <= 0.0:
					w.on = false
					n -= 1
					sim._set_tile(0, w.c.x, w.c.y, T.TOWER_OFF)
					_msg("Мачта остыла: заряжено %d из 3" % n, "ffaa55")
		if not _near_alive(c, 13.0):
			return
		met -= dt
		wave_t -= dt
		if met <= 0.0:
			met = 2.3
			var near: Array = sim.players.values().filter(func(p): return p.state == 0 and p.zone == 0 and p.pos.distance_to(c) < 14.0)
			sim.camp.bolt(near[sim.rng.randi() % near.size()].pos)
		if wave_t <= 0.0:
			wave_t = 16.0
			_wave(c, 2 + sim.threat() / 4)
	elif stage == 2:
		var p = _carrier("Заряд упал! Подбери его.")
		if p != null:
			met -= dt
			if met <= 0.0:
				met = 1.9
				sim.camp.bolt(p.pos + p.vel * sim.rng.randf_range(0.0, 0.9))
			if p.pos.distance_to(sim.camp.pad) < 5.0:
				by = 0
				_finish("Батареи ракеты полны. Гроза ещё долго будет вас искать!")


## Кто несёт вещь core; если упал — вещь ждёт на земле
func _carrier(lost: String):
	var p = sim.players.get(by) if by > 0 else null
	if p == null or p.state != 0 or p.zone != 0:
		if by > 0:
			core = _solid_ground(core)
			_msg(lost, "ff7755")
		by = 0
		for q in sim.players.values():
			if q.state == 0 and q.zone == 0 and q.pos.distance_to(core) < 1.3:
				by = q.id
		return null
	core = p.pos
	return p


func _up_jelly(dt: float) -> void:
	if stage == 0:
		_up_carry(dt)
		return
	if fmod(sim.time, 2.5) < dt and jelly.has("pos"):
		sim._ev({"type": "jelly", "x": jelly.pos.x, "y": jelly.pos.y, "z": 0})
	if jelly.is_empty():
		return
	for p in sim.players.values():
		if p.state == 0 and p.zone == 0 and p.pos.distance_to(jelly.pos) < 6.0:
			p.hp = minf(p.maxhp, p.hp + 1.5 * dt)
	var foe := false
	for e in sim.enemies:
		foe = foe or (e.zone == 0 and e.hp > 0.0 and e.pos.distance_to(jelly.pos) < 4.5)
	heat = 1.0 if foe else 0.0
	if foe or not _near_alive(jelly.pos, 7.0):
		return
	wave_t -= dt
	if wave_t <= 0.0:
		wave_t = 13.0
		_wave(jelly.pos, 2 + sim.threat() / 4)
	jelly.i = minf(way.size() - 1.0, jelly.i + 3.4 * dt)
	jelly.pos = way[int(jelly.i)].lerp(way[mini(int(jelly.i) + 1, way.size() - 1)], fmod(jelly.i, 1.0))
	if jelly.pos.distance_to(sim.camp.pad) < 4.5:
		jelly = {}
		_finish("Медуза обняла нос ракеты. Теперь путь виден сквозь любой туман!")


func _up_heart(dt: float) -> void:
	var c := _mid(sim.world.quest.choir)
	if fmod(sim.time, 1.2) < dt and stage < 3:
		sim._ev({"type": "beat", "x": c.x, "y": c.y, "z": 0})
	if stage == 0:
		for q in glands:
			if q.id == 0:
				continue
			var e = null
			for o in sim.enemies:
				if o.id == q.id:
					e = o
			if e == null or e.hp <= 0.0:
				q.id = 0
				n += 1
				_wave(_mid(q.c), 3 + sim.threat() / 3)
				if n < 3:
					_msg("Железа выжжена: %d из 3. Планета вздрогнула." % n, "ffb066")
				else:
					stage = 1
					_msg("Сердце открыто! Подойди и введи снотворное.", "ffe066")
				continue
			# заживает, если её не трогать, и зовёт на помощь
			e["calm"] = 0.0 if e.hit > 0.0 else e.get("calm", 0.0) + dt
			if e.calm > 4.0:
				e.hp = minf(e.maxhp, e.hp + e.maxhp * 0.05 * dt)
			if _near_alive(_mid(q.c), 10.0):
				q["t"] = q.get("t", 2.0) - dt
				if q.t <= 0.0:
					q.t = 6.5
					sim._births.append([_mid(q.c) + Vector2.from_angle(sim.rng.randf() * TAU) * 2.0, 0, Defs.NATIVE[6][sim.rng.randi() % 2]])
	elif stage == 2:
		if not _near_alive(c, 12.0):
			prog = maxf(0.0, prog - dt / 30.0)
			return
		prog += dt / DRILL_T
		heat += dt / BEAT
		wave_t -= dt
		if wave_t <= 0.0:
			wave_t = 12.0
			_wave(c, 2 + sim.threat() / 4)
		if heat >= 1.0:
			# удар вплотную, потом удар кольцом: ходи туда-сюда вместе с пульсом
			heat = 0.0
			odd = not odd
			sim._ev({"type": "wave", "x": c.x, "y": c.y, "z": 0})
			if odd:
				sim.warn(c, 0, 5.2, 1.3, 24.0, ["slow", 0.6], 1.5)
			else:
				for i in 12:
					sim.warn(c + Vector2.from_angle(TAU * i / 12.0) * 9.0, 0, 2.5, 1.3, 24.0, ["slow", 0.6], 1.5)
		if prog >= 1.0:
			_finish("Сердце уснуло, корни отпустили ракету. Скорее, пока оно спит!")


func _trace() -> void:
	var q: Dictionary = sim.world.quest
	beam = trace(sim.maps[0], q.temple, q.mirrors, ori)


## Путь луча: клетки, где он начинается, поворачивает и заканчивается. Общая для хоста, клиента и генератора
static func trace(g: Grid, c: Vector2i, mirrors: Array, o: PackedByteArray) -> Array:
	var at := c + Vector2i(-8, 3)
	var dir := Vector2i(1, 0)
	var pts: Array = [at]
	for k in 160:
		at += dir
		if absi(at.x - c.x) > 9 or absi(at.y - c.y) > 7:
			break
		var i := mirrors.find(at)
		if i >= 0:
			pts.append(at)
			dir = Vector2i(-dir.y, -dir.x) if o[i] == 0 else Vector2i(dir.y, dir.x)
		elif g.flags(at.x, at.y) & Defs.F_OPAQUE:
			break
	pts.append(at)
	return pts


func _check_lock() -> void:
	var e: Vector2i = beam[-1]
	if sim.maps[0].at(e.x, e.y) != T.LOCK:
		return
	sim._set_tile(0, e.x, e.y, T.LOCK_ON)
	n += 1
	sim._ev({"type": "wave", "x": e.x + 0.5, "y": e.y + 0.5, "z": 0})
	_wave(_mid(sim.world.quest.temple), 2 + sim.threat() / 3)
	if n >= 3:
		stage = 1
		_msg("Три замка открыты. Огненное сердце на алтаре: возьми его, но будь готов бежать!", "ffe066")
	else:
		_msg("Замок открыт: %d из 3. Храм проснулся." % n, "ffb066")


func _take_heart(p: Dictionary) -> void:
	stage = 2
	by = p.id
	core = p.pos
	full = 26.0 + p.pos.distance_to(sim.world.crash) * 0.42
	left = full
	met = 1.5
	_msg("ИЗВЕРЖЕНИЕ! Донеси сердце до корабля, пока оно не взорвалось. Смотри на красные круги!", "ff5555")


func _sing() -> void:
	if play >= 0.0:
		return
	if seq.is_empty():
		var last := -1
		for i in 3 + n:
			var k := sim.rng.randi() % 4
			while k == last:
				k = sim.rng.randi() % 4
			seq.append(k)
			last = k
	play = 0.0
	sung = -1
	hit = 0


func _note(i: int) -> void:
	lit[i] = 0.42
	var c := _mid(sim.world.quest.shrooms[i])
	sim._ev({"type": "note", "k": i, "x": c.x, "y": c.y, "z": 0})


func _touch(p: Dictionary, i: int) -> void:
	if play >= 0.0:
		return
	_note(i)
	if stage != 0 or seq.is_empty():
		return
	if i != seq[hit]:
		_msg("Фальшь! Грибы выпустили споры. Слушай ещё раз.", "ff7755")
		sim.inflict(p, "poison", 4.0)
		_wave(p.pos, 2)
		seq = []
		_sing()
		return
	hit += 1
	if hit < seq.size():
		return
	n += 1
	seq = []
	var m := _mid(sim.world.quest.choir)
	sim._ev({"type": "wave", "x": m.x, "y": m.y, "z": 0})
	if n < 3:
		_msg("Верно! Мелодия %d из 3. Подойди к грибу-матери за следующей." % n, "d9a0ff")
	else:
		stage = 1
		_hatch()


func _hatch() -> void:
	sprout = {"id": -2, "pos": _mid(sim.world.quest.choir) + Vector2(0, 2.6), "zone": 0, "inp": {"mv": Vector2.ZERO}, "state": 0, "sprout": true, "hp": SPROUT_HP}
	crumbs = []
	lead = 0
	for g in sim.camp.goals:
		if g.kind == 2:
			g.known = true
	_msg("Родился Росток! Он идёт за тобой и лечит рядом. Доведи его живым до ракетной станции.", "d9a0ff")


## Ответы клиента: вышка настроена, разговор закончен
func answer(p: Dictionary, a: String) -> void:
	if not on or pl != 0 or p.zone != 0:
		return
	for w in towers:
		if p.pos.distance_to(_mid(w.c)) > 3.2:
			continue
		if a == "tune:ok" and not w.on and w.t <= 0.0:
			w.t = 0.01
			wave_t = 3.0
			_msg("Частота поймана! Удержи вышку %d секунд, пока греется передатчик." % int(TOWER_T), "ffe066")
		elif a.begins_with("radio:") and w.on and stage == 1:
			stage = 2
			_msg("Вера открыла шлюз подводной базы. Она отмечена на карте, у края.", "aaff66")
			match int(a.substr(6)):
				0:
					for g in sim.camp.goals:
						if g.kind <= 1:
							g.known = true
					_msg("Вера передала карту: видны все детали и топливо.", "7dfff2")
				1:
					for q in [[8, 1], [8, 1], [4, 1], [4, 1], [18, 1]]:
						sim._drop(q, p.pos + Vector2(sim.rng.randf_range(-1.6, 1.6), sim.rng.randf_range(-1.0, 1.6)), 0, -1.0)
				2:
					for q in [[0, 120], [1, 24], [3, 40], [2, 80]]:
						sim._drop(q, p.pos + Vector2(sim.rng.randf_range(-1.6, 1.6), sim.rng.randf_range(-1.0, 1.6)), 0, -1.0)
		return


func _know_tower() -> void:
	var best := -1
	for i in towers.size():
		if not known.has(i) and (best < 0 or _mid(towers[i].c).distance_to(sim.world.spawn) < _mid(towers[best].c).distance_to(sim.world.spawn)):
			best = i
	if best >= 0:
		known[best] = true


# ------------------------------------------------------------------ подводная база

func sea_locked(i: int) -> bool:
	return on and pl == 0 and i == SEA and stage < 2


static func valves_shut(b: Dictionary, g: Grid) -> int:
	var k := 0
	for c in b.get("valves", []):
		if g.at(c.x, c.y) == T.VALVE_OFF:
			k += 1
	return k


func open_valve(zone: int, c: Vector2i) -> void:
	sim._set_tile(zone, c.x, c.y, T.VALVE_ON)
	sim._ev({"type": "lever", "x": c.x + 0.5, "y": c.y + 0.5, "z": zone})
	sim._ev({"type": "wave", "x": c.x + 0.5, "y": c.y + 0.5, "z": zone})
	var k := valves_shut(sim.bunkers[zone - 1], sim.maps[zone])
	sim._populate_bunker(zone, 2 + mini(3, sim.threat() / 3), true)
	if k > 0:
		_msg("Вентиль открыт, вода уходит. Осталось: %d" % k, "7dfff2")
	else:
		sim._open_vault(zone, "Вода ушла! Дальний отсек открыт.")


func _pod(p: Dictionary, c: Vector2i) -> void:
	sim._set_tile(p.zone, c.x, c.y, T.POD_OPEN)
	core = p.pos
	if not on:
		for q in [[8, 1], [18, 1]]:
			sim._drop(q, p.pos, p.zone, -1.0)
		return
	done = true
	stage = 9
	sim._populate_bunker(p.zone, 4 + mini(6, sim.threat() / 2), true)
	_msg("Вера спасена! Она рассчитает курс: без неё ракета летела бы вслепую.", "aaff66")
	_msg("Вера: «Они услышали. Уходим!»", "ffaa55")


## Держать E у вентиля
func work(p: Dictionary, dt: float) -> void:
	var was: float = p.get("work", 0.0)
	p.work = 0.0
	if p.zone == 0 or not p.inp.use or sim.bunkers[p.zone - 1].get("valves", []).is_empty():
		return
	for c in sim.bunkers[p.zone - 1].valves:
		if sim.maps[p.zone].at(c.x, c.y) == T.VALVE_OFF and maxi(absi(floori(p.pos.x) - c.x), absi(floori(p.pos.y) - c.y)) <= 1:
			p.work = was + dt / 2.5
			if p.work >= 1.0:
				p.work = 0.0
				open_valve(p.zone, c)
			return


# ------------------------------------------------------------------ ход времени

func update(dt: float) -> void:
	if not on or done:
		return
	match pl:
		0: _up_towers(dt)
		1: _up_drill(dt)
		2: _up_temple(dt)
		3: _up_choir(dt)
		4: _up_coil(dt)
		5: _up_jelly(dt)
		6: _up_heart(dt)


func _up_towers(dt: float) -> void:
	for w in towers:
		if w.on or w.t <= 0.0:
			continue
		var c := _mid(w.c)
		if _near_alive(c, 11.0):
			w.t += dt
			wave_t -= dt
			if wave_t <= 0.0:
				wave_t = 8.5
				_wave(c, 2 + sim.threat() / 2)
		else:
			w.t = maxf(0.01, w.t - dt * 0.7)
		if w.t < TOWER_T:
			continue
		w.on = true
		n += 1
		sim._set_tile(0, w.c.x, w.c.y, T.TOWER_ON)
		sim._ev({"type": "wave", "x": c.x, "y": c.y, "z": 0})
		_know_tower()
		if n >= 3:
			stage = 1
			_msg("Все три вышки в эфире, и кто-то отвечает! Нажми E у любой вышки.", "aaff66")
		else:
			_msg(["Вышка работает. Сквозь шум слышен голос: «...глуб... не взле...»", "Две вышки! Голос яснее: «...есть кто живой? Я под водой...»"][n - 1] + " Следующая — на карте.", "aaff66")


## Стержни и жемчужины едут в руках, на их свет приходят монстры
func _up_carry(dt: float) -> void:
	for r in rods:
		if r.by == 0:
			continue
		var p = sim.players.get(r.by)
		if p == null or p.state != 0 or p.zone != 0:
			r.by = 0
			continue
		r.pos = p.pos
		p.temp = minf(100.0, p.temp + 4.0 * dt)
		wave_t -= dt
		if wave_t <= 0.0:
			wave_t = 15.0
			_wave(p.pos, 2 + sim.threat() / 4)


func _up_drill(dt: float) -> void:
	var d := _mid(sim.world.quest.drill)
	if stage == 0:
		_up_carry(dt)
	elif stage == 1:
		if not _near_alive(d, 16.0):
			return
		prog += dt / DRILL_T
		heat += dt / 8.0
		wave_t -= dt
		if wave_t <= 0.0:
			wave_t = 13.0
			_wave(d, 2 + sim.threat() / 3)
		if heat >= 1.0:
			heat = 0.0
			prog = maxf(0.0, prog - 0.18)
			sim._ev({"type": "boom", "x": d.x, "y": d.y + 1.5, "z": 0, "r": 3.0})
			for p in sim.players.values():
				if p.zone == 0 and p.pos.distance_to(d) < 4.5:
					sim._hurt_player(p, 18.0)
			_msg("Котёл рванул! Бур отбросило назад. Сбрасывай пар вовремя.", "ff5555")
		if prog >= 1.0:
			stage = 2
			boss = sim.spawn_enemy(6, sim.hidden_point(d, 14.0, 28.0, false, 9.0), 0)
			boss.hp *= 0.45
			boss.maxhp *= 0.45
			sim._ev({"type": "boom", "x": d.x, "y": d.y + 4.0, "z": 0, "r": 6.0})
			_msg("Лёд треснул! Тот, кто спал внизу, выбрался неподалёку и идёт сюда. Сердце льда — у него в груди.", "ff44aa")
	elif stage == 2:
		if boss.hp > 0.0:
			core = boss.pos
		else:
			stage = 3
			core = _solid_ground(core)
			_msg("Страж пал. Забери Сердце льда: оно остудит реактор ракеты.", "aaff66")
	elif stage == 3:
		for p in sim.players.values():
			if p.state == 0 and p.zone == 0 and p.pos.distance_to(core) < 1.4:
				_finish("%s: Сердце льда у нас! Реактор ракеты не перегреется." % p.name)
				return


## Ближайшая клетка, куда можно дойти пешком
func _solid_ground(c: Vector2) -> Vector2:
	for r in 12:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and sim.maps[0].walkable(floori(c.x) + dx, floori(c.y) + dy):
					return Vector2(floori(c.x) + dx + 0.5, floori(c.y) + dy + 0.5)
	return c


func _up_temple(dt: float) -> void:
	if stage == 0:
		# луч жжёт всех, кто в него шагнёт: и монстров тоже
		for i in beam.size() - 1:
			var a := _mid(beam[i])
			var b := _mid(beam[i + 1])
			for p in sim.players.values():
				if p.zone == 0 and p.state == 0 and Geometry2D.get_closest_point_to_segment(p.pos, a, b).distance_to(p.pos) < 0.42:
					sim._hurt_player(p, 9.0 * dt, true)
			for e in sim.enemies:
				if e.zone == 0 and Geometry2D.get_closest_point_to_segment(e.pos, a, b).distance_to(e.pos) < 0.5:
					sim._hurt_enemy(e, 45.0 * dt, 0)
	elif stage == 2:
		var p = sim.players.get(by) if by > 0 else null
		if p == null or p.state != 0 or p.zone != 0:
			if by > 0:
				core = _solid_ground(core)
				_msg("Сердце упало! Подбери его.", "ff7755")
			by = 0
			for q in sim.players.values():
				if q.state == 0 and q.zone == 0 and q.pos.distance_to(core) < 1.3:
					by = q.id
		else:
			core = p.pos
		left -= dt
		met -= dt
		if met <= 0.0:
			met = 1.15
			var at := core + Vector2(sim.rng.randf_range(-6, 6), sim.rng.randf_range(-5, 5))
			if by > 0 and sim.rng.randf() < 0.5:
				at = core + p.vel * 1.2
			sim.camp.meteors.append({"pos": at, "t": 1.7})
			sim._ev({"type": "mark", "x": at.x, "y": at.y, "z": 0, "r": 2.6})
		if by > 0 and core.distance_to(sim.world.crash) < 6.0:
			by = 0
			_finish("Сердце остыло в баке корабля. Теперь у ракеты есть искра зажигания!")
		elif left <= 0.0:
			by = 0
			stage = 1
			sim._explode(core, 0, 3.0, 35.0)
			_msg("Не успел: сердце вспыхнуло и вернулось на алтарь. Попробуй ещё раз.", "ff5555")


func _up_choir(dt: float) -> void:
	for i in lit.keys():
		lit[i] -= dt
		if lit[i] <= 0.0:
			lit.erase(i)
	if play >= 0.0:
		play += dt
		var k := int((play - 0.5) / 0.62) if play > 0.5 else -1
		if k > sung and k < seq.size():
			sung = k
			_note(seq[k])
		elif k >= seq.size():
			play = -1.0
	if stage != 1 or sprout.is_empty():
		return
	if sprout.hp <= 0.0:
		sim._ev({"type": "dust", "x": sprout.pos.x, "y": sprout.pos.y, "z": 0})
		sprout = {}
		_msg("Росток погиб... Гриб-мать вырастит нового: вернись к ней.", "ff5555")
		return
	sprout.hp = minf(SPROUT_HP, sprout.hp + 3.0 * dt)
	var p = sim.players.get(lead)
	if p == null or p.state != 0 or p.zone != 0 or p.pos.distance_to(sprout.pos) > 26.0:
		lead = 0
		crumbs = []
		for q in sim.players.values():
			if q.state == 0 and q.zone == 0 and q.pos.distance_to(sprout.pos) < 7.0:
				lead = q.id
		p = sim.players.get(lead)
	for q in sim.players.values():
		if q.state == 0 and q.zone == 0 and q.pos.distance_to(sprout.pos) < 5.0:
			q.hp = minf(q.maxhp, q.hp + 2.5 * dt)
	if p == null:
		return
	# идёт след в след, поэтому нигде не застревает
	if crumbs.is_empty() or crumbs[-1].distance_to(p.pos) > 0.6:
		crumbs.append(p.pos)
	if p.pos.distance_to(sprout.pos) > 1.8 and not crumbs.is_empty():
		var go := 5.3 * dt
		while go > 0.0 and not crumbs.is_empty():
			var d: float = sprout.pos.distance_to(crumbs[0])
			if d <= go:
				sprout.pos = crumbs.pop_front()
				go -= d
			else:
				sprout.pos = sprout.pos.move_toward(crumbs[0], go)
				go = 0.0
	if sprout.pos.distance_to(sim.camp.pad) < 5.5:
		core = sprout.pos
		sprout = {}
		_finish("Росток врос в приборы ракеты. Он чувствует дорогу домой!")


## Росток приманивает монстров, если он ближе игрока
func bait(e: Dictionary, tgt):
	if sprout.is_empty() or e.zone != 0 or Defs.ENEMIES[e.type].get("ranged", false):
		return tgt
	var d: float = sprout.pos.distance_to(e.pos)
	return sprout if d < 14.0 and (tgt == null or d < tgt.pos.distance_to(e.pos)) else tgt


func slow(p: Dictionary) -> float:
	if p.zone == 0:
		return 0.78 if (pl == 1 or pl == 5) and on and carrying(p.id) else 1.0
	return 1.0 - 0.08 * valves_shut(sim.bunkers[p.zone - 1], sim.maps[p.zone])


# ------------------------------------------------------------------ для клиентов

func goal_text() -> String:
	if done:
		return ["Вера на борту: курс рассчитан", "Сердце льда у нас", "Огненное сердце у нас", "Росток в ракете", "Батареи заряжены", "Медуза-маяк на ракете", "Сердце планеты спит"][pl]
	match pl:
		0: return ["Включи вышки связи: %d из 3" % n, "Выйди на связь у вышки", "Спаси Веру на подводной базе"][stage]
		1: return ["Отнеси стержни к буру: %d из 3" % n, "Сбрасывай пар у бура", "Победи ледяного стража", "Забери Сердце льда"][stage]
		2: return ["Зеркальный храм: замков %d из 3" % n, "Возьми сердце с алтаря", "Беги с сердцем к кораблю!"][stage]
	match pl:
		4: return ["Замани молнии в мачты: %d из 3" % n, "Забери заряд из катушки", "Донеси заряд до ракеты"][stage]
		5: return ["Отнеси жемчуг в раковину: %d из 3" % n, "Враги рядом с медузой: прогони их" if heat > 0.5 else "Веди медузу к ракете, держись рядом"][stage]
		6: return ["Выжги железы: %d из 3" % n, "Введи снотворное в сердце", "Держись у сердца, следи за ударами"][stage]
	return ["Повтори песню грибов: %d из 3" % n, "Доведи Ростка до станции" if not sprout.is_empty() else "Вернись к грибу-матери"][stage]


func marks() -> Array:
	if not on or done:
		return []
	var q: Dictionary = sim.world.quest
	var out: Array = []
	match pl:
		0:
			if stage == 2:
				out.append(_mid(sim.hatches[SEA]))
			for i in towers.size():
				if stage < 2 and known.has(i) and (stage == 1 or not towers[i].on):
					out.append(_mid(towers[i].c))
		1:
			if stage == 0:
				var busy := false
				for r in rods:
					busy = busy or r.by > 0
					if r.by == 0 and not r.in:
						out.append(r.pos)
				if busy:
					out = [_mid(q.drill)]
			else:
				out.append(core if stage >= 2 else _mid(q.drill))
		2: out.append(_mid(q.temple) if stage < 2 else (sim.world.crash if by > 0 else core))
		3: out.append(_mid(q.choir) if stage == 0 or sprout.is_empty() else sim.camp.pad)
		4: out.append(_mid(q.choir) if stage < 2 else (sim.camp.pad if by > 0 else core))
		5:
			if stage == 0:
				var busy := rods.any(func(r): return r.by > 0)
				for r in rods:
					if r.by == 0 and not r.in and not busy:
						out.append(r.pos)
				if busy:
					out = [_mid(q.choir)]
			elif not jelly.is_empty():
				out.append(jelly.pos)
		6:
			for g in glands:
				if g.id != 0:
					out.append(_mid(g.c))
			if stage > 0:
				out.append(_mid(q.choir))
	return out


func snap() -> Dictionary:
	var d := {"d": done, "s": stage, "tx": goal_text() if on else "", "n": n}
	var wk := PackedFloat32Array()
	for p in sim.players.values():
		if p.get("work", 0.0) > 0.0:
			wk.append_array([p.id, p.work])
	d.wk = wk
	if not on:
		return d
	var ob := PackedFloat32Array()
	for w in towers:
		if w.t > 0.0 and not w.on:
			ob.append_array([O_CHARGE, w.c.x + 0.5, w.c.y + 0.5, w.t / TOWER_T])
		elif pl == 4 and w.on and stage == 0:
			ob.append_array([O_CHARGE, w.c.x + 0.5, w.c.y + 0.5, w.t / BOLT_HOLD])
	for r in rods:
		if not r.in and not done:
			ob.append_array([O_ROD, r.pos.x, r.pos.y, r.by])
	if pl == 1:
		if stage == 1:
			d.pr = [prog, heat]
		elif stage == 3:
			ob.append_array([O_ICE, core.x, core.y, 0])
	elif pl == 2:
		d.mi = ori
		if stage == 1:
			var c := _mid(sim.world.quest.temple)
			ob.append_array([O_FIRE, c.x, c.y - 1.0, 0])
		elif stage == 2:
			ob.append_array([O_FIRE, core.x, core.y, by])
			d.left = [left, full]
	elif pl == 3:
		for i in lit:
			var c := _mid(sim.world.quest.shrooms[i])
			ob.append_array([O_LIT, c.x, c.y, i])
		if not sprout.is_empty():
			ob.append_array([O_SPROUT, sprout.pos.x, sprout.pos.y, sprout.hp / SPROUT_HP])
	elif pl == 4 and stage == 2 and not done:
		ob.append_array([O_FIRE, core.x, core.y, by])
	elif pl == 5 and not jelly.is_empty():
		ob.append_array([O_JELLY, jelly.pos.x, jelly.pos.y, jelly.i / maxf(1.0, way.size() - 1.0)])
	elif pl == 6 and stage == 2:
		d.pr = [prog, heat]
	d.ob = ob
	return d


## Отладка: --quest=N — сразу попасть на нужный шаг
func debug(p: Dictionary, k: int) -> void:
	sim.enemies.clear()
	p.maxhp = 9999.0
	p.hp = 9999.0
	var q: Dictionary = sim.world.quest
	match pl:
		0:
			for w in towers:
				if k >= 2:
					w.on = true
					sim._set_tile(0, w.c.x, w.c.y, T.TOWER_ON)
			p.pos = _mid(towers[0].c) + Vector2(0, 1.4)
			if k == 1:
				towers[0].t = 8.0
			if k >= 2:
				stage = 1
				n = 3
			if k >= 3:
				stage = 2
				p.pos = _mid(sim.hatches[SEA]) + Vector2(0, 2.5)
			if k >= 4:
				p.zone = SEA + 1
				p.pos = sim.bunkers[SEA].entry
			if k == 5:
				p.pos = _mid(sim.bunkers[SEA].valves[0]) + Vector2(0, 1)
			if k >= 5:
				sim._start_generator(p, sim.bunkers[SEA].gen)
				sim.enemies.clear()
			if k == 6:
				for c in sim.bunkers[SEA].valves:
					open_valve(SEA + 1, c)
				p.pos = _mid(sim.bunkers[SEA].pod) + Vector2(0, 1.2)
				sim.enemies.clear()
		1:
			p.pos = _mid(rods[0].pos) + Vector2(0.4, 1.0) if k == 0 else _mid(q.drill) + Vector2(0.6, 3.0)
			if k >= 1:
				for r in rods:
					r.in = true
				n = 3
				stage = 1
				prog = 0.6 if k == 1 else 0.999
				heat = 0.4
			if k == 3:
				stage = 3
				core = p.pos + Vector2(2.5, 0.5)
		2:
			p.pos = _mid(q.temple) + Vector2(0, 2)
			if k >= 1:
				stage = 1
				n = 3
				for c in q.locks:
					sim._set_tile(0, c.x, c.y, T.LOCK_ON)
			if k == 2:
				_take_heart(p)
		3:
			p.pos = _mid(q.choir) + Vector2(1, 4)
			if k >= 1:
				stage = 1
				n = 3
				_hatch()
		4:
			p.pos = _mid(q.choir) + Vector2(0, 4)
			if k >= 1:
				stage = 1
				n = 3
				for w in towers:
					w.on = true
					w.t = 30.0
					sim._set_tile(0, w.c.x, w.c.y, T.TOWER_ON)
			if k >= 2:
				_far(p, T.MOTHER)
		5:
			p.pos = _mid(rods[0].pos) + Vector2(0.4, 1.0) if k == 0 else _mid(q.choir) + Vector2(1, 5)
			if k >= 1:
				for r in rods:
					r.in = true
				n = 3
				_wake()
		6:
			p.pos = _mid(glands[0].c) + Vector2(0, 4) if k == 0 else _mid(q.choir) + Vector2(0, 6)
			if k == 0:
				glands[0].id = sim.spawn_enemy(Defs.GLAND, _mid(glands[0].c), 0).id
			if k >= 1:
				stage = 1
				n = 3
				for g in glands:
					g.id = 0
			if k >= 2:
				_far(p, T.MOTHER)
