class_name Shaft
## Спуск в бункер: сцена в том же слое, что и мир, поэтому и пиксели, и символы те же.
## Лифт — та же кабина, что стоит в здании; в остальных входах лезут по лестнице или по тросу.

const DEEP := 900.0        # глубина в арт-пикселях
const LAMP := 112.0

var v: Control
var rect: ColorRect
var m: ShaderMaterial
var on := false
var kind := 0
var idx := 0
var depth := 0.0
var speed := 0.0
var down := true
var c := Vector2.ZERO      # где экипаж на экране


func _init(view: Control, vp: SubViewport) -> void:
	v = view
	rect = ColorRect.new()
	m = ShaderMaterial.new()
	m.shader = load("res://shaders/shaft.gdshader")
	rect.material = m
	rect.visible = false
	vp.add_child(rect)


## Затемнение: 0 — мир, 1 — сцена спуска
static func black(l: float) -> float:
	if l == 0.0:
		return 0.0
	var k := 1.0 - absf(l) / Sim.LIFT_T
	return smoothstep(0.22, 0.29, k) * (1.0 - smoothstep(0.74, 0.80, k))


## Затемнение поверх самой сцены на входе и выходе
static func fade(l: float) -> float:
	var k := 1.0 - absf(l) / Sim.LIFT_T
	return 1.0 - smoothstep(0.29, 0.34, k) * (1.0 - smoothstep(0.69, 0.74, k))


func update(l: float) -> void:
	on = black(l) >= 0.99
	rect.visible = on
	if not on:
		return
	var game = v.game
	var k := 1.0 - absf(l) / Sim.LIFT_T
	down = l > 0.0
	idx = v.zone - 1
	if v.zone == 0:
		idx = 0
		for i in game.world.hatches.size():
			if Vector2(game.world.hatches[i]).distance_to(v.cam) < Vector2(game.world.hatches[idx]).distance_to(v.cam):
				idx = i
	kind = 4 if BunkerGen.theme_of(idx) == 4 else WorldGen.entry_kind(idx)
	var q := smoothstep(0.27, 0.76, k)
	depth = roundf((q if down else 1.0 - q) * DEEP)
	speed = sin(PI * clampf((k - 0.27) / 0.49, 0.0, 1.0))


func scene(sz: Vector2) -> void:
	var pl: int = v._pl()
	c = Vector2(floorf(sz.x * 0.5), floorf(sz.y * 0.60))
	rect.size = sz
	var night: bool = int(v.game.snap.tm[1]) == 1
	m.set_shader_parameter("screen", sz)
	m.set_shader_parameter("cx", c.x)
	m.set_shader_parameter("top", depth - c.y)
	m.set_shader_parameter("time", v.t)
	m.set_shader_parameter("bottom", DEEP)
	m.set_shader_parameter("kind", kind)
	var so: Array = SOIL[pl]
	m.set_shader_parameter("soil", PackedVector3Array(so.map(func(q): return Vector3(q.r, q.g, q.b))))
	var sk: Color = Color(0.05, 0.08, 0.17) if night else SKY[pl]
	m.set_shader_parameter("sky", Vector3(sk.r, sk.g, sk.b))
	m.set_shader_parameter("gem", Vector3(GEM[pl].r, GEM[pl].g, GEM[pl].b))
	var b: Color = v.THEME_COL[BunkerGen.theme_of(idx)]
	m.set_shader_parameter("band", Vector3(b.r, b.g, b.b))
	m.set_shader_parameter("night", 1.0 if night else 0.0)


## Свет для ascii-шейдера: [x, y, радиус, цвет], координаты в тайлах сцены
func lights() -> Array:
	var out: Array = [[Vector2(c.x, c.y + depth - 16.0) / 15.0, 6.5, Color(0.95, 0.86, 0.66)]]
	var x := _lamp_x()
	for r in range(floori((depth - c.y) / LAMP) - 1, ceili((depth + c.y) / LAMP) + 2):
		if r < 0 or (kind == 3 and r % 2 == 1):
			continue
		for s in ([-1.0, 1.0] if kind == 0 or kind == 4 else [1.0 if r % 2 == 0 else -1.0]):
			var f := 1.0 if (r * 7) % 5 != 2 or sin(v.t * 21.0 + r) > -0.4 else 0.25
			out.append([Vector2(c.x + s * x, _lamp_y(r)) / 15.0, 7.0, Color(1.15, 0.82, 0.46) * f])
	return out


func ambient() -> Vector3:
	var d := 1.0 - clampf(depth / 240.0, 0.0, 1.0)
	var a := 0.40 + 0.45 * d * (0.35 if int(v.game.snap.tm[1]) == 1 else 1.0)
	return Vector3(a, a, a * 1.06)


func _lamp_x() -> float:
	return [36.0, 58.0, 22.0, 34.0, 36.0][kind]


func _lamp_y(r: int) -> float:
	return 56.0 + r * LAMP


func _box(a: Control, x: float, y: float, w: float, h: float, col: Color) -> void:
	a.draw_rect(Rect2(floorf(x), floorf(y), w, h), col)


func draw(a: Control) -> void:
	var top := depth - c.y
	var x := _lamp_x()
	for r in range(floori(top / LAMP) - 1, ceili((top + c.y * 2.0) / LAMP) + 1):
		if r < 0 or (kind == 3 and r % 2 == 1):
			continue
		var y := _lamp_y(r) - top
		for s in ([-1.0, 1.0] if kind == 0 or kind == 4 else [1.0 if r % 2 == 0 else -1.0]):
			var lx: float = c.x + s * x
			_box(a, lx - 3, y - 5, 7, 11, Color(0.16, 0.16, 0.16))
			_box(a, lx - 2, y - 4, 5, 9, Color(1.0, 0.86, 0.52))
			_box(a, lx - 1, y - 3, 2, 7, Color(1.0, 0.98, 0.85))
	var crew: Array = []
	for p in v.game.snap.pl:
		if absf(float(p[Defs.P_LIFT])) > 0.0 and int(p[Defs.P_Z]) == v.zone and v.poses.has(int(p[Defs.P_ID])) and Vector2(p[Defs.P_X], p[Defs.P_Y]).distance_to(v.cam) < 4.0:
			crew.append(v.poses[int(p[Defs.P_ID])])
	if kind == 0 or kind == 4:
		_car(a, crew)
	else:
		_climb(a, crew, top)
	# пыль и камешки летят навстречу
	for i in 22:
		var h := Defs.hash2(i, 61)
		var hw := x - 4.0
		var py := fposmod(float((h >> 9) % 700) - depth * (1.15 + (i % 4) * 0.2), c.y * 2.0)
		_box(a, c.x - hw + fmod(float(h % 997), hw * 2.0), py, 1, 1 + floorf(speed * 7.0), Color(0.75, 0.72, 0.62, 0.45))


func _sprite(a: Control, tex: Texture2D, at: Vector2) -> void:
	var r := Rect2((at - Vector2(Rigs.PLAYER_PX * 0.5, Rigs.PLAYER_PX * 0.5 + Rigs.foot(0.95, Rigs.PPA))).round(), Vector2(Rigs.PLAYER_PX, Rigs.PLAYER_PX))
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		a.draw_texture_rect(tex, Rect2(r.position + o, r.size), false, Color(0, 0, 0, 0.8))
	a.draw_texture_rect(tex, r, false)


func _car(a: Control, crew: Array) -> void:
	var tex: Texture2D = v.rigs.cab_vp.get_texture()
	var jolt := roundf(sin(v.t * 41.0) * speed * 0.7)
	var at := c + Vector2(0, 10 + jolt)
	var r := Rect2((at - Vector2(Rigs.CAB_W * 0.5, Rigs.cab_foot())).round(), Vector2(Rigs.CAB_W, Rigs.CAB_H))
	for x in [-17.0, 16.0]:
		_box(a, c.x + x - 1, 0, 3, c.y - 6, Color(0.04, 0.04, 0.05))
		_box(a, c.x + x, 0, 1, c.y - 6, Color(0.55, 0.58, 0.60))
	# груз противовеса проезжает навстречу
	var cy := c.y * 2.0 - fposmod((depth - DEEP * 0.5) * 2.0 + c.y, 4000.0)
	_box(a, c.x - 7, cy, 15, 34, Color(0.09, 0.10, 0.11))
	_box(a, c.x - 6, cy + 1, 13, 32, Color(0.42, 0.33, 0.14))
	_box(a, c.x - 6, cy + 9, 13, 2, Color(0.12, 0.11, 0.09))
	_box(a, c.x - 6, cy + 21, 13, 2, Color(0.12, 0.11, 0.09))
	a.draw_texture_rect_region(tex, r, Rect2(Rigs.CAB_W, 0, Rigs.CAB_W, Rigs.CAB_H))
	for i in crew.size():
		_sprite(a, crew[i], at + Vector2((i - (crew.size() - 1) * 0.5) * 13.0, -7.0))
	a.draw_texture_rect_region(tex, r, Rect2(Rigs.CAB_W * 2, 0, Rigs.CAB_W, Rigs.CAB_H))
	# искры с рельсов
	for s in [-1.0, 1.0]:
		for i in 6:
			var f := fmod(v.t * 2.6 + i * 0.167 + s * 0.3, 1.0)
			if speed > 0.4 and sin(v.t * 7.0 + s * 2.0) > -0.1:
				_box(a, c.x + s * (38.0 - f * (8.0 + i * 3.0)), c.y + (-1.0 if down else 1.0) * f * 34.0 + f * f * 16.0, 1, 2, Color(1.0, 0.85 - f * 0.4, 0.35))


func _climb(a: Control, crew: Array, top: float) -> void:
	var h := c.y * 2.0
	if kind == 3:
		var px := 0.0
		for y in range(0, int(h), 2):
			px = roundf(sin(v.t * 1.4 + y * 0.012) * 2.0)
			_box(a, c.x + px - 1, y, 3, 2, Color(0.07, 0.05, 0.03))
			_box(a, c.x + px, y, 1, 2, Color(0.80, 0.62, 0.36) if posmod(int(y + top) / 2, 3) > 0 else Color(0.48, 0.34, 0.18))
	else:
		var steel := Color(0.66, 0.50, 0.30) if kind == 1 else Color(0.60, 0.64, 0.66)
		for x in [-8.0, 7.0]:
			_box(a, c.x + x - 1, maxf(0.0, -top - 8.0), 4, h, Color(0.03, 0.03, 0.03))
			_box(a, c.x + x, maxf(0.0, -top - 8.0), 2, h, steel)
		for r in range(floori(top / 7.0), ceili((top + h) / 7.0)):
			if r * 7.0 > -8.0 and r * 7.0 < DEEP + 8.0:
				_box(a, c.x - 6, r * 7.0 - top, 13, 2, steel.darkened(0.15 + 0.12 * (r % 2)))
				_box(a, c.x - 6, r * 7.0 - top + 2, 13, 1, Color(0.03, 0.03, 0.03))
	for i in crew.size():
		var st := sin(depth * 0.22 + i * 1.7)
		_sprite(a, crew[i], c + Vector2(roundf(st * 1.6), roundf(absf(st) * 2.0) + 8.0 + (i - (crew.size() - 1) * 0.5) * 30.0))


const SOIL := [
	[Color(0.10, 0.24, 0.13), Color(0.19, 0.125, 0.075), Color(0.125, 0.105, 0.095), Color(0.075, 0.085, 0.105)],
	[Color(0.62, 0.72, 0.82), Color(0.24, 0.36, 0.48), Color(0.13, 0.21, 0.31), Color(0.075, 0.105, 0.16)],
	[Color(0.16, 0.10, 0.08), Color(0.22, 0.09, 0.055), Color(0.145, 0.065, 0.05), Color(0.10, 0.055, 0.055)],
	[Color(0.27, 0.13, 0.33), Color(0.16, 0.10, 0.19), Color(0.10, 0.10, 0.155), Color(0.065, 0.085, 0.115)],
	[Color(0.22, 0.26, 0.42), Color(0.17, 0.17, 0.25), Color(0.105, 0.115, 0.19), Color(0.075, 0.085, 0.135)],
	[Color(0.52, 0.48, 0.34), Color(0.25, 0.27, 0.22), Color(0.08, 0.18, 0.20), Color(0.045, 0.105, 0.13)],
	[Color(0.50, 0.16, 0.17), Color(0.33, 0.10, 0.12), Color(0.22, 0.065, 0.085), Color(0.14, 0.045, 0.065)]]
const SKY := [Color(0.30, 0.50, 0.52), Color(0.42, 0.54, 0.66), Color(0.46, 0.22, 0.14), Color(0.32, 0.22, 0.42), Color(0.20, 0.25, 0.42), Color(0.22, 0.46, 0.48), Color(0.50, 0.23, 0.23)]
const GEM := [Color(0.35, 0.95, 1.0), Color(0.75, 0.92, 1.0), Color(1.0, 0.50, 0.12), Color(0.65, 1.0, 0.55), Color(0.60, 0.80, 1.0), Color(1.0, 0.55, 0.55), Color(1.0, 0.35, 0.30)]


# ------------------------------------------------------------------ входы без лифта

static func _oval(a: Control, p: Vector2, rx: float, ry: float, col: Color) -> void:
	for y in range(-int(ry), int(ry) + 1):
		var w := floorf(rx * sqrt(maxf(0.0, 1.0 - (y * y) / (ry * ry))))
		a.draw_rect(Rect2(p.x - w, p.y + y, w * 2.0 + 1.0, 1), col)


## Вход на поверхности. o — экранная точка клетки люка (левый верх), в арт-пикселях
static func mouth(a: Control, kd: int, o: Vector2, pl: int, th: Color, t: float, open: float) -> void:
	var so: Array = SOIL[pl]
	if kd == 1:
		# круглая яма: каменное кольцо, внутри уступы по спирали уходят в темноту
		var p := o + Vector2(7, -22)
		var st: Color = so[2].lerp(Color(0.42, 0.40, 0.37), 0.7)
		_oval(a, p + Vector2(0, 3), 40, 27, Color(0, 0, 0, 0.45))
		_oval(a, p, 39, 25, st.darkened(0.45))
		_oval(a, p - Vector2(0, 2), 38, 24, st)
		for i in 26:
			var an := TAU * i / 26.0
			var q := (p + Vector2(cos(an) * 34.5, sin(an) * 21.0 - 2.0)).round()
			a.draw_rect(Rect2(q - Vector2(2, 2), Vector2(4, 4)), st.lightened(0.10 + 0.14 * (Defs.hash2(i, pl) % 3)))
			a.draw_rect(Rect2(q + Vector2(2, -2), Vector2(1, 5)), st.darkened(0.6))
		for i in 7:
			var k := i / 6.0
			_oval(a, p + Vector2(0, 1 + i * 2.6), 31.0 - i * 3.0, 18.0 - i * 2.0, st.darkened(0.42 + 0.5 * k))
			for j in 5:
				var an := i * 1.25 + j * 0.17
				var q := (p + Vector2(cos(an) * (30.0 - i * 3.0), sin(an) * (17.0 - i * 2.0) + 1 + i * 2.6)).round()
				a.draw_rect(Rect2(q - Vector2(2, 1), Vector2(5, 2)), st.lightened(0.25).darkened(k * 0.75))
		_oval(a, p + Vector2(0, 18), 10, 5, Color(0.01, 0.012, 0.016))
		_oval(a, p + Vector2(0, 19), 4, 2, th.darkened(0.45))
		_ladder(a, o + Vector2(7, 3), 24, Color(0.72, 0.52, 0.28))
	elif kd == 2:
		# бетонный колпак с откинутым люком
		var p := o + Vector2(7, -16)
		var con := Color(0.40, 0.42, 0.42).lerp(so[0], 0.18)
		_oval(a, p + Vector2(0, 6), 41, 20, Color(0, 0, 0, 0.40))
		for i in 13:
			_oval(a, p + Vector2(0, 4 - i), 39.0 - i * i * 0.10, 18.0 - i * i * 0.05, con.darkened(0.45 - i * 0.035))
		for i in 8:
			var an := TAU * i / 8.0 + 0.4
			a.draw_rect(Rect2((p + Vector2(cos(an) * 28.0, sin(an) * 9.0 - 7.0)).round(), Vector2(2, 2)), con.lightened(0.35))
		for i in 10:
			a.draw_rect(Rect2(p.x - 25 + i * 5, p.y + 4, 3, 3), Color(0.92, 0.68, 0.14) if i % 2 == 0 else Color(0.07, 0.07, 0.07))
		_oval(a, p - Vector2(0, 8), 17, 9, con.lightened(0.25))
		_oval(a, p - Vector2(0, 7), 14, 7, Color(0.012, 0.015, 0.018))
		_oval(a, p - Vector2(0, 4), 6, 2, th.darkened(0.35))
		_ladder(a, o + Vector2(7, -14), 12, Color(0.66, 0.70, 0.72))
		# крышка стоит за проёмом и приоткрывается, когда подходят
		var lift := roundf(open * 7.0)
		_oval(a, p - Vector2(0, 22 + lift), 17, 6.0 + lift, con.darkened(0.35))
		_oval(a, p - Vector2(0, 23 + lift), 15, 4.0 + lift, th.darkened(0.25))
		a.draw_rect(Rect2(p.x - 4, p.y - 24 - lift, 9, 2), Color(0.85, 0.87, 0.87))
		_ladder(a, o + Vector2(7, 5), 13, Color(0.66, 0.70, 0.72))
	else:
		# пролом: рваные края, над дырой тренога с лебёдкой и тросом
		var p := o + Vector2(7, -17)
		var e: Color = so[1].lightened(0.18)
		for ring in 4:
			for y in range(-22, 23):
				var ry := 21.0 - ring * 2.0
				if absf(y) > ry:
					continue
				var w := (37.0 - ring * 4.0) * sqrt(1.0 - (y * y) / (ry * ry))
				var j := float(Defs.hash2(y / 3, 7 + ring) % 7) - 3.0
				a.draw_rect(Rect2(p.x - roundf(w + j), p.y + y + ring, roundf(w + j) + roundf(w - j) + 1.0, 1), [e, e.darkened(0.45), so[3].darkened(0.35), Color(0.01, 0.012, 0.016)][ring])
		for i in 9:
			var h := Defs.hash2(i, 23)
			var an := TAU * i / 9.0
			var q := (p + Vector2(cos(an) * 40.0, sin(an) * 23.0)).round()
			var s := 3.0 + h % 4
			a.draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s + 1, s)), e.darkened(0.55))
			a.draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s - 1)), e.lightened(0.12))
		_oval(a, p + Vector2(0, 9), 7, 3, th.darkened(0.5))
		var tip := p + Vector2(0, -44)
		for f in [Vector2(-30, 8), Vector2(30, 8), Vector2(3, -20)]:
			_beam(a, tip, p + f, Color(0.62, 0.47, 0.16))
		a.draw_rect(Rect2(tip - Vector2(5, 3), Vector2(11, 8)), Color(0.08, 0.08, 0.08))
		a.draw_rect(Rect2(tip - Vector2(4, 2), Vector2(9, 6)), Color(0.52, 0.55, 0.57))
		a.draw_rect(Rect2(tip + Vector2(-1, -1), Vector2(3, 3)), Color(1.0, 0.35, 0.2) if fmod(t, 1.2) < 0.6 else Color(0.35, 0.1, 0.08))
		a.draw_rect(Rect2(tip + Vector2(-1, 5), Vector2(3, 47)), Color(0.05, 0.04, 0.03))
		a.draw_rect(Rect2(tip + Vector2(0, 5), Vector2(1, 47)), Color(0.86, 0.68, 0.40))


static func _beam(a: Control, p: Vector2, q: Vector2, col: Color) -> void:
	var n := int(maxf(absf(q.x - p.x), absf(q.y - p.y)))
	for i in n:
		var w := p.lerp(q, float(i) / n).round()
		a.draw_rect(Rect2(w - Vector2(1, 0), Vector2(4, 1)), Color(0.05, 0.05, 0.05))
		a.draw_rect(Rect2(w, Vector2(2, 1)), col)


static func _ladder(a: Control, foot: Vector2, h: int, col: Color) -> void:
	for x in [-6, 5]:
		a.draw_rect(Rect2(foot.x + x - 1, foot.y - h, 4, h), Color(0.03, 0.03, 0.03))
		a.draw_rect(Rect2(foot.x + x, foot.y - h, 2, h), col)
	for y in range(3, h, 5):
		a.draw_rect(Rect2(foot.x - 4, foot.y - y, 9, 2), col.darkened(0.2))


## То же место внизу, в бункере: лестница или трос из дыры в потолке
static func landing(a: Control, kd: int, o: Vector2, t: float) -> void:
	var p := o + Vector2(7, 5)
	for i in 5:
		_oval(a, p + Vector2(0, 2), 30.0 - i * 5.0, 13.0 - i * 2.0, Color(0.75, 0.85, 0.80, 0.05))
	_oval(a, p + Vector2(0, -72), 21, 8, Color(0.05, 0.055, 0.06))
	_oval(a, p + Vector2(0, -73), 18, 6, Color(0.36, 0.50, 0.50) if kd != 2 else Color(0.24, 0.27, 0.28))
	if kd == 3:
		for y in 74:
			var x := roundf(sin(t * 1.3 + y * 0.03) * y * 0.03)
			a.draw_rect(Rect2(p.x + x - 1, p.y - 72 + y, 3, 1), Color(0.05, 0.04, 0.03))
			a.draw_rect(Rect2(p.x + x, p.y - 72 + y, 1, 1), Color(0.86, 0.68, 0.40) if y % 5 else Color(0.5, 0.36, 0.2))
		for i in 7:
			var h := Defs.hash2(i, 77)
			var q := p + Vector2(float(h % 44) - 22.0, float((h >> 8) % 12) - 3.0)
			a.draw_rect(Rect2(q, Vector2(4 + h % 4, 4)), Color(0.10, 0.09, 0.08))
			a.draw_rect(Rect2(q, Vector2(3 + h % 4, 2)), Color(0.42, 0.38, 0.34))
	else:
		_ladder(a, p, 74, Color(0.72, 0.52, 0.28) if kd == 1 else Color(0.66, 0.70, 0.72))
