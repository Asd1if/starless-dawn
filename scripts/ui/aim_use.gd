class_name AimUse
extends RefCounted
## Вид от первого лица: трогаем то, на что смотрим. Если рядом несколько дел сразу,
## они показаны списком под прицелом: колёсико выбирает, E выполняет.

const T := Defs.T
# большие вещи стоят на нескольких клетках, в списке они одной строкой
const WIDE := [T.ROCKET, T.DOOR, T.MOTHER, T.DRILL, T.ALTAR, T.CRACK, T.CRYSTAL]

var h                      # hud.gd
var near: Array = []       # всё, до чего дотянуться: [вид, место, подпись, высота, всегда ли доступно]
var list: Array = []       # то из этого, на что смотрим
var key := ""              # что выбрано
var wheeled := false       # выбрал сам игрок колёсиком


func _init(hud) -> void:
	h = hud


func clear() -> void:
	near.clear()
	list.clear()
	key = ""
	wheeled = false


static func id_of(q: Array) -> String:
	return "%s:%d:%d" % [q[0], roundi(q[1].x * 10.0), roundi(q[1].y * 10.0)]


func picked() -> int:
	for i in list.size():
		if id_of(list[i]) == key:
			return i
	return -1


# ------------------------------------------------------------------ управление

## E. false — рядом вообще ничего нет, пусть решает сама игра
func press() -> bool:
	if not h.v.fp_on() or near.is_empty():
		return false
	var i := picked()
	if i < 0:
		return true
	if list[i][0] == "":
		return false
	# «держи E» срабатывает само, пока кнопка нажата
	if not list[i][2].begins_with("[держи"):
		h.game.act("use:" + key)
	return true


## Удержание E действует, только если выбрано то, что держат
func holds() -> bool:
	if not h.v.fp_on():
		return true
	var i := picked()
	return i >= 0 and list[i][2].begins_with("[держи")


func wheel(step: int) -> bool:
	if not h.v.fp_on() or list.size() < 2:
		return false
	key = id_of(list[posmod(maxi(0, picked()) + step, list.size())])
	wheeled = true
	Sfx.play("hover", 0.8, 1.0, 0.03)
	return true


# ------------------------------------------------------------------ что рядом и куда смотрим

func tick(s: Dictionary, g: Grid, p: Array) -> void:
	near.clear()
	list.clear()
	if float(p[Defs.P_LIFT]) != 0.0 or not h.game.hack.is_empty() or h.game.quest_ui.kind != "":
		key = ""
		return
	_collect(s, g, p)
	var eye: Vector2 = h.v.fp.eye2
	var dir := Vector2.from_angle(h.v.fp.yaw)
	var best := ""
	var bs := 99.0
	var ks := 99.0
	var wide := {}
	for q in near:
		var d: Vector2 = q[1] - eye
		var side := absf(d.cross(dir))
		if not q[4] and d.length() > 0.55 and (d.dot(dir) < 0.0 or side > q[5]):
			continue
		var sc := _miss(q)
		if q[6] != "":
			if wide.has(q[6]) and wide[q[6]][0] <= sc:
				continue
			if wide.has(q[6]):
				list.erase(wide[q[6]][1])
			wide[q[6]] = [sc, q]
		list.append(q)
	list.sort_custom(func(a, b): return id_of(a) < id_of(b))
	for q in list:
		var sc := _miss(q)
		if id_of(q) == key:
			ks = sc
		if sc < bs:
			bs = sc
			best = id_of(q)
	if ks > 90.0:
		wheeled = false
	# выбор колёсиком держится, пока вещь на виду; иначе берём ту, что ближе к прицелу
	if not wheeled and bs < ks - 0.12:
		key = best


## Насколько прицел мимо вещи, в метрах. Подписи без действия — в последнюю очередь
func _miss(q: Array) -> float:
	var cam: Camera3D = h.v.fp.cam
	var to := Vector3(q[1].x, q[3], q[1].y) - cam.global_position
	return (0.6 if q[4] else to.cross(-cam.global_basis.z).length()) + (0.0 if q[2].begins_with("[") else 0.5)


func _add(k: String, at: Vector2, tx: String, y := 0.6, always := false, half := 0.7, wide := "") -> void:
	if tx != "":
		near.append([k, at, tx, y, always, half, wide])


func _collect(s: Dictionary, g: Grid, p: Array) -> void:
	var zone: int = h.zone
	var cp: Dictionary = h.cp
	var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
	if int(p[Defs.P_FL]) & 32:
		_add("", pos, h._hint(s, g, p), 1.0, true)
		return
	for q in s.pl:
		var at := Vector2(q[Defs.P_X], q[Defs.P_Y])
		if q != p and int(q[Defs.P_ST]) == 1 and int(q[Defs.P_Z]) == zone and at.distance_to(pos) < 1.9:
			_add("h", at, "[держи E] Поднять %s" % q[Defs.P_NAME], 0.4, false, 0.9)
	_items(s, p, pos, zone)
	if zone > 0:
		var b: Dictionary = h.game.bunkers[zone - 1]
		var fr := Forge.row(s, zone)
		if not fr.is_empty() and not h.v.forge().is_empty():
			var what := "at"
			if int(fr[1]) == Forge.WORK:
				var k := int(fr[6])
				if k != Forge.WIRE:
					what = Forge.PLACE[k]
				elif int(fr[11]) == 0:
					what = "wire"
			_add("f", Forge.mid(b.forge[what]), Forge.hint(fr, b, g, pos, p), 1.0, false, 1.5 if what == "at" else 0.8)
		for o in Gear.objs(b):
			if Gear.mid(o).distance_to(pos) < 4.0:
				_add("g", Gear.mid(o), Gear.hint(b, s, zone, pos, p, Gear.mid(o)), 0.9, false, maxf(0.8, float(o.get("w", 1.6)) * 0.6))
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	for i in range(0, ev.size(), 6):
		var at := Vector2(ev[i + 1], ev[i + 2])
		if int(ev[i + 3]) == zone and at.distance_to(pos) < 1.9:
			_add("s", at, h._spot_hint(s, pos, p, at), 0.9, false, 0.9)
	if zone == 0 and cp.has("q"):
		_rods(cp, p, pos)
	var c := Vector2i(pos.floor())
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var tx = h._tile_hint(g, c.x + dx, c.y + dy, pos)
			if tx == null:
				continue
			var tt := g.at(c.x + dx, c.y + dy)
			var mid := Vector2(c.x + dx + 0.5, c.y + dy + 0.5)
			if tt == T.HATCH or tt == T.LADDER:
				# в кабине стоишь целиком: смотреть никуда не надо
				_add("l", mid, tx, 1.0, true)
			else:
				_add("t", mid, tx, 0.6, false, 0.7, str(tt) if tt in WIDE else "")


func _items(s: Dictionary, p: Array, pos: Vector2, zone: int) -> void:
	var it: PackedFloat32Array = s.it
	var pk := int(p[Defs.P_WM])
	for i in range(0, it.size(), 4):
		var at := Vector2(it[i + 1], it[i + 2])
		if int(it[i + 3]) != zone or at.distance_to(pos) > 1.5:
			continue
		var kind := int(it[i])
		if Sim.is_mod(kind):
			var mw: int = Defs.slot_weapon(pk, int(p[Defs.P_CUR]))
			if mw >= 0:
				var m: Dictionary = Defs.MODS[kind - Defs.MOD0]
				_add("m", at, "[E] Поставить модуль «%s» в %s: %s" % [m.name, Defs.WEAPONS[mw].name, m.desc.to_lower()], 0.15, false, 0.55)
			continue
		var wi: int = Sim._item_weapon(kind)
		if wi < 0:
			continue
		var take := true
		for q in Defs.SLOTS:
			# такое уже есть или есть пустой слот: подберётся само
			take = take and Defs.slot_weapon(pk, q) != wi and Defs.slot_weapon(pk, q) >= 0
		if take:
			_add("w", at, "[E] Взять: %s вместо %s" % [Defs.WEAPONS[wi].name, Defs.WEAPONS[int(p[Defs.P_W])].name], 0.15, false, 0.55)


## Стержни бура и жемчужины: ноша всегда под рукой
func _rods(cp: Dictionary, p: Array, pos: Vector2) -> void:
	var ob: PackedFloat32Array = cp.q.get("ob", PackedFloat32Array())
	var sea := int(cp.pl) == 5
	for i in range(0, ob.size(), 4):
		if int(ob[i]) != Quest.O_ROD:
			continue
		var at := Vector2(ob[i + 1], ob[i + 2])
		if int(ob[i + 3]) == int(p[Defs.P_ID]):
			var dr := Vector2(h.game.world.quest.drill) + Vector2(0.5, 0.5)
			var there := pos.distance_to(dr) < 3.4
			var tx := ("[E] Положить жемчужину в раковину" if there else "[E] Положить жемчужину") if sea else ("[E] Вставить стержень в бур" if there else "[E] Бросить стержень")
			_add("q", pos, tx, 1.0, true)
		elif ob[i + 3] < 1.0 and at.distance_to(pos) < 1.7:
			_add("q", at, "[E] Поднять жемчужину" if sea else "[E] Поднять стержень", 0.3)


# ------------------------------------------------------------------ рисунок

func draw() -> void:
	var now := picked()
	if now < 0:
		return
	var cx: float = h.size.x * 0.5
	var y: float = h.size.y * 0.5 + 46.0
	var sel: Array = list[now]
	if not sel[4]:
		# уголки вокруг выбранной вещи
		var c: Vector2 = h.v.fp.project(sel[1], sel[3])
		var r := clampf(260.0 / maxf(0.8, sel[1].distance_to(h.v.fp.eye2)), 40.0, 130.0) * (0.5 if sel[3] < 0.3 else 1.0)
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var e: Vector2 = c + q * r * 0.5
			h.draw_line(e, e - Vector2(q.x * 12.0, 0), h.C_ACC, 2.0)
			h.draw_line(e, e - Vector2(0, q.y * 12.0), h.C_ACC, 2.0)
	var many := list.size() > 1
	for i in list.size():
		var tx: String = list[i][2]
		var on := i == now
		var ek := Settings.label(KEY_E)
		tx = tx.replace("держи E", "держи " + ek).replace("[E]", "[%s]" % ek)
		if not on and tx.begins_with("["):
			tx = tx.get_slice("] ", 1)
		var fs := 15 if on else 13
		var tw: float = h.font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		h.draw_rect(Rect2(cx - tw * 0.5 - 12, y, tw + 24, 25), Color(0.0, 0.03, 0.03, 0.90 if on else 0.74))
		if on and many:
			h.draw_rect(Rect2(cx - tw * 0.5 - 12, y, 3, 25), h.C_ACC)
		h._text_c(cx, y + 17, tx, h.C_ACC if on else h.C_TXT.darkened(0.25), fs)
		y += 28.0
	if many:
		h.draw_rect(Rect2(cx - 72, y, 144, 19), Color(0.0, 0.03, 0.03, 0.74))
		h._text_c(cx, y + 13, "колёсико — выбрать", h.C_DIM, 12)
