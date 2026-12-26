extends Control
## Живой фон меню: место крушения и космонавт, который смотрит на курсор.
## Притворяется игровой сессией для view.gd.

var demo := true
var cfg := {"mode": "coop", "seed": 0}
var maps: Array = []
var world: Dictionary
var bunkers: Array = []
var sim = null
var snap := {}
var snap_time := 0.0
var my_id := 1
var fx: Array = []
var msgs: Array = []
var show_skills := false
var show_map := false
var show_help := false
var show_pause := false
var hack := {}
var quest_ui = null
var pings: Array = []
var ammo_t := 0.0
var new_helmets: Array = []
var names := {}
var local_aim := Vector2.ZERO
var view: Control
var t := 0.0
var show_tab := ""          # открытая вкладка внешности: под неё космонавт поворачивается и меняет пушки
var planet := 0
var place := Vector2.ZERO   # где стоит космонавт
var when := [2, 0, 60.0]    # день, ночь ли, время
var walk := {}              # напарники в комнате: ключ -> где сейчас стоит


## Каждый мир показывает себя по-своему: место крушения или вход в бункер, утро, день, закат или ночь
func _pick_view(id: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = id
	place = world.spawn + Vector2(1.2, 0.6)
	var n := mini(world.hatches.size(), Quest.SEA)
	var k := r.randi_range(0, n)
	if k < n:
		var d := Vector2(WorldGen.door_pos(world.hatches[k], k)) + Vector2(0.5, 3.2)
		if _free(d):
			place = d
	when = [[2, 0, 4.0], [2, 0, 60.0], [2, 0, Defs.DAY_LEN - 11.5], [2, 0, Defs.DAY_LEN - 11.5], [2, 1, Defs.NIGHT_LEN - 9.0]][r.randi_range(0, 4)]


func _free(w: Vector2) -> bool:
	return maps[0].walkable(floori(w.x), floori(w.y))


## Все, кто в комнате, стоят рядом; новенький приходит справа своим ходом
func _team(dt: float) -> void:
	var ids: Array = Net.players.keys() if Net.connected and not Net.is_solo else []
	ids.erase(Net.multiplayer.get_unique_id())
	ids.sort()
	var pl: Array = [snap.pl[0]]
	var spots: Array = []
	for o in [Vector2(2.7, 0.35), Vector2(-2.7, 0.35), Vector2(1.4, 2.3), Vector2(-1.4, 2.3), Vector2(4.6, 1.2), Vector2(4.0, 2.6), Vector2(-4.2, 1.6)]:
		if _free(place + o):
			spots.append(place + o)
	var now := {}
	for i in ids.size():
		var q: Dictionary = Net.players[ids[i]]
		var key: int = 10 + int(ids[i]) % 1000000
		var to: Vector2 = spots[i] if i < spots.size() else place + Vector2(2.7 + i, 0.35)
		var at: Vector2 = walk.get(key, to + Vector2(8.0, 0.0))
		now[key] = at.move_toward(to, dt * 4.5)
		var p := _person(key, now[key])
		p[Defs.P_COL] = int(q.color)
		p[Defs.P_HELM] = int(q.helmet)
		p[Defs.P_LOOK] = int(q.look)
		p[Defs.P_NAME] = str(q.name)
		# пока идёт — смотрит вперёд, потом поглядывает на тебя и по сторонам
		var a := (to - at).angle() if at.distance_to(to) > 0.1 else PI * 0.5 + (0.45 if to.x < place.x else -0.45) * -1.0 + 0.5 * sin(t * 0.7 + i * 2.0)
		p[Defs.P_AX] = now[key].x + cos(a) * 5.0
		p[Defs.P_AY] = now[key].y + sin(a) * 5.0
		pl.append(p)
	walk = now
	snap.pl = pl
	snap.pl[0][Defs.P_NAME] = Net.my_name if not ids.is_empty() else ""


func setup(seed_: int) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	cfg.seed = seed_
	planet = Net.planet
	cfg.planet = planet
	world = WorldGen.preview(WorldGen.wid(seed_, planet))
	maps = [world.grid]
	_pick_view(WorldGen.wid(seed_, planet))
	_make_snap()
	view = load("res://scripts/view/view.gd").new()
	view.game = self
	view.px = 3.0
	view.cw = view.px * view.APT
	view.ch = view.cw
	add_child(view)


func me_arr() -> Array:
	return snap.pl[0]


func _person(id: int, at: Vector2) -> Array:
	var p := []
	p.resize(Defs.P_SIZE)
	p.fill(0)
	p[Defs.P_ID] = id
	p[Defs.P_X] = at.x
	p[Defs.P_Y] = at.y
	p[Defs.P_HP] = 100.0
	p[Defs.P_MHP] = 100.0
	p[Defs.P_BAT] = 100.0
	p[Defs.P_MBAT] = 100.0
	p[Defs.P_W] = 1
	p[Defs.P_NAME] = ""
	p[Defs.P_COL] = Net.my_color
	p[Defs.P_HELM] = Net.my_helmet
	p[Defs.P_SK] = PackedByteArray()
	p[Defs.P_FX] = PackedByteArray()
	p[Defs.P_BAG] = PackedInt32Array()
	p[Defs.P_UP] = PackedByteArray()
	p[Defs.P_LOOK] = Defs.pack_look(Net.my_look)
	return p


func _make_snap() -> void:
	var p := _person(1, place)
	var e := PackedFloat32Array()
	snap = {"tm": [when[0], when[1], when[2], 0, t, 0, 0, 0, 0, 0], "pl": [p], "en": e, "bu": e, "it": e, "st": e, "fx": [], "cp": {"st": 0, "pa": 0, "fu": 0, "pr": 0.0, "hp": 1.0, "cd": 0.0, "pl": planet, "we": 0.0, "mk": e}}


func _process(dt: float) -> void:
	t += dt
	var p: Array = snap.pl[0]
	p[Defs.P_COL] = Net.my_color
	p[Defs.P_HELM] = Net.my_helmet
	p[Defs.P_HELM] = int(Net.trying.get("helmet", Net.my_helmet))
	var look: Dictionary = Net.my_look.duplicate()
	for k in Net.trying:
		if k != "helmet":
			look[k] = Net.trying[k]
	p[Defs.P_LOOK] = Defs.pack_look(look)
	p[Defs.P_W] = int(t / 1.8) % Defs.WEAPONS.size() if show_tab == "gun" else 1
	snap.tm[4] = t
	_team(dt)
	var m: Vector2 = view.screen_to_world(view.get_local_mouse_position())
	if show_tab != "":
		# на примерке стоит лицом, ранец показывает со спины, оружие — сбоку
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		var a: float = {"pack": -PI * 0.5 + 0.75 * sin(t * 0.8), "gun": 0.35 * sin(t * 0.8), "pattern": t * 0.9}.get(show_tab, PI * 0.5 + 0.6 * sin(t * 0.8))
		m = pos + Vector2.from_angle(a) * 5.0
	local_aim = m
	p[Defs.P_AX] = m.x
	p[Defs.P_AY] = m.y


func lost_for() -> float:
	return 0.0
