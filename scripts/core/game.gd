extends Node
## Игровая сессия: генерирует карты, гоняет симуляцию (у хоста), шлёт/принимает сеть, обрабатывает ввод.

var cfg: Dictionary
var maps: Array = []
var world: Dictionary
var bunkers: Array = []
var sim: Sim = null
var snap: Dictionary = {}
var snap_time := 0.0
var my_id := 1
var view: Control
var fx: Array = []
var msgs: Array = []
var send_t := 0.0
var net_fx: Array = []
var snap_n := 0
var input_t := 0.0
var acc := 0.0
var show_skills := false
var quest_ui := QuestUI.new()
var touch: TouchPad = null
var touch_skill := ""       # на телефоне первое касание показывает навык, второе вкладывает очко
var hack := {}             # мини-игра взлома: {"seq": [0..3], "i": n, "t": сек}
var show_map := false
var show_help := false
var show_pause := false
var help_t := 12.0
var over_handled := false
var new_helmets: Array = []
var seen_bunkers := {}     # где уже бывал
var loot: Array = []        # недавно подобранное: {"k", "a", "age"}
var card_t := 7.0          # заставка с названием планеты
var ready_peers := {}
var wait_t := 10.0
var running := false
var local_aim := Vector2.ZERO
var last_mv := Vector2.ZERO
var names := {}
var ammo_t := 0.0              # вопрос «сколько патронов бросить»: сколько ещё висит
var ammo_w := 0
var pings: Array = []          # метки: {"by", "k", "pos", "z", "age"}
var pending := {}              # возвращается игрок: номер -> {"key", "grids"}
var save_t := 6.0
var saved_night := -1
var raw: Dictionary = {}       # снимок без сглаживания
# плавность: у хоста между шагами симуляции, у гостя между снимками
var before := {}               # где все были до последнего шага
var buf: Array = []            # последние снимки: {"t", "pos"}
var clock := INF               # разница между своими часами и часами хоста
var jit := 0.0                 # разброс прихода снимков
var delay := 0.07
# предсказание своего движения у гостя
var pred := Vector2.ZERO
var pred_v := Vector2.ZERO
var fix_err := 0.0           # последнее расхождение с хостом
var fix_t := 0.0             # сколько секунд оно не проходит
var pred_fix := Vector2.ZERO   # поправка от хоста, вносим её плавно
var heard := 0.0               # когда пришёл последний снимок
var pred_z := -1
var walk := 5.6
var track: Array = []          # [время, где я был по своему расчёту]
var sent := {}                 # номер ввода -> когда отправлен
var seq := 0
var sent_mv := Vector2.INF
const RAZE := 0.6             # сколько держать ПКМ, чтобы снести
var wall_t := 0.0             # сколько держим клавишу стены
var mark := {}                 # метка стройки: cell, ok, own, hot, hold
var raze_t := 0.0             # сколько держим ПКМ на своей постройке
var raze_at := Vector2i.ZERO
var built := Vector2i.ZERO    # куда поставили последнюю стену, пока держим клавишу
var eye := Vector2i.ZERO      # половина экрана в клетках, о которой знает хост
var eye_t := 0.0
var walls := {}                # клетки, занятые постройками


func _ready() -> void:
	my_id = multiplayer.get_unique_id()
	quest_ui.game = self
	for id in cfg.players:
		names[int(id)] = cfg.players[id].name
	var got: Array = WorldGen.unpack(cfg.map) if cfg.has("map") else []
	cfg.erase("map")
	world = got[0] if not got.is_empty() else WorldGen.overworld(WorldGen.wid(int(cfg.seed), int(cfg.get("planet", 0))))
	Quest.SEA = int(world.get("sea", 8))     # в картах до 1.5 было 8 бункеров
	WorldGen.houses = not world.has("sea")
	maps = [world.grid]
	for i in world.hatches.size():
		var b: Dictionary = got[i + 1] if not got.is_empty() else WorldGen.bunker(int(cfg.seed) + int(cfg.get("planet", 0)) * 7, i, int(cfg.get("planet", 0)))
		bunkers.append(b)
		maps.append(b.grid)
	if multiplayer.is_server():
		sim = Sim.new()
		sim.setup(cfg, maps, world, bunkers)
		for id in sim.players:
			sim.players[id].key = str(Net.keys.get(id, ""))
		if not Net.loaded.is_empty():
			Saves.apply(sim, Net.loaded)
			Net.loaded = {}
		Net.session = self
		if Net.debug.has("play"):
			bot = Bot.new(self)
		if Net.debug.has("ui"):
			show_pause = Net.debug.ui == "pause"
			if Net.debug.ui == "crate":
				_debug_crate()
			if Net.debug.ui == "rocket":
				sim.players[1].pos = sim.camp.pad + Vector2(-3.5, 3.2)
				sim.camp.stage = int(Net.debug.get("stage", "1"))
				sim.camp.prog = float(Net.debug.get("prog", "0.5"))
				sim.camp.parts = 5
				sim.camp.fuel = 3
				for gg in sim.camp.goals:
					gg.known = true
				card_t = 0.0
			if Net.debug.ui == "set":
				_open_settings.call_deferred()
			show_skills = Net.debug.ui == "skills"
			show_map = Net.debug.ui == "map"
			if Net.debug.ui == "hack":
				hack = {"seq": [0, 1, 2, 3, 1, 0], "i": 2, "t": 60.0}
			if Net.debug.ui == "over":
				sim.over = true
		if Net.debug.has("night"):
			sim.phase_t = Defs.DAY_LEN - 3.0
		if Net.debug.has("day"):
			sim.day = int(Net.debug.day)
		if Net.debug.has("shot"):
			card_t = 0.0
		if Net.debug.has("give"):
			card_t = 0.0
			for p in sim.players.values():
				p.food = 9
				p.slots = [6, 8, 10]
				p.w = 6
				p.up[6] = Defs.up_code(3, 2)
				if Net.debug.has("guns"):
					# --guns=14+15+16
					var gs: PackedStringArray = Net.debug.guns.split("+")
					for gi in mini(3, gs.size()):
						p.slots[gi] = int(gs[gi])
					p.w = p.slots[0]
				p.bag[1] = [18, 2, 0]
				p.bag[4] = [Defs.CORE, 1, 0]
				p.ammo = Defs.AMMO_MAX.duplicate()
				p.scrap = 100
				p.sp = 5
				if Net.debug.has("grown"):
					for q in Defs.SKILLS:
						p.sk[q.id] = 1 + (Defs.hash2(q.name.length(), int(q.pos.x * 99)) % int(q.max))
		if Net.debug.has("boss"):
			var bp: Vector2 = sim.players[1].pos + Vector2(6, 0)
			for bt in Net.debug.boss.split("+"):
				sim.spawn_enemy(int(bt), bp, 0)
				bp += Vector2(0, 5)
		if Net.debug.has("at") and Net.debug.at.begins_with("spot"):
			for h in sim.hap.spots:
				if h.kind == int(Net.debug.at.trim_prefix("spot")):
					sim.players[1].pos = h.pos + Vector2(0.9, 1.0)
					break
		elif Net.debug.get("at", "") == "forge":
			# --at=forge --prog=1..3: комната апгрейдов на нужной стадии
			for q in sim.forge.list:
				var fb: Dictionary = bunkers[q.zone - 1]
				var fp: Dictionary = sim.players[1]
				fp.zone = q.zone
				sim._start_generator(fp, fb.gen)
				sim.enemies.clear()
				fp.pos = Forge.mid(fb.forge.at) + Vector2(0.4, 1.7)
				for o in sim.players.values():
					if o != fp:
						o.zone = q.zone
						o.pos = fp.pos + Vector2(-2.2, 0.6)
				var pr := int(Net.debug.get("prog", "0"))
				if pr >= 1:
					sim.forge._put(fp, q)
				if pr >= 2:
					sim.forge._start(q, fp)
				if pr == 3:
					sim.forge._step_done(q)
					fp.pos = Forge.mid(fb.forge.lava) + Vector2(-1.0, 0.8)
				while pr == 4 and q.st == Forge.WORK:
					sim.forge._step_done(q)
				break
		elif Net.debug.has("at") and sim.players.has(1):
			var xy: PackedStringArray = Net.debug.at.split(",")
			if xy.size() == 2:
				sim.players[1].pos = Vector2(float(xy[0]), float(xy[1]))
			elif Net.debug.at == "water":
				# --at=water: у берега, откуда можно перепрыгнуть вправо
				var gw: Grid = maps[0]
				for i in 90000:
					var q := Vector2(20 + (i * 7) % 260, 20 + (i * 13) % 257)
					if gw.walkable(int(q.x), int(q.y)) and gw.flags(int(q.x) + 1, int(q.y)) & Defs.F_WATER and Sim.leap_dist(gw, q + Vector2(0.5, 0.5), Vector2.RIGHT, 9.0, 0) > 5.0:
						sim.players[1].pos = q + Vector2(0.5, 0.5)
						break
			elif Net.debug.at.begins_with("hatch"):
				var hn := int(Net.debug.at.trim_prefix("hatch"))
				sim.players[1].pos = Vector2(WorldGen.door_pos(world.hatches[hn], hn)) + Vector2(float(Net.debug.get("dx", "0.5")), float(Net.debug.get("dy", "3.5")))
				if Net.debug.has("ride"):
					sim.players[1].pos = Vector2(world.hatches[hn]) + Vector2(0.5, 0.4)
					sim._ride(sim.players[1], hn + 1)
					sim.players[1].lift = float(Net.debug.ride)
			else:
				# --at=cliff: под самым большим утёсом
				var gg: Grid = maps[0]
				var top := 0
				for yy in range(20, gg.h - 20, 2):
					for xx in range(25, gg.w - 25, 2):
						if not gg.walkable(xx, yy):
							continue
						var n := 0
						for dy in range(-9, 1):
							for dx in range(-9, 10, 2):
								var q := gg.at(xx + dx, yy + dy)
								n += 1 if q == Defs.T.CLIFF else (-1 if q == Defs.T.DEEP else 0)
						if n > top and n < 60:
							top = n
							sim.players[1].pos = Vector2(xx + 0.5, yy + 0.5)
		if Net.debug.has("quest") and sim.players.has(1):
			sim.camp.quest.debug(sim.players[1], int(Net.debug.quest))
			card_t = 0.0
			if Net.debug.ui == "tune" if Net.debug.has("ui") else false:
				quest_ui.open_tune()
			elif Net.debug.has("ui"):
				quest_ui.open_radio()
				quest_ui.node = 5
				quest_ui.typed = 9999.0
		if Net.debug.has("bunker") and sim.players.has(1):
			var bz := int(Net.debug.get("bz", "0"))
			sim.players[1].zone = bz + 1
			sim.players[1].pos = bunkers[bz].entry
			for q in sim.players.values():
				q.zone = bz + 1
				q.pos = bunkers[bz].entry
			if Net.debug.bunker == "on":
				sim._start_generator(sim.players[1], bunkers[bz].gen)
				sim.enemies.clear()
			if Net.debug.bunker == "gen" or Net.debug.bunker == "on":
				sim.players[1].pos = Vector2(bunkers[bz].gen) + Vector2(0.5, 2.5)
			if Net.debug.has("gear"):
				# --gear=вид: встать у прибора
				for o in Gear.objs(bunkers[bz]):
					if o.k == int(Net.debug.gear):
						sim.players[1].pos = Gear.mid(o) + Vector2(-0.5, 1.5)
						break
		raw = sim.snapshot()
		snap = raw
		if Net.debug.get("ui", "") == "ammo":
			ammo_t = 60.0
			ammo_w = 6
		if Net.debug.get("ui", "") == "ping":
			for i in 3:
				pings.append({"by": 1, "pos": sim.players[1].pos + Vector2.from_angle(i * 1.3 + 0.5) * (4.0 + i * 11.0), "z": 0, "age": -1.0})
		multiplayer.peer_disconnected.connect(_on_peer_left)
	view = load("res://scripts/view/view.gd").new()
	view.game = self
	add_child(view)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if Settings.touch:
		touch = TouchPad.new()
		touch.game = self
		view.add_child(touch)
	if not multiplayer.is_server():
		rpc_id(1, "peer_ready")
	else:
		_check_all_ready()


func _on_peer_left(id: int) -> void:
	if sim:
		sim.remove_player(id)
	ready_peers.erase(id)
	pending.erase(id)


func can_return(key: String) -> bool:
	if sim == null or sim.over or not running:
		return false
	return sim.away.has(key) or sim.players.values().any(func(p): return p.key == key and p.id != my_id)


## Знакомый гость вернулся: отправляем ему нынешнюю карту, дальше ждём peer_ready
func take_back(id: int, key: String) -> void:
	for p in sim.players.values():
		if p.key == key:
			# старое соединение ещё не закрылось само
			var old: int = p.id
			_on_peer_left(old)
			Net.players.erase(old)
			Net._kick(old)
	var m: Dictionary = sim.away[key]
	Net.players[id] = {"name": m.name, "color": m.color, "helmet": m.helmet, "look": m.look}
	Net.keys[id] = key
	names[id] = m.name
	pending[id] = {"key": key, "grids": maps.map(func(g): return g.t.duplicate())}
	Net.rpc_id(id, "begin", {"seed": cfg.seed, "mode": cfg.mode, "players": Net.players, "planet": sim.camp.planet, "map": WorldGen.pack(world, bunkers), "ship": sim.ship != null})


func _check_all_ready() -> void:
	var need := 0
	for id in cfg.players:
		if int(id) != 1:
			need += 1
	if ready_peers.size() >= need:
		running = true


@rpc("any_peer", "reliable")
func peer_ready() -> void:
	if not multiplayer.is_server():
		return
	var from := multiplayer.get_remote_sender_id()
	if pending.has(from):
		var q: Dictionary = pending[from]
		pending.erase(from)
		if not sim.come_back(q.key, from, Net.players[from]):
			Net._kick(from)
			return
		ready_peers[from] = true
		# что успело измениться, пока он загружался
		for z in maps.size():
			var arr := PackedInt32Array()
			var was: PackedByteArray = q.grids[z]
			for i in was.size():
				if was[i] != maps[z].t[i]:
					arr.append_array([i % maps[z].w, i / maps[z].w, maps[z].t[i]])
			if not arr.is_empty():
				rpc_id(from, "rcv_tiles", z, arr)
		return
	if not cfg.players.has(from):
		return
	ready_peers[multiplayer.get_remote_sender_id()] = true
	_check_all_ready()


## Хосту нужно знать, сколько нам видно: зверь не должен возникать на экране
func _tell_view(delta: float) -> void:
	eye_t -= delta
	if view == null or view.shaft.on or view.cw <= 0.0 or view.size.x <= 0.0 or not is_inside_tree():
		return
	var half := Vector2i(ceili(view.size.x / view.cw * 0.5), ceili(view.size.y / view.cw * 0.5))
	if view.fp_on():
		half = Vector2i(34, 34)       # от первого лица видно во все стороны до тумана
	if half != eye and eye_t < 14.5 or eye_t <= 0.0:
		eye = half
		eye_t = 15.0
		act("view:%d:%d" % [half.x, half.y])


func act(a: String) -> void:
	if a in ["bar", "tur", "camp"] and not mark.is_empty():
		built = mark.cell
		a += ":%d:%d" % [mark.cell.x, mark.cell.y]
	if sim:
		sim.action(my_id, a)
	else:
		rpc_id(1, "rcv_action", a)


## Что сейчас под прицелом: место для стройки или своя постройка. ПКМ держат, чтобы снести
func _mark(delta: float, busy: bool) -> void:
	var mine := me_arr()
	busy = busy or (not mine.is_empty() and int(mine[Defs.P_FL]) & 32 != 0)
	var p := me_arr()
	mark = {}
	if busy or p.is_empty() or int(p[Defs.P_ST]) != 0 or float(p[Defs.P_LIFT]) != 0.0 or not hack.is_empty() or quest_ui.kind != "":
		raze_t = 0.0
		return
	var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
	var z := int(p[Defs.P_Z])
	var c := Sim.aim_cell(pos, local_aim, 1.8 if touch else Sim.REACH)
	var ok := Sim.can_place(maps[z], pos, c)
	var own := false
	var hurt := false      # постройка побита: повторное нажатие чинит
	var st: PackedFloat32Array = snap.st
	for k in range(0, st.size(), 7):
		if int(st[k + 3]) == z and floori(st[k + 1]) == c.x and floori(st[k + 2]) == c.y:
			ok = false
			own = int(st[k + 6]) == int(p[Defs.P_COL])
			hurt = int(st[k]) != 2 and st[k + 4] < 0.99
	for q in snap.pl:
		if int(q[Defs.P_Z]) == z and floori(q[Defs.P_X]) == c.x and floori(q[Defs.P_Y]) == c.y:
			ok = false
	var hot := not touch and (Settings.down(KEY_R) or Settings.down(KEY_T))
	# снос: держим ПКМ на одной и той же постройке
	if own and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not touch:
		if c != raze_at:
			raze_t = 0.0
		raze_at = c
		raze_t += delta
		if raze_t >= RAZE:
			raze_t = -0.6      # ждём, пока хост уберёт постройку
			act("raze:%d:%d" % [c.x, c.y])
	else:
		raze_t = 0.0
	var sk: PackedByteArray = p[Defs.P_SK]
	var can := int(p[Defs.P_SCRAP]) >= maxi(1, 4 - (int(sk[Defs.skill_index("build")]) if sk.size() > 0 else 0))
	if not own and not hurt and not can:
		return
	mark = {"cell": c, "ok": ok, "own": own, "fix": hurt, "hot": hot, "hold": clampf(raze_t / RAZE, 0.0, 1.0)}
	# держишь клавишу стены и ведёшь прицелом — стены встают одна за другой
	wall_t = wall_t + delta if not touch and Settings.down(KEY_R) else 0.0
	if ok and can and c != built and wall_t > 0.25:
		act("bar")


func me_arr() -> Array:
	if snap.is_empty():
		return []
	for p in snap.pl:
		if int(p[Defs.P_ID]) == my_id:
			return p
	return []


func _process(delta: float) -> void:
	if Net.debug.has("shot"):
		show_help = Net.debug.get("ui", "") == "help"
	_sound(delta)
	help_t -= delta
	card_t -= delta
	for i in range(loot.size() - 1, -1, -1):
		loot[i].age += delta
		if loot[i].age > 5.0:
			loot.remove_at(i)
	if help_t <= 0.0 and show_help and help_t > -1.0:
		show_help = false
	var menu := show_pause or show_skills or show_map or over_handled or quest_ui.kind == "radio" or ammo_t > 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu else (Input.MOUSE_MODE_CAPTURED if view.fp_on() and not Settings.is_test() else Input.MOUSE_MODE_HIDDEN)
	if touch:
		var tm := me_arr()
		if not tm.is_empty():
			local_aim = touch.aim_point(Vector2(tm[Defs.P_X], tm[Defs.P_Y]), snap.en, int(tm[Defs.P_Z]))
	else:
		local_aim = view.screen_to_world(view.get_local_mouse_position())
	_mark(delta, menu)
	var inp := _gather_input()
	if sim:
		if not running:
			wait_t -= delta
			if wait_t <= 0.0:
				running = true
		else:
			sim.set_input(my_id, inp)
			acc += 0.0 if show_pause and Net.is_solo else delta
			var steps := 0
			while acc >= 1.0 / 60.0 and steps < 4:
				if acc < 2.0 / 60.0 or steps == 3:
					before = _places()
				sim.update(1.0 / 60.0)
				acc -= 1.0 / 60.0
				steps += 1
			if steps == 4:
				acc = 0.0
		raw = sim.snapshot()
		snap = _blend(before, {}, clampf(acc * 60.0, 0.0, 1.0))
		snap_time = Time.get_ticks_msec() / 1000.0
		var f: Array = raw.fx
		_autosave(delta)
		sim.events.clear()
		_consume_fx(f)
		_flush_changes()
		if Net.debug.has("hold") and sim.players.has(1):
			# --hold=0..1: заморозить поездку в лифте на этой доле, --up=1 — едем наверх
			var hp: Dictionary = sim.players[1]
			var hc := sim.lift_cell(hp.zone, hp.pos)
			hp.pos = Vector2(hc) + Vector2(0.5, 0.45)
			hp.lift = Sim.LIFT_T * (1.0 - float(Net.debug.hold))
			hp.lift_to = 0 if Net.debug.has("up") else 1
		if Net.debug.has("fly") and sim.time > float(Net.debug.fly):
			Net.debug.erase("fly")
			sim.camp.launched = true
		if sim.ship and sim.ship.go >= 0:
			Net.next_planet(sim.ship.go, sim.carry_over())
			if not is_inside_tree():
				return
		if sim.camp.launched:
			sim.camp.launched = false
			_fly_on()
			if not is_inside_tree():
				return
		if multiplayer.get_peers().size() > 0:
			net_fx.append_array(f)
			send_t -= delta
			if send_t <= 0.0:
				send_t = 1.0 / 30.0
				snap_n += 1
				for pid in ready_peers:
					var raw := var_to_bytes(_snap_for(pid))
					rpc_id(pid, "rcv_snap", raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size())
				net_fx = []
	else:
		input_t -= delta
		if input_t <= 0.0 or (inp.mv != sent_mv and Net.allow(1, "myinput", 60.0)):
			input_t = 1.0 / 30.0
			seq += 1
			sent_mv = inp.mv
			sent[seq] = Time.get_ticks_msec() / 1000.0
			sent.erase(seq - 120)
			rpc_id(1, "rcv_input", inp.mv, inp.aim, inp.fire, inp.use, seq)
		if not raw.is_empty():
			_smooth(delta, sent_mv)
	_tell_view(delta)
	quest_ui.tick(delta)
	if lost_for() > 8.0:
		# не ждём, пока соединение умрёт само: сразу пробуем вернуться
		Net._lost()
		return
	ammo_t = maxf(0.0, ammo_t - delta)
	if ammo_t > 0.0 and (me_arr().is_empty() or int(me_arr()[Defs.P_W]) != ammo_w or int(me_arr()[Defs.P_ST]) != 0):
		ammo_t = 0.0
	for q in pings:
		q.age += delta
	pings = pings.filter(func(q): return q.age < 8.0)
	if not hack.is_empty():
		hack.t -= delta
		var m0 := me_arr()
		if m0.is_empty() or int(m0[Defs.P_ST]) != 0:
			hack = {}
		elif hack.t <= 0.0:
			hack = {}
			act("hack:fail")
	# возраст эффектов и сообщений
	for e in fx:
		e.age += delta
	fx = fx.filter(func(e): return e.age < maxf(1.5, float(e.get("l", 0.0))))
	for m in msgs:
		m.age += delta
	msgs = msgs.filter(func(m): return m.age < 6.0)
	if not snap.is_empty() and int(snap.tm[5]) == 1 and not over_handled:
		over_handled = true
		var me := me_arr()
		if not me.is_empty():
			new_helmets = Net.finish_game({"home": int(snap.tm[6]) == -1, "nights": int(snap.tm[3]), "kills": int(me[Defs.P_KILLS]), "name": me[Defs.P_NAME],
				"mode": cfg.mode, "date": Time.get_date_string_from_system()}, int(snap.tm[9]), int(me[Defs.P_REVS]))
		if sim:
			Saves.erase(Net.is_solo)


## Снимок для одного игрока: только его зона и окрестности. Предметы и постройки — раз в 5 снимков.
func _snap_for(pid: int) -> Dictionary:
	var zone := 0
	var pos := Vector2.ZERO
	for p in raw.pl:
		if int(p[Defs.P_ID]) == pid:
			zone = int(p[Defs.P_Z])
			pos = Vector2(p[Defs.P_X], p[Defs.P_Y])
			if int(p[Defs.P_ST]) == 2:
				# погибший смотрит глазами первого живого
				for q in raw.pl:
					if int(q[Defs.P_ST]) != 2:
						zone = int(q[Defs.P_Z])
						pos = Vector2(q[Defs.P_X], q[Defs.P_Y])
						break
	var near := func(a: PackedFloat32Array, n: int, r: float) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		for k in range(0, a.size(), n):
			if int(a[k + 3]) == zone and absf(a[k + 1] - pos.x) < r and absf(a[k + 2] - pos.y) < r:
				out.append_array(a.slice(k, k + n))
		return out
	var d := raw.duplicate()
	d.fx = net_fx
	d.en = near.call(raw.en, 8, 48.0)
	d.bu = near.call(raw.bu, 6, 38.0)
	if snap_n % 5 == 0:
		d.it = near.call(raw.it, 4, 40.0)
		d.st = near.call(raw.st, 7, 40.0)
	else:
		d.erase("it")
		d.erase("st")
	d.me = [sim.players[pid].seq, sim.time - sim.players[pid].seq_t, sim.players[pid].walk] if sim.players.has(pid) else [0, 0.0, 5.6]
	return d


## Где сейчас все игроки и враги: номер -> [место, зона, прицел]; враги под отрицательными номерами
func _places() -> Dictionary:
	var o := {}
	for p in sim.players.values():
		o[p.id] = [p.pos, p.zone, p.inp.aim]
	for e in sim.enemies:
		o[-e.id] = [e.pos, e.zone, e.pos]
	return o


## Снимок raw с местами между a и b. Пустое b — берём места из самого raw
func _blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var s := raw.duplicate()
	s.pl = []
	for p0 in raw.pl:
		var p: Array = p0.duplicate()
		var id := int(p[Defs.P_ID])
		var to: Array = b.get(id, [Vector2(p[Defs.P_X], p[Defs.P_Y]), int(p[Defs.P_Z]), Vector2(p[Defs.P_AX], p[Defs.P_AY])])
		var at: Array = a.get(id, to)
		var w: Vector2 = to[0]
		var aim: Vector2 = to[2]
		if at[1] == to[1] and at[0].distance_to(w) < 2.5:
			# снимок опоздал: продолжаем движение, но не сквозь стены
			w = at[0].lerp(w, k) if k <= 1.0 else Sim.slide(maps[to[1]], walls, to[1], w, (w - at[0]) * (k - 1.0))
			aim = at[2].lerp(aim, k)
		if to[1] == int(p[Defs.P_Z]):
			p[Defs.P_X] = w.x
			p[Defs.P_Y] = w.y
			p[Defs.P_AX] = aim.x
			p[Defs.P_AY] = aim.y
		s.pl.append(p)
	var en: PackedFloat32Array = raw.en.duplicate()
	for i in range(0, en.size(), 8):
		var id := -int(en[i + 7])
		var to: Array = b.get(id, [Vector2(en[i + 1], en[i + 2]), int(en[i + 3])])
		var at: Array = a.get(id, to)
		if at[1] == to[1] and to[1] == int(en[i + 3]):
			var w: Vector2 = at[0].lerp(to[0], k) if at[0].distance_to(to[0]) < 2.5 else to[0]
			en[i + 1] = w.x
			en[i + 2] = w.y
	s.en = en
	return s


## Гость: чужое движение показываем чуть позже, зато ровно; своё считаем сами, не дожидаясь хоста
func _smooth(dt: float, mv: Vector2) -> void:
	delay = lerpf(delay, clampf(0.045 + jit * 2.0, 0.05, 0.2), minf(1.0, dt))
	var t: float = Time.get_ticks_msec() / 1000.0 - clock - delay
	var i := buf.size() - 1
	while i > 0 and buf[i - 1].t > t:
		i -= 1
	if i <= 0:
		snap = _blend(buf[0].pos, buf[0].pos, 0.0) if not buf.is_empty() else raw
	else:
		var a: Dictionary = buf[i - 1]
		var b: Dictionary = buf[i]
		# снимок опоздал — недолго продолжаем движение
		snap = _blend(a.pos, b.pos, clampf((t - a.t) / maxf(0.001, b.t - a.t), 0.0, 2.0))
	snap_time = raw.tm[4] + clock
	# хост молчит — стоим, иначе потом отбросит назад
	_predict(dt, Vector2.ZERO if lost_for() > 0.6 else mv)


## Сколько секунд от хоста ничего не слышно
func lost_for() -> float:
	return 0.0 if sim or heard == 0.0 else Time.get_ticks_msec() / 1000.0 - heard


func _predict(dt: float, mv: Vector2) -> void:
	var me := me_arr()
	if me.is_empty():
		pred_z = -1
		return
	var q: Array = []
	for p in raw.pl:
		if int(p[Defs.P_ID]) == my_id:
			q = p
	var srv := Vector2(q[Defs.P_X], q[Defs.P_Y])
	var z := int(q[Defs.P_Z])
	var now := Time.get_ticks_msec() / 1000.0
	if z != pred_z or srv.distance_to(pred) > 6.0:
		pred = srv
		pred_z = z
		pred_v = Vector2.ZERO
		pred_fix = Vector2.ZERO
		track.clear()
	elif int(q[Defs.P_ST]) != 0 or float(q[Defs.P_LIFT]) != 0.0 or int(q[Defs.P_FL]) & 50 or float(q[Defs.P_LEAP]) > 0.0:
		# рывок, лифт, ранение: ведёт хост
		pred = pred.lerp(srv, minf(1.0, dt * 22.0))
		track.clear()
	else:
		var g: Grid = maps[z]
		var tile := g.at(floori(pred.x), floori(pred.y))
		var tm: float = Defs.TILES[tile][4]
		var want := mv.limit_length(1.0) * walk * (tm if tm > 0.0 else 1.0)
		if tile == Defs.T.ICE:
			pred_v = pred_v.lerp(want * 1.25, minf(1.0, dt * 2.2))
		else:
			pred_v = want
		pred = Sim.slide(g, walls, z, pred, pred_v * minf(dt, 0.1))
		var part := pred_fix * minf(1.0, dt * 9.0)
		pred_fix -= part
		# поправка хоста тоже не проходит сквозь стены; если за полсекунды не дошли — встаём сразу
		var was := pred
		pred = Sim.slide(g, walls, z, pred, part)
		part = pred - was
		fix_t = fix_t + dt if fix_err > 0.45 else 0.0
		if fix_t > 0.5:
			part = srv - pred
			pred = srv
			pred_fix = Vector2.ZERO
			fix_t = 0.0
		for w in track:
			w[1] += part
		track.append([now, pred])
		if track.size() > 240:
			track.pop_front()
	me[Defs.P_X] = pred.x
	me[Defs.P_Y] = pred.y


## Сверка с хостом: сравниваем не с тем, где я сейчас, а с тем, где был при том же вводе
func _settle(me: Array) -> void:
	walk = clampf(float(me[2]), 0.0, 30.0)
	if track.is_empty() or not sent.has(int(me[0])):
		return
	var t: float = sent[int(me[0])] + clampf(float(me[1]), 0.0, 1.0)
	if t < track[0][0] or t > track[-1][0] + 0.05:
		return
	var at: Vector2 = track[-1][1]
	for i in range(track.size() - 1, 0, -1):
		if track[i - 1][0] <= t:
			var k := clampf((t - track[i - 1][0]) / maxf(0.001, track[i][0] - track[i - 1][0]), 0.0, 1.0)
			at = track[i - 1][1].lerp(track[i][1], k)
			break
	for p in raw.pl:
		if int(p[Defs.P_ID]) != my_id or int(p[Defs.P_Z]) != pred_z:
			continue
		var err := Vector2(p[Defs.P_X], p[Defs.P_Y]) - at
		fix_err = err.length()
		# пока бежишь, мелкая разница — это просто дрожь связи; догонять её значит дёргать картинку
		var calm := 0.03 if sent_mv.length() < 0.1 else 0.08 + minf(0.25, jit * walk)
		if fix_err < calm:
			pred_fix = Vector2.ZERO
			return
		if err.length() > 2.5:
			pred += err
			pred_fix = Vector2.ZERO
			for q in track:
				q[1] += err
		else:
			pred_fix = err * (1.0 - calm / fix_err)


## Сохраняем на рассвете, на закате и раз в полторы минуты
func _autosave(dt: float) -> void:
	save_t -= dt
	if save_t <= 0.0 or (saved_night >= 0 and saved_night != int(raw.tm[1])):
		save_t = 90.0
		Saves.write(self)
	saved_night = int(raw.tm[1])
	if Net.debug.has("asm") and sim.ship and sim.time > 0.5 and sim.hull.lvl[sim.camp.planet] == 0:
		# --asm: отсек начинает собираться сам
		sim.hull.lvl[sim.camp.planet] = 1
		sim.ship._raise(sim.camp.planet)
	if Net.debug.has("dump") and sim.time > float(Net.debug.dump):
		Saves.write(self)
		var p: Dictionary = sim.players[1]
		print("СОСТОЯНИЕ планета ", sim.camp.planet, " день ", sim.day, " лом ", p.scrap, " оружие ", p.slots, " карман ", p.bag, " улучшения ", p.up, " место ", p.pos.round(), " построек ", sim.structs.size(), "/", sim.struct_map.size(), " врагов ", sim.enemies.size(), " находок ", sim.hap.spots.size(), " ящиков ", sim.stock.size(), " вещей ", sim.items.size(), " квест ", sim.camp.quest.get("step"), " время ", snappedf(sim.time, 0.1))
		get_tree().quit()


## Сколько ящиков в бункере ещё не пусто: [осталось, всего]
func crates_left(z: int) -> Array:
	var n := 0
	var b: Dictionary = bunkers[z - 1]
	for c in b.crates:
		if maps[z].at(c.x, c.y) != Defs.T.CRATE_OPEN:
			n += 1
	return [n, b.crates.size()]


var step_t := 0.0
var heart_t := 0.0
var was_night := -1
var bot                 # игрок-автомат (--play), только для проверок
var was_sp := 0
var was_lift := 0.0


## Мы между планетами, на палубе «Зари»?
func is_ship() -> bool:
	return cfg.get("ship", false)


## Музыка и фон по обстановке, шаги, сердце, смена дня и ночи
func _sound(dt: float) -> void:
	var m := me_arr()
	if snap.is_empty() or m.is_empty():
		return
	var pl := int(cfg.get("planet", 0))
	var z := int(m[Defs.P_Z])
	var night := int(snap.tm[1])
	var launch := int(snap.cp.st) >= 3
	Sfx.mood = "launch" if launch else ("bunker" if z > 0 else ("night" if night == 1 else str(pl)))
	if is_ship():
		Sfx.mood = "ship"
	if not launch:
		for k in range(0, snap.en.size(), 8):
			var et := int(snap.en[k])
			if int(snap.en[k + 3]) == z and Defs.ENEMIES[et].has("boss") and Vector2(snap.en[k + 1], snap.en[k + 2]).distance_to(view.cam) < 24.0 and (snap.en[k + 4] < 1.0 or not Defs.LAIR_BOSS.has(et)):
				Sfx.mood = ("bossrage%d" if snap.en[k + 4] < 0.4 else "boss%d") % pl
	if launch and z == 0:
		Sfx.set_air("rocket", 0.9)
	elif is_ship():
		Sfx.set_air("air_ship", 0.5)
	elif z > 0:
		Sfx.set_air("airb", 0.55)
	else:
		Sfx.set_air("air%d" % pl, 0.42 + 0.5 * float(snap.cp.we))
	var lf := absf(float(m[Defs.P_LIFT]))
	if lf > 0.0 and was_lift <= 0.0:
		Sfx.play("lift", 0.8)
	was_lift = lf
	if was_night >= 0 and night != was_night:
		Sfx.play("alarm" if night == 1 else "dawn", 0.75)
	was_night = night
	if z > 0 and not is_ship():
		seen_bunkers[z] = true
	var sp := int(m[Defs.P_SP])
	if sp < was_sp and show_skills:
		Sfx.play("grow", 0.7)
	was_sp = sp
	if int(m[Defs.P_ST]) != 0:
		return
	step_t -= dt
	var v: Vector2 = view.moving.get(my_id, Vector2.ZERO)
	if v.length() > 1.5 and step_t <= 0.0:
		step_t = clampf(1.7 / v.length(), 0.18, 0.42)
		Sfx.play("step%d" % (randi() % 3), 0.42, 1.25 if z > 0 else 1.0)
	heart_t -= dt
	if float(m[Defs.P_HP]) / float(m[Defs.P_MHP]) < 0.3 and heart_t <= 0.0:
		heart_t = 0.95
		Sfx.play("heart", 0.8)


func _flush_changes() -> void:
	if sim.changes.is_empty():
		return
	for z in sim.changes:
		var arr: PackedInt32Array = sim.changes[z]
		for i in range(0, arr.size(), 3):
			view.tile_changed(z, arr[i], arr[i + 1], arr[i + 2])
		for pid in ready_peers:
			rpc_id(pid, "rcv_tiles", z, arr)
	sim.changes.clear()


func _consume_fx(list: Array) -> void:
	for e in list:
		if e.type == "hack":
			if int(e.pid) == my_id:
				var seq := []
				for i in 6:
					seq.append(randi() % 4)
				hack = {"seq": seq, "i": 0, "t": 6.0}
		elif e.type == "tune" or e.type == "radio":
			if int(e.pid) == my_id:
				if e.type == "tune":
					quest_ui.open_tune()
				else:
					quest_ui.open_radio()
		elif e.type == "ping":
			pings = pings.filter(func(q): return q.by != int(e.by))
			pings.append({"by": int(e.by), "pos": Vector2(e.x, e.y), "z": int(e.z), "age": 0.0})
			Sfx.play("note2", 0.6)
		elif e.type == "loot":
			if int(e.pid) == my_id:
				Sfx.play("pick", 0.55, 1.0, 0.08)
				var merged := false
				for q in loot:
					if q.k == int(e.k) and q.age < 2.5:
						q.a += int(e.a)
						q.age = 0.0
						merged = true
				if not merged:
					loot.append({"k": int(e.k), "a": int(e.a), "age": 0.0})
					if loot.size() > 7:
						loot.pop_front()
		elif e.type == "msg":
			if int(e.pid) == 0 or int(e.pid) == my_id:
				msgs.append({"text": e.text, "c": Color(e.c), "age": 0.0})
				if msgs.size() > 6:
					msgs.pop_front()
		else:
			var c: Dictionary = e.duplicate()
			c.age = 0.0
			fx.append(c)
			if view:
				Sfx.event(e, view.cam, view.zone, true)
				if e.type == "boom" and int(e.z) == view.zone:
					view.shake = maxf(view.shake, clampf(e.r * 1.6 - Vector2(e.x, e.y).distance_to(view.cam) * 0.35, 0.0, 7.0))


func _gather_input() -> Dictionary:
	var mv := Vector2.ZERO
	if not hack.is_empty() or quest_ui.kind != "":
		return {"mv": mv, "aim": local_aim, "fire": false, "use": false}
	if bot and sim and sim.players.has(my_id):
		var bi: Dictionary = bot.step(get_process_delta_time())
		local_aim = bi.aim
		last_mv = bi.mv
		return bi
	if touch and not Net.debug.has("bot"):
		last_mv = touch.move
		return {"mv": touch.move, "aim": local_aim, "fire": touch.firing, "use": touch.use}
	if Settings.down(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		mv.y -= 1
	if Settings.down(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		mv.y += 1
	if Settings.down(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		mv.x -= 1
	if Settings.down(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		mv.x += 1
	if view.fp_on():
		mv = view.fp.steer(mv)
	var fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not show_skills and not show_map and not show_pause and ammo_t <= 0.0
	if Net.debug.has("bot") and sim and sim.players.has(my_id):
		# отладочный бот: стреляет в ближайшего врага и пятится
		var p: Dictionary = sim.players[my_id]
		var e = sim._nearest_enemy(p.zone, p.pos, 14.0)
		if e != null:
			local_aim = e.pos
			fire = true
			mv = (p.pos - e.pos).normalized() * 0.6
			if p.slots[1] >= 0:
				sim._select(p, int(sim.time / 4.0) % 3)
	if Net.debug.get("at", "") == "water":
		mv = Vector2(0.02, 0)
	if Net.debug.has("auto"):
		# отладка плавности: ходим кругами и меряем шаги на экране
		var w := Time.get_ticks_msec() / 1000.0
		mv = Vector2.from_angle(floorf(w / 1.5) * 2.4) if fmod(w, 6.0) < 5.0 else Vector2.ZERO
		_measure()
	last_mv = mv
	if Net.debug.has("leap") and sim and sim.time > 6.0:
		act("dash")
	return {"mv": mv, "aim": local_aim, "fire": fire, "use": Settings.down(KEY_E) and (view == null or view.hud == null or view.hud.aim.holds())}


## Ракета улетела: везём модуль планеты на корабль, следующую планету выбирают там
func _fly_on() -> void:
	sim.hull.got[sim.camp.planet] = 1
	Net.board_ship(sim.camp.planet, sim.carry_over())


func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and sim and is_inside_tree():
		Saves.write(self)


## Сколько патронов к оружию в руках
func ammo_left() -> int:
	var me := me_arr()
	if me.is_empty():
		return 0
	var a: String = Defs.WEAPONS[int(me[Defs.P_W])].ammo
	return 0 if a == "" else int(me[Defs.P_AL + Defs.AMMO_KEYS.find(a)])


## Что предложить: десятая часть, четверть, половина, всё
func ammo_picks() -> Array:
	var n := ammo_left()
	return [maxi(1, n / 10), maxi(1, n / 4), maxi(1, n / 2), n]


func drop_ammo(n: int) -> void:
	ammo_t = 0.0
	act("ammo:%d" % n)


func _exit_tree() -> void:
	if Net.session == self:
		Net.session = null
	if sim and sim.camp:
		sim.camp.sim = null


func _hack_key(k: int) -> void:
	var dir := -1
	match k:
		KEY_W, KEY_UP: dir = 0
		KEY_D, KEY_RIGHT: dir = 1
		KEY_S, KEY_DOWN: dir = 2
		KEY_A, KEY_LEFT: dir = 3
		KEY_ESCAPE:
			hack = {}
			return
	if dir < 0:
		return
	if dir != hack.seq[hack.i]:
		hack = {}
		act("hack:fail")
		return
	hack.i += 1
	if hack.i >= hack.seq.size():
		hack = {}
		act("hack:ok")


var settings_box: Control = null


func _open_settings() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.004, 0.02, 0.022, 0.95)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	bg.add_child(col)
	col.add_child(load("res://scripts/ui/settings_panel.gd").new())
	var b := Button.new()
	b.text = "Готово"
	b.focus_mode = Control.FOCUS_NONE
	var L := preload("res://scripts/ui/lobby.gd")
	b.add_theme_stylebox_override("normal", L._box(Color(0.55, 0.38, 0.08), L.ACC))
	b.add_theme_stylebox_override("hover", L._box(Color(0.75, 0.52, 0.12), Color.WHITE))
	b.add_theme_font_override("font", Defs.font)
	b.pressed.connect(_close_settings)
	col.add_child(b)
	bg.theme = Theme.new()
	bg.theme.default_font = Defs.font
	view.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_box = bg
	# по центру и целиком на экране, какой бы ни была вкладка, окно и размер интерфейса
	var fit := func():
		var need := col.get_combined_minimum_size()
		var k := minf(1.0, minf((bg.size.y - 32.0) / need.y, (bg.size.x - 32.0) / need.x))
		col.scale = Vector2(k, k)
		col.size = need
		col.position = (bg.size - need * k) * 0.5
	bg.resized.connect(fit)
	col.minimum_size_changed.connect(fit)
	fit.call()


func _close_settings() -> void:
	if settings_box:
		Sfx.play("back", 0.7)
		settings_box.queue_free()
		settings_box = null


## Вид сверху или от первого лица: у каждого игрока свой, меняется прямо в игре
func _swap_view() -> void:
	if Settings.touch:
		return
	Sfx.play("click", 0.6)
	Settings.put("fp", not bool(Settings.data.fp))


func _ui(id: String) -> void:
	match id:
		"resume":
			show_pause = false
		"help":
			show_help = not show_help
			help_t = -5.0
		"lobby":
			Net.back_to_lobby()
		"view": _swap_view()
		"set":
			Sfx.play("click", 0.7)
			_open_settings()
		"quit":
			if sim:
				Saves.write(self)
			Net.profile.erase("back")
			Net.leave()
			Net.to_lobby.emit()


func _input(ev) -> void:
	if ev is InputEventMouseMotion:
		if view and view.fp_on() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			view.fp.look(ev.screen_relative)
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_MIDDLE:
		# колёсико ставит метку туда, куда смотрит курсор
		if ev.pressed and cfg.mode == "coop" and not show_skills and not show_map and not show_pause and not snap.is_empty():
			var at: Vector2 = view.screen_to_world(view.get_local_mouse_position())
			act("ping:%d:%d" % [roundi(at.x * 10.0), roundi(at.y * 10.0)])
		return
	var key := Settings.canon(ev.physical_keycode) if ev is InputEventKey else 0
	if ammo_t > 0.0 and ev.is_pressed():
		var pick := -1
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			pick = view.hud.ammo_at(ev.position)
			if pick < 0:
				ammo_t = 0.0
				return
		elif ev is InputEventKey and key >= KEY_1 and key <= KEY_4:
			pick = key - KEY_1
		elif ev is InputEventKey and (key == KEY_ESCAPE or key == KEY_U) and not ev.echo:
			ammo_t = 0.0
			return
		if pick >= 0:
			drop_ammo(ammo_picks()[pick])
			return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var over := not snap.is_empty() and int(snap.tm[5]) == 1
		if not hack.is_empty():
			_hack_key(key)
			return
		if quest_ui.kind != "":
			quest_ui.key(key)
			return
		match key:
			KEY_SPACE: act("dash")
			KEY_Q: act("shield")
			KEY_E:
				if not view.hud.aim.press():
					act("interact")
			KEY_F: act("eat")
			KEY_R: act("bar")
			KEY_T: act("tur")
			KEY_G: act("camp")
			KEY_C: act("drone")
			KEY_L: act("flash")
			KEY_1, KEY_2, KEY_3:
				act("w:%d" % (key - KEY_1))
			KEY_X: act("stim")
			KEY_Y: act("gun")
			KEY_U:
				# с Shift — сразу половину, без вопросов
				if ev.shift_pressed:
					drop_ammo(ammo_picks()[2])
				elif ammo_left() > 0:
					ammo_t = 6.0
					ammo_w = int(me_arr()[Defs.P_W])
				else:
					drop_ammo(1)
			KEY_K, KEY_TAB:
				Sfx.play("click", 0.5)
				show_skills = not show_skills
				show_map = false
			KEY_M:
				show_map = not show_map
				show_skills = false
			KEY_V: _swap_view()
			KEY_F1:
				show_help = not show_help
				help_t = -5.0
			KEY_EQUAL, KEY_KP_ADD:
				view.zoom(2)
			KEY_MINUS, KEY_KP_SUBTRACT:
				view.zoom(-2)
			KEY_ENTER, KEY_KP_ENTER:
				if over and multiplayer.is_server():
					Net.back_to_lobby()
			KEY_ESCAPE:
				if settings_box:
					_close_settings()
				elif show_skills or show_map:
					show_skills = false
					show_map = false
				elif not over:
					show_pause = not show_pause
	elif ev is InputEventMouseButton and ev.pressed:
		if settings_box:
			return
		if quest_ui.kind != "":
			if ev.button_index == MOUSE_BUTTON_LEFT:
				quest_ui.click(ev.position)
			return
		var bid: String = view.button_at(ev.position) if ev.button_index == MOUSE_BUTTON_LEFT and (show_pause or over_handled) else ""
		if bid != "":
			_ui(bid)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not view.hud.aim.wheel(-1):
				act("wp")
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not view.hud.aim.wheel(1):
				act("wn")
		elif ev.button_index == MOUSE_BUTTON_LEFT and show_skills:
			var id: String = view.skill_at(ev.position)
			if touch and id != touch_skill:
				touch_skill = id
			elif id != "":
				act("skill:" + id)


# ------------------------------------------------------------------ RPC

@rpc("any_peer", "unreliable_ordered")
func rcv_input(mv: Vector2, aim: Vector2, fire: bool, use: bool, n: int) -> void:
	var from := multiplayer.get_remote_sender_id()
	if sim and Net.allow(from, "input", 120.0):
		# NaN и бесконечность испортили бы симуляцию всем
		if not mv.is_finite() or not aim.is_finite():
			return
		mv = mv.clampf(-1.0, 1.0).limit_length(1.0)
		aim = aim.clampf(-1000.0, 1000.0)
		sim.set_input(from, {"mv": mv, "aim": aim, "fire": fire, "use": use, "seq": n})


@rpc("any_peer", "reliable")
func rcv_action(a: String) -> void:
	if sim and a.length() <= 24 and Net.allow(multiplayer.get_remote_sender_id(), "act", 30.0):
		sim.action(multiplayer.get_remote_sender_id(), a)


@rpc("authority", "unreliable_ordered")
func rcv_snap(packed: PackedByteArray, raw_size: int) -> void:
	if raw_size <= 0 or raw_size > 4 << 20:
		return
	var s = bytes_to_var(packed.decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
	if not SnapCheck.ok(s, maps.size()):
		return
	if s.has("st"):
		walls.clear()
		for i in range(0, s.st.size(), 7):
			walls[Sim._k(int(s.st[i + 3]), floori(s.st[i + 1]), floori(s.st[i + 2]))] = true
	for k in ["it", "st"]:
		if not s.has(k):
			s[k] = raw.get(k, PackedFloat32Array())
	raw = s
	heard = Time.get_ticks_msec() / 1000.0
	# часы хоста: быстро верим самым быстрым снимкам, медленно — опоздавшим
	var off: float = Time.get_ticks_msec() / 1000.0 - float(s.tm[4])
	if absf(off - clock) > 0.5:
		clock = off
		buf.clear()
	else:
		jit = lerpf(jit, maxf(0.0, off - clock), 0.1)
		clock = lerpf(clock, off, 0.3 if off < clock else 0.03)
	var pos := {}
	for p in s.pl:
		pos[int(p[Defs.P_ID])] = [Vector2(p[Defs.P_X], p[Defs.P_Y]), int(p[Defs.P_Z]), Vector2(p[Defs.P_AX], p[Defs.P_AY])]
	for i in range(0, s.en.size(), 8):
		pos[-int(s.en[i + 7])] = [Vector2(s.en[i + 1], s.en[i + 2]), int(s.en[i + 3]), Vector2.ZERO]
	buf.append({"t": float(s.tm[4]), "pos": pos})
	if buf.size() > 14:
		buf.pop_front()
	if snap.is_empty():
		snap = raw
	if s.has("me"):
		_settle(s.me)
	_consume_fx(s.fx)


@rpc("authority", "reliable")
func rcv_tiles(zone: int, arr: PackedInt32Array) -> void:
	if zone < 0 or zone >= maps.size() or arr.size() % 3 != 0:
		return
	var g: Grid = maps[zone]
	for i in range(0, arr.size(), 3):
		if not g.inb(arr[i], arr[i + 1]) or arr[i + 2] < 0 or arr[i + 2] >= Defs.TILES.size():
			continue
		g.put(arr[i], arr[i + 1], arr[i + 2])
		view.tile_changed(zone, arr[i], arr[i + 1], arr[i + 2])


## Отладка: --ui=crate --crate=N — подойти к ящику и открыть его
func _debug_crate() -> void:
	await get_tree().create_timer(6.0).timeout
	var z: int = sim.players[1].zone
	var c: Vector2i = bunkers[z - 1].crates[int(Net.debug.get("crate", "4"))]
	for o in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if maps[z].walkable(c.x + o.x, c.y + o.y):
			sim.players[1].pos = Vector2(c + o) + Vector2(0.5, 0.5)
			break
	if Net.debug.has("pile"):
		# --pile: рядом с ящиком лежат два ствола и модуль — проверка выбора
		var at := Vector2(c) + Vector2(0.5, 1.3)
		sim._drop([Defs.ITEM_NAMES.find(Defs.WEAPONS[5].name), 5, 0], at + Vector2(-0.35, 0), z, -1.0)
		sim._drop([Defs.ITEM_NAMES.find(Defs.WEAPONS[6].name), 5, 0], at + Vector2(0.35, 0), z, -1.0)
		sim._drop([Defs.MOD0 + 1, 1], at, z, -1.0)
		return
	await get_tree().create_timer(1.2).timeout
	act("interact")


var _ms := {}

## Отладка (--auto): насколько ровно едут игроки на экране
func _measure() -> void:
	var now := Time.get_ticks_usec() / 1e6
	if sim:
		sim.enemies.clear()
		for p in sim.players.values():
			p.hp = p.maxhp
	for p in snap.get("pl", []):
		var id := int(p[Defs.P_ID])
		var w := Vector2(p[Defs.P_X], p[Defs.P_Y])
		var q: Dictionary = _ms.get(id, {"w": w, "t": now, "n": 0, "jump": 0, "worst": 0.0, "v": 0.0, "shake": 0.0})
		_ms[id] = q
		var d := w.distance_to(q.w)
		var dt: float = maxf(0.001, now - q.t)
		q.n += 1
		q.worst = maxf(q.worst, d)
		if d > 8.0 * dt + 0.12:
			q.jump += 1
		var mz := int(p[Defs.P_Z])
		if Sim._sunk(maps[mz], walls if sim == null else sim.struct_map, mz, w, 0.3) > 0.04 and float(p[Defs.P_LIFT]) == 0.0:
			q["wall"] = q.get("wall", 0) + 1
		q.shake += absf(d / dt - q.v)
		q.v = d / dt
		q.w = w
		q.t = now
		if q.n == 200:
			print("ПЛАВНОСТЬ ", "свой" if id == my_id else "чужой", " рывков ", q.jump, " худший шаг ", snappedf(q.worst, 0.01), " дрожь ", snappedf(q.shake / q.n, 0.02), " задержка ", snappedf(delay, 0.001), " разброс ", snappedf(jit, 0.001), " в стене ", q.get("wall", 0), " зона ", int(p[Defs.P_Z]), " карта ", hash(maps[int(p[Defs.P_Z])].t))
			_ms.erase(id)
