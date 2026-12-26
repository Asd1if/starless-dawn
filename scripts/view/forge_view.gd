class_name ForgeView
extends RefCounted
## Как выглядит комната апгрейдов. Пол и станки рисуются в общей сцене, поэтому становятся символами;
## поверх неё только то, что нужно прочитать: чего не хватает и куда бежать.

const MODEL := {"at": "forge", "wire": "fwire", "lava": "flava", "cool": "fcool"}


static func _px(v, w: Vector2) -> Vector2:
	return (w * v.APT - v.ofs_px).round()


## Жёлоб от станка к горну: по полу вбок, потом вверх
static func _path(b: Dictionary, k: String) -> PackedVector2Array:
	var a := Forge.mid(b[k])
	var e := Forge.mid(b.at) + Vector2({"wire": -0.9, "lava": 0.9, "cool": 0.0}[k], 0.6)
	return PackedVector2Array([a + Vector2(0, 0.35), Vector2(e.x, a.y + 0.35), e])


## Сколько пути уже залито: 0..1
static func _flow(v, k: int, on: bool) -> float:
	var key := "%d_%d" % [v.zone, k]
	v.forge_flow[key] = move_toward(v.forge_flow.get(key, 0.0), 1.0 if on else 0.0, v.get_process_delta_time() * (1.6 if on else 0.8))
	return v.forge_flow[key]


static func _along(p: PackedVector2Array, f: float) -> PackedVector2Array:
	var whole := p[0].distance_to(p[1]) + p[1].distance_to(p[2])
	var left := whole * f
	var out := PackedVector2Array([p[0]])
	for i in 2:
		var d := p[i].distance_to(p[i + 1])
		if left <= 0.0:
			break
		out.append(p[i].lerp(p[i + 1], minf(1.0, left / maxf(0.01, d))))
		left -= d
	return out


static func _line(v, p: PackedVector2Array, w: float, c: Color) -> void:
	for i in p.size() - 1:
		var a := _px(v, p[i])
		var b := _px(v, p[i + 1])
		v.actors.draw_rect(Rect2(a.min(b) - Vector2(w, w) * 0.5, (b - a).abs() + Vector2(w, w)), c)


static func floor_(v, s: Dictionary) -> void:
	var b: Dictionary = v.forge()
	var f := Forge.row(s, v.zone)
	var on := int(f[13]) if not f.is_empty() else 0
	for q in [["cool", 2], ["lava", 1]]:
		var p := _path(b, q[0])
		_line(v, p, 9.0, Color(0.30, 0.31, 0.33))
		_line(v, p, 7.0, Color(0.05, 0.05, 0.06))
		var k := _flow(v, q[1], on & (1 << q[1]) != 0)
		if k <= 0.01:
			continue
		var got := _along(p, k)
		_line(v, got, 5.0, Color(1.0, 0.36, 0.06) if q[1] == 1 else Color(0.16, 0.50, 0.95))
		# блики бегут к горну
		for i in 14:
			var at := _along(p, fmod(v.t * 0.35 + i / 14.0, 1.0) * k)
			var c := _px(v, at[at.size() - 1])
			v.actors.draw_rect(Rect2(c - Vector2(2, 1), Vector2(4, 2)), Color(1.0, 0.88, 0.35) if q[1] == 1 else Color(0.70, 0.95, 1.0))
	# площадка перед горном
	var o := _px(v, Forge.mid(b.at) + Vector2(-1.7, 0.75))
	for i in 9:
		v.actors.draw_rect(Rect2(o + Vector2(i * v.APT * 0.378, 0), Vector2(v.APT * 0.20, 3)), Color(0.80, 0.60, 0.12))


## Провод провисает дугой между двумя точками
static func _cable(v, a: Vector2, b: Vector2, live: bool) -> void:
	var sag := clampf(1.6 - a.distance_to(b) * 0.10, 0.3, 1.2)
	var was := _px(v, a)
	for i in range(1, 19):
		var k := i / 18.0
		var c := _px(v, a.lerp(b, k) + Vector2(0, sin(PI * k) * sag))
		v.actors.draw_line(was, c, Color(0.03, 0.03, 0.03), 4.0)
		v.actors.draw_line(was, c, Color(1.0, 0.62, 0.12) if not live or fmod(k - v.t * 0.8, 0.25) > 0.0 else Color(1.0, 0.98, 0.75), 2.0)
		was = c


static func station(v, s: Dictionary, k: String) -> void:
	var b: Dictionary = v.forge()
	var f := Forge.row(s, v.zone)
	var w := Forge.mid(b[k]) + Vector2(0, 0.4)
	if k != "at":
		v._prop(MODEL[k], w, Color.WHITE, 34.0)
		return
	var st := int(f[1]) if not f.is_empty() else 0
	v.rigs.big_seen = v.rigs.t
	var shake := Vector2(sin(v.t * 47.0) * 0.03, 0) if st == Forge.WORK else Vector2.ZERO
	v._blit(v.rigs.big_vp.get_texture(), v.rigs.big_region("forge_on" if st >= Forge.WORK else "forge"), w + shake, Rigs.big_foot(), 0.0, Color.WHITE, 0.0)
	if f.is_empty():
		return
	# оружие на лотке
	if st == Forge.LOADED or st == Forge.WORK:
		var c := _px(v, w) - Vector2(0, 13)
		var heat := (float(f[8]) + 0.3) / maxf(1.0, f[9]) if st == Forge.WORK else 0.0
		v.actors.draw_texture_rect_region(v.rigs.guns_vp.get_texture(), Rect2(c - Vector2(28, 10), Vector2(56, 20)), Rect2(int(f[2]) * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H), Color(1.0 + heat, 1.0 + heat * 0.25, 1.0 - heat * 0.5))
	if st == Forge.WORK:
		# дым из трубы, искры из топки
		for i in 8:
			var a := fmod(v.t * 0.6 + i / 8.0, 1.0)
			var c := _px(v, w) + Vector2(-14 + sin(i * 2.1 + v.t) * 6.0 * a, -76 - a * 40.0)
			var hot := float(f[10]) / Forge.LIVES
			v.actors.draw_circle(c, 3.0 + a * 7.0, Color(0.45 + hot * 0.4, 0.42 - hot * 0.15, 0.42 - hot * 0.25, (1.0 - a) * 0.7))
		for i in 10:
			var a := fmod(v.t * 1.7 + i * 0.37, 1.0)
			var c := _px(v, w) + Vector2((Defs.hash2(i, 3) % 40 - 20) * (0.4 + a), -18 - a * 22.0 + a * a * 26.0)
			v.actors.draw_rect(Rect2(c, Vector2(2, 2)), Color(1.0, 0.85 - a * 0.5, 0.25, 1.0 - a))
	# провод лежит, пока подключён, и тянется за тем, кто его несёт
	var from := Forge.mid(b.wire) + Vector2(0.2, 0.2)
	if int(f[13]) & 1:
		_cable(v, from, Forge.mid(b.at) + Vector2(-1.2, 0.3), true)
	elif st == Forge.WORK and int(f[11]) != 0:
		for p in s.pl:
			if int(p[Defs.P_ID]) == int(f[11]) and int(p[Defs.P_Z]) == v.zone:
				_cable(v, from, Vector2(p[Defs.P_X], p[Defs.P_Y] - 0.4), false)


static func lights(v, s: Dictionary, L: Array) -> void:
	var b: Dictionary = v.forge()
	var f := Forge.row(s, v.zone)
	var st := int(f[1]) if not f.is_empty() else 0
	var fl := 0.9 + 0.1 * sin(v.t * 17.0)
	L.append([Forge.mid(b.at) + Vector2(0, 1.0), 9.0 if st >= Forge.WORK else 4.0, Color(1.1, 0.55, 0.20) * fl * (1.0 if st >= Forge.WORK else 0.55), Vector2.RIGHT, 0.0])
	L.append([Forge.mid(b.lava) + Vector2(0, 0.4), 4.2, Color(1.0, 0.40, 0.10) * fl * 0.9, Vector2.RIGHT, 0.0])
	L.append([Forge.mid(b.cool) + Vector2(0, 0.4), 3.2, Color(0.25, 0.60, 0.95) * 0.7, Vector2.RIGHT, 0.0])
	L.append([Forge.mid(b.wire) + Vector2(0, 0.4), 3.2, Color(0.95, 0.75, 0.25) * 0.6, Vector2.RIGHT, 0.0])
	if st == Forge.WORK and int(f[13]) & 2:
		L.append([Vector2(Forge.mid(b.at).x + 0.9, Forge.mid(b.lava).y), 4.0, Color(1.0, 0.42, 0.10) * fl * 0.8, Vector2.RIGHT, 0.0])


# ------------------------------------------------------------------ поверх картинки

static func _pips(v, c: Vector2, lv: int, next: bool) -> void:
	for i in Defs.UP_MAX:
		var r := Rect2(c + Vector2((i - Defs.UP_MAX * 0.5) * 17.0, 0), Vector2(13, 7))
		var col := Color(1.0, 0.75, 0.25) if i < lv else Color(0.16, 0.19, 0.19, 0.9)
		if next and i == lv:
			col = col.lerp(Color(0.55, 1.0, 0.55), 0.5 + 0.5 * sin(v.t * 6.0))
		v.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.8))
		v.draw_rect(r, col)


static func over(v, s: Dictionary) -> void:
	var b: Dictionary = v.forge()
	var f := Forge.row(s, v.zone)
	if f.is_empty() or v.me.is_empty():
		return
	var st := int(f[1])
	var at := Forge.mid(b.at)
	var top: Vector2 = v.w2s(at - Vector2(0, 4.6))
	var far: float = at.distance_to(v.cam)
	match st:
		Forge.IDLE:
			if far < 6.0:
				v._text_c(top.x, top.y + 10, "Горн: +12% урона оружию", Color(1.0, 0.75, 0.40), 15)
		Forge.LOADED:
			if far > 9.0:
				return
			_pips(v, top - Vector2(0, 14), Defs.up_lv(int(f[3])), true)
			var have := int(v.me[Defs.P_SCRAP])
			var tx := [["лом %d из %d" % [have, int(f[4])], have >= int(f[4])]]
			if f[5] > 0.0:
				tx.append(["ядро босса %d из 1" % mini(1, Forge.cores(v.me)), Forge.cores(v.me) > 0])
			for i in tx.size():
				v._text_c(top.x, top.y + 14 + i * 20, tx[i][0], Color(0.65, 1.0, 0.60) if tx[i][1] else Color(1.0, 0.45, 0.35), 17)
			if f[14] > 0.0:
				v.draw_arc(v.w2s(at + Vector2(0, 0.9)), 30.0, -PI / 2, -PI / 2 + TAU * minf(1.0, f[14]), 40, Color(1.0, 0.80, 0.30), 6.0)
		Forge.DONE:
			var c: Vector2 = v.w2s(at - Vector2(0, 4.3 + 0.12 * sin(v.t * 3.0)))
			for i in 12:
				var a: float = v.t * 0.5 + TAU * i / 12.0
				v.draw_line(c + Vector2.from_angle(a) * 46.0, c + Vector2.from_angle(a) * (66.0 + 10.0 * sin(v.t * 4.0 + i)), Color(1.0, 0.85, 0.40, 0.7), 3.0)
			var tex: Texture2D = v.rigs.guns_vp.get_texture()
			var src := Rect2(int(f[2]) * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H)
			for o in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				v.draw_texture_rect_region(tex, Rect2(c - Vector2(73, 26) + o, Vector2(146, 52)), src, Color(0, 0, 0, 0.9))
			v.draw_texture_rect_region(tex, Rect2(c - Vector2(73, 26), Vector2(146, 52)), src)
			_pips(v, c - Vector2(0, 56), Defs.up_lv(int(f[3])), false)
		Forge.WORK:
			_task(v, b, f)


## Куда бежать: стрелка над станком и тающее кольцо времени
static func _task(v, b: Dictionary, f: PackedFloat32Array) -> void:
	var k := int(f[6])
	var col: Color = Forge.COL[k]
	var left := clampf(f[7], 0.0, 1.0)
	var mine := int(f[11]) == int(v.me[Defs.P_ID])
	var goal: String = "at" if k == Forge.WIRE and int(f[11]) != 0 else Forge.PLACE[k]
	var hurry := left < 0.35 and int(v.t * 8.0) % 2 == 0
	var p: Vector2 = v.w2s(Forge.mid(b[goal]) - Vector2(0, 0.2))
	var edge := Rect2(Vector2(70, 110), v.size - Vector2(140, 280))
	if not edge.has_point(p):
		p = p.clamp(edge.position, edge.end)
	v.draw_arc(p, 46.0, 0, TAU, 48, Color(0, 0, 0, 0.55), 9.0)
	v.draw_arc(p, 46.0, -PI / 2, -PI / 2 + TAU * left, 48, Color(1.0, 0.30, 0.22) if left < 0.35 else col, 6.0)
	if f[12] > 0.0:
		v.draw_arc(p, 34.0, -PI / 2, -PI / 2 + TAU * minf(1.0, f[12]), 40, Color.WHITE, 7.0)
	var y: float = p.y - 62.0 - 7.0 * absf(sin(v.t * 6.0))
	var tri := PackedVector2Array([Vector2(p.x - 15, y - 18), Vector2(p.x + 15, y - 18), Vector2(p.x, y)])
	v.draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(-5, -3), tri[1] + Vector2(5, -3), tri[2] + Vector2(0, 7)]), Color(0, 0, 0, 0.8))
	v.draw_colored_polygon(tri, col)
	var top := Vector2(p.x, y - 46.0)
	v._text_c(top.x, top.y - 6, "Подключай!" if k == Forge.WIRE and mine else Forge.DO[k], Color(1.0, 0.35, 0.28) if hurry else col.lightened(0.25), 22)
	# сделанные дела и промахи
	var n := int(f[9])
	for i in n:
		var c := top + Vector2((i - (n - 1) * 0.5) * 22.0, 12)
		v.draw_circle(c, 8.0, Color(0, 0, 0, 0.85))
		v.draw_circle(c, 6.0, Color(0.55, 1.0, 0.55) if i < int(f[8]) else (col if i == int(f[8]) else Color(0.25, 0.29, 0.29)))
	for i in int(f[10]):
		v._text_c(top.x + n * 11.0 + 12.0 + i * 18.0, top.y + 18, "✕", Color(1.0, 0.35, 0.28), 18)
