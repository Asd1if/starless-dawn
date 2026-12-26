class_name Rigs
extends Node
## Маленькие 3D-модели, которые снимает наклонная камера. Кадры вставляются в ASCII-сцену.
## Космонавт — отдельная модель на игрока (плавный поворот на 360°).
## Монстры — лист из 8 ракурсов на вид. Предметы бункера — лист из N моделей.

const PITCH := 0.66          # наклон камеры, рад
const PPU := 33.0            # арт-пикселей на единицу модели
const PPA := 26.0            # масштаб живых и предметов: мельче зданий, чтобы на карте было просторно
const PLAYER_PX := 84
const DIRS := 8
const CELLS := [44, 92, 64, 56, 64, 72, 176, 76, 84, 60, 80, 60, 104, 68, 104, 176, 176, 176, 160, 132, 160, 160]
const KINDS := 44
static var planet := 0
const PROP_W := 56
const PROP_H := 96
const PROPS := ["crate", "crate_gun", "crate_med", "crate_eng", "crate_open", "gen_off", "gen_on", "door", "door_open", "term", "term_done", "med", "med_used", "barrel", "egg", "shelf", "bed", "table", "server", "turret", "barricade", "key", "station_off", "station_on", "camp", "lift",
	"valve_off", "valve_on", "pod", "pod_open", "emitter", "lock", "lock_on", "altar", "mirror0", "mirror1", "shroom", "rod", "heart_ice", "heart_fire", "sprout",
	"fwire", "flava", "fcool", "cargo", "tele_off", "tele_on", "robot", "robot_on", "altar_on", "altar_out", "siren", "siren_on", "dig", "slot", "lair", "pearl", "jelly", "spark"]
const BIGS := ["tower_off", "tower_on", "drill", "drill_on", "mother", "forge", "forge_on", "mast_off", "mast_on", "coil", "shell", "heart"]
const BIG_W := 130
const BIG_H := 200

var players := {}            # id -> модель
var sheets: Array = []
var props_vp: SubViewport
var gear_vp := {}            # "bunker"/"ship" -> кадр со всеми приборами; создаётся при первой нужде
var gear_seen := {}
var props := {}
var big_vp: SubViewport
var big_seen := 0.0
var spin: Node3D
var eggs: Array = []
var flames: Array = []
var props_seen := 0.0        # когда последний раз понадобились предметы
var frame := 0
var rocket_vp: SubViewport
var rocket := {}
var guns_vp: SubViewport
var gun_skin := -1
var gun_nodes: Array = []
var rocket_liv := -1
var t := 0.0
static var _mats := {}
static var _noise: ImageTexture


func _ready() -> void:
	for i in KINDS:
		sheets.append(null)
	_make_props()
	_make_big()
	_make_guns()
	_make_cabin()
	_make_items()


# ------------------------------------------------------------------ сборка

static func mat(c: Color, glow := 0.0, rough := 0.8, metal := 0.0, flesh := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%s" % [c.to_html(), glow, rough, metal, flesh]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow * 0.45
	if flesh:
		if _noise == null:
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
			for y in 64:
				for x in 64:
					var v := 0.35 + rng.randf() * 0.65
					img.set_pixel(x, y, Color(v, v * 0.95, v * 0.95))
			_noise = ImageTexture.create_from_image(img)
		m.albedo_texture = _noise
		m.uv1_scale = Vector3(1.4, 1.0, 1.0)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mats[key] = m
	return m


static func _add(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = sc
	mi.rotation = rot
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi


static func ball(p: Node3D, pos: Vector3, r: float, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return _add(p, s, pos, m, sc)


static func box(p: Node3D, pos: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	return _add(p, b, pos, m, Vector3.ONE, rot)


static func cyl(p: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = 12
	c.rings = 1
	return _add(p, c, pos, m, Vector3.ONE, rot)


static func ring(p: Node3D, pos: Vector3, r: float, w: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var q := TorusMesh.new()
	q.inner_radius = r - w
	q.outer_radius = r + w
	q.rings = 16
	q.ring_segments = 8
	return _add(p, q, pos, m, Vector3.ONE, rot)


## Капсула между двумя точками
static func limb(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = a.distance_to(b) + r * 2.0
	c.radial_segments = 10
	c.rings = 3
	var mi := _add(p, c, (a + b) * 0.5, m)
	var up := (b - a).normalized()
	var side := up.cross(Vector3(0.31, 0.17, 0.93)).normalized()
	mi.basis = Basis(side, up, side.cross(up))
	return mi


## Грань из четырёх точек (для своих форм)
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_uv(Vector2((v.x + v.z) * 0.35, v.y * 0.35 + v.z * 0.2))
		st.add_vertex(v)


## Плоское крыло: контур pts — (вылет от оси, высота), повёрнутое на угол a вокруг оси Y
static func fin(p: Node3D, pts: Array, thick: float, a: float, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-sin(a), 0, cos(a)) * thick * 0.5
	var at := func(q: Vector2, k: float) -> Vector3: return d * q.x + Vector3(0, q.y, 0) + side * k
	for k in [1.0, -1.0]:
		var n: Vector3 = side.normalized() * k
		for i in range(1, pts.size() - 1):
			var tri := [pts[0], pts[i], pts[i + 1]] if k < 0.0 else [pts[0], pts[i + 1], pts[i]]
			for q in tri:
				st.set_normal(n)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(at.call(q, k))
	for i in pts.size():
		var q0: Vector2 = pts[i]
		var q1: Vector2 = pts[(i + 1) % pts.size()]
		_quad(st, at.call(q0, 1.0), at.call(q1, 1.0), at.call(q1, -1.0), at.call(q0, -1.0))
	# индексируем: иначе при склейке с готовыми сетками грани теряются
	st.index()
	var mi := _add(p, st.commit(), Vector3.ZERO, m)
	return mi


## Бетонный массив: прямоугольник w x d со срезанными углами, стены наклонены внутрь на lean
static func bulk(p: Node3D, c: Vector3, w: float, d: float, h: float, cut: float, lean: float, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ringp := func(k: float, y: float) -> Array:
		var x := w * 0.5 - k
		var z := d * 0.5 - k
		var q := maxf(0.02, cut - k * 0.4)
		return [Vector3(-x + q, y, z), Vector3(x - q, y, z), Vector3(x, y, z - q), Vector3(x, y, -z + q),
			Vector3(x - q, y, -z), Vector3(-x + q, y, -z), Vector3(-x, y, -z + q), Vector3(-x, y, z - q)]
	var lo: Array = ringp.call(0.0, 0.0)
	var hi: Array = ringp.call(lean, h)
	for i in 8:
		var j := (i + 1) % 8
		_quad(st, lo[i], hi[i], hi[j], lo[j])
	for i in range(1, 7):
		for v in [hi[0], hi[i + 1], hi[i]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.35)
			st.add_vertex(v)
	st.index()
	return _add(p, st.commit(), c, m)


## Патрон: гильза и пуля
static func bullet(p: Node3D, pos: Vector3, k: float, m: Material) -> void:
	cyl(p, pos + Vector3(0, 0.05 * k, 0), 0.032 * k, 0.12 * k, m)
	cyl(p, pos + Vector3(0, 0.145 * k, 0), 0.030 * k, 0.07 * k, mat(Color(0.80, 0.42, 0.20), 0.1, 0.4, 0.4), Vector3.ZERO, 0.006)


static func gear(p: Node3D, pos: Vector3, r: float, m: Material, rot: Vector3) -> void:
	var n := pivot(p, pos)
	n.rotation = rot
	cyl(n, Vector3.ZERO, r * 0.78, 0.06, m)
	cyl(n, Vector3(0, 0.02, 0), r * 0.32, 0.07, mat(Color(0.10, 0.11, 0.12)))
	for i in 8:
		var a := TAU * i / 8.0
		box(n, Vector3(cos(a) * r * 0.86, 0, sin(a) * r * 0.86), Vector3(r * 0.34, 0.06, r * 0.30), m, Vector3(0, -a, 0))


static func pivot(p: Node, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	p.add_child(n)
	return n


## Склеивает неподвижные детали каждого узла в одну сетку: сотни вызовов отрисовки превращаются в десятки
static func bake(n: Node) -> void:
	var by_mat := {}
	for c in n.get_children():
		if c is MeshInstance3D and not c.has_meta("dyn"):
			var m: Material = c.material_override
			if not by_mat.has(m):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[m] = st
			by_mat[m].append_from(c.mesh, 0, c.transform)
			n.remove_child(c)
			c.free()
		elif not (c is MeshInstance3D):
			bake(c)
	if by_mat.is_empty():
		return
	var mesh := ArrayMesh.new()
	for m in by_mat:
		by_mat[m].set_material(m)
		by_mat[m].commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


func _stage(w: int, h: int, look_y: float, ppu := PPU) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = h / ppu
	cam.near = 0.1
	cam.far = 60.0
	cam.position = Vector3(0, look_y + sin(PITCH) * 25.0, cos(PITCH) * 25.0)
	cam.rotation = Vector3(-PITCH, 0, 0)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.68, 0.72)
	env.ambient_light_energy = 0.42
	cam.environment = env
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, -0.75, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.96, 0.88)
	vp.add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation = Vector3(-0.35, 2.5, 0)
	back.light_energy = 0.5
	back.light_color = Color(0.55, 0.85, 1.0)
	vp.add_child(back)
	return vp


## Сдвиг от центра кадра до точки на земле (в арт-пикселях)
static func foot(look_y: float, ppu := PPU) -> float:
	return look_y * cos(PITCH) * ppu


# ------------------------------------------------------------------ космонавт

## Камуфляж: пятна трёх оттенков цвета скафандра
static func _camo(c: Color) -> StandardMaterial3D:
	var key := "camo" + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 0.09
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			# шум по окружности, чтобы не было шва
			var a := TAU * x / 64.0
			var v := n.get_noise_3d(cos(a) * 12.0, sin(a) * 12.0, y)
			img.set_pixel(x, y, c.darkened(0.55) if v < -0.14 else (c if v < 0.12 else c.lerp(Color(0.85, 0.82, 0.70), 0.5)))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.9
	_mats[key] = m
	return m


func _new_astronaut(color: int, helmet: int, look := 0) -> Dictionary:
	var vp := _stage(PLAYER_PX, PLAYER_PX, 0.95, PPA)
	var root := pivot(vp)
	var suit_c := Defs.suit(color)
	var suit := mat(suit_c.lerp(Color(0.5, 0.5, 0.5), 0.10) * 0.88, 0.0, 0.85)
	var suit_d := mat(suit_c.darkened(0.45), 0.0, 0.9)
	var white := mat(Color(0.78, 0.80, 0.80), 0.0, 0.7)
	var grey := mat(Color(0.36, 0.40, 0.44), 0.0, 0.5, 0.3)
	var dark := mat(Color(0.10, 0.12, 0.14), 0.0, 0.6)
	var h: Dictionary = Defs.HELMETS[clampi(helmet, 0, Defs.HELMETS.size() - 1)]
	var visor: Color = h.visor
	var vi := Defs.look_of(look, "visor")
	if vi > 0:
		visor = Defs.LOOK.visor[vi].col
	var pat := Defs.look_of(look, "pattern")
	var pack := Defs.look_of(look, "pack")
	var skin := Defs.look_of(look, "gun")
	var leg := suit
	var band: Material = null
	match pat:
		1: band = white
		2:
			leg = mat(Color(0.22, 0.25, 0.30), 0.0, 0.9)
			suit_d = mat(Color(0.14, 0.16, 0.20), 0.0, 0.9)
		3:
			suit = _camo(suit_c.lerp(Color(0.5, 0.5, 0.5), 0.10) * 0.88)
			leg = suit
		4: band = mat(Color(1.0, 0.82, 0.10), 0.5)
		5: band = mat(suit_c.lightened(0.25), 2.4)
		7: band = mat(Color(0.55, 0.85, 1.0), 2.6)
		8:
			suit = mat(suit_c.lerp(Color(0.10, 0.50, 0.52), 0.35) * 0.80, 0.0, 0.35, 0.4)
			leg = suit
		9: suit = mat(suit_c.darkened(0.35), 0.0, 0.6)
		10:
			leg = mat(Color(0.30, 0.33, 0.37), 0.0, 0.4, 0.5)
			suit_d = mat(Color(0.18, 0.20, 0.23), 0.0, 0.5, 0.4)
		6:
			suit = mat(suit_c.darkened(0.72), 0.0, 0.7)
			leg = suit
			suit_d = mat(Color(0.05, 0.06, 0.10), 0.0, 0.8)

	# ноги поворачиваются отдельно — по направлению бега
	var legs := pivot(root, Vector3(0, 0.74, 0))
	var thighs := []
	var shins := []
	for s in [-1.0, 1.0]:
		var hip := pivot(legs, Vector3(0, 0, 0.15 * s))
		ball(hip, Vector3.ZERO, 0.155, suit_d)
		limb(hip, Vector3.ZERO, Vector3(0, -0.30, 0), 0.135, leg)
		if band:
			ring(hip, Vector3(0, -0.22, 0), 0.14, 0.028, band)
		box(hip, Vector3(0.02, -0.14, 0.13 * s), Vector3(0.16, 0.16, 0.06), white)
		var knee := pivot(hip, Vector3(0, -0.34, 0))
		ball(knee, Vector3(0.06, 0, 0), 0.115, white)
		limb(knee, Vector3(0, -0.04, 0), Vector3(0, -0.24, 0), 0.12, leg)
		if band:
			ring(knee, Vector3(0, -0.11, 0), 0.125, 0.026, band)
		ring(knee, Vector3(0, -0.19, 0), 0.125, 0.03, grey)
		box(knee, Vector3(0.06, -0.34, 0), Vector3(0.36, 0.13, 0.22), grey)
		box(knee, Vector3(0.06, -0.40, 0), Vector3(0.39, 0.05, 0.24), dark)
		thighs.append(hip)
		shins.append(knee)

	var body := pivot(root, Vector3(0, 0.74, 0))
	ball(body, Vector3(0, 0.04, 0), 0.25, suit_d, Vector3(0.95, 0.75, 1.1))
	ball(body, Vector3(0, 0.36, 0), 0.31, suit, Vector3(0.95, 1.12, 1.12))
	ring(body, Vector3(0, 0.08, 0), 0.27, 0.045, grey)
	if band and pat != 7:
		for y in ([0.20, 0.30, 0.52] if pat != 4 else [0.22, 0.52]):
			ring(body, Vector3(0, y, 0), 0.315 - absf(y - 0.36) * 0.28, 0.026 if pat != 4 else 0.040, band)
		if pat == 4:
			for z in [-0.17, 0.17]:
				box(body, Vector3(0.02, 0.38, z * 1.75), Vector3(0.14, 0.34, 0.05), band)
	if pat == 7:
		# молния через всю грудь и спину
		for s in [-1.0, 1.0]:
			var zig := [Vector3(0.02, 0.62, 0.30 * s), Vector3(0.10, 0.44, 0.34 * s), Vector3(-0.08, 0.38, 0.35 * s), Vector3(0.02, 0.16, 0.31 * s)]
			for i in 3:
				limb(body, zig[i], zig[i + 1], 0.026, band)
	if pat == 8:
		for i in 30:
			var a := i * 2.399
			var y := -0.8 + 1.6 * (i + 0.5) / 30.0
			var rr := sqrt(1.0 - y * y)
			ball(body, Vector3(0, 0.36, 0) + Vector3(cos(a) * rr * 0.29, y * 0.34, sin(a) * rr * 0.34), 0.062, mat(suit_c.lightened(0.10 + 0.25 * (i % 3)), 0.0, 0.3, 0.4), Vector3(1, 0.8, 1))
	if pat == 9:
		var vein := mat(Color(1.0, 0.22, 0.28), 1.8)
		for i in 9:
			var a := TAU * i / 9.0
			var q1 := Vector3(cos(a) * 0.27, 0.16, sin(a) * 0.31)
			var q2 := Vector3(cos(a + 0.35) * 0.30, 0.38, sin(a + 0.35) * 0.35)
			limb(body, q1, q2, 0.018, vein)
			limb(body, q2, Vector3(cos(a + 0.05) * 0.22, 0.60, sin(a + 0.05) * 0.26), 0.014, vein)
	if pat == 10:
		var plate := mat(Color(0.52, 0.56, 0.61), 0.0, 0.35, 0.6)
		for y in 3:
			ring(body, Vector3(0, 0.18 + y * 0.15, 0), 0.31 - absf(y - 1.0) * 0.03, 0.058, plate)
		for z in [-0.38, 0.38]:
			ball(body, Vector3(0, 0.60, z), 0.19, plate, Vector3(1.0, 0.75, 1.0))
	if pat == 6:
		var sr := RandomNumberGenerator.new()
		sr.seed = 12
		for i in 26:
			var d := Vector3(sr.randf_range(-1, 1), sr.randf_range(-0.8, 0.9), sr.randf_range(-1, 1)).normalized()
			ball(body, Vector3(0, 0.36, 0) + d * Vector3(0.30, 0.35, 0.35), 0.017 + 0.014 * (i % 3), mat(Color(0.85, 0.95, 1.0), 3.0))
	box(body, Vector3(0.26, 0.09, 0), Vector3(0.08, 0.11, 0.14), white)
	for z in [-0.2, 0.2]:
		box(body, Vector3(0.17, 0.06, z), Vector3(0.12, 0.14, 0.11), grey)
	# нагрудный блок с огоньками
	box(body, Vector3(0.28, 0.40, 0), Vector3(0.12, 0.22, 0.34), white)
	box(body, Vector3(0.345, 0.44, -0.06), Vector3(0.02, 0.07, 0.13), mat(Color(0.3, 0.9, 1.0), 1.5))
	ball(body, Vector3(0.35, 0.45, 0.07), 0.028, mat(Color(1.0, 0.3, 0.2), 2.0))
	ball(body, Vector3(0.35, 0.45, 0.13), 0.028, mat(Color(0.4, 1.0, 0.5), 2.0))
	box(body, Vector3(0.345, 0.35, 0.02), Vector3(0.02, 0.025, 0.24), dark)
	# лямки
	for z in [-0.18, 0.18]:
		box(body, Vector3(0.05, 0.60, z), Vector3(0.40, 0.06, 0.08), grey, Vector3(0, 0, -0.15))
	# ранцы
	var accent := mat(suit_c * 0.88, 0.0, 0.85)
	match pack:
		0:
			box(body, Vector3(-0.36, 0.36, 0), Vector3(0.24, 0.52, 0.46), grey)
			box(body, Vector3(-0.49, 0.38, 0), Vector3(0.05, 0.30, 0.16), accent)
			for z in [-0.15, 0.15]:
				cyl(body, Vector3(-0.50, 0.36, z), 0.10, 0.44, white)
				ball(body, Vector3(-0.50, 0.58, z), 0.10, white)
				cyl(body, Vector3(-0.50, 0.68, z), 0.035, 0.07, grey)
				cyl(body, Vector3(-0.44, 0.04, z), 0.10, 0.12, dark, Vector3.ZERO, 0.06)
			cyl(body, Vector3(-0.38, 0.86, -0.2), 0.012, 0.5, grey)
			ball(body, Vector3(-0.38, 1.12, -0.2), 0.035, mat(Color(1.0, 0.35, 0.2), 2.5))
		1:
			box(body, Vector3(-0.34, 0.40, 0), Vector3(0.18, 0.40, 0.30), dark)
			for z in [-0.24, 0.24]:
				cyl(body, Vector3(-0.44, 0.40, z), 0.15, 0.50, accent, Vector3.ZERO, 0.12)
				ball(body, Vector3(-0.44, 0.66, z), 0.12, white)
				ring(body, Vector3(-0.44, 0.22, z), 0.155, 0.025, grey)
				cyl(body, Vector3(-0.44, 0.06, z), 0.16, 0.18, dark, Vector3.ZERO, 0.09)
				cyl(body, Vector3(-0.44, 0.02, z), 0.10, 0.10, mat(Color(1.0, 0.55, 0.15), 2.0))
				box(body, Vector3(-0.52, 0.34, z * 1.65), Vector3(0.22, 0.30, 0.03), white, Vector3(0, 0, 0.35))
		2:
			box(body, Vector3(-0.38, 0.38, 0), Vector3(0.26, 0.56, 0.50), mat(Color(0.34, 0.40, 0.30), 0.0, 0.9))
			for i in 3:
				box(body, Vector3(-0.52, 0.24 + i * 0.11, 0.06), Vector3(0.02, 0.05, 0.30), dark)
				ball(body, Vector3(-0.52, 0.24 + i * 0.11, -0.16), 0.03, mat([Color(1, 0.35, 0.2), Color(1, 0.8, 0.3), Color(0.4, 1, 0.5)][i], 2.2))
			cyl(body, Vector3(-0.38, 0.86, 0.14), 0.02, 0.42, grey)
			cyl(body, Vector3(-0.42, 1.08, 0.14), 0.04, 0.14, white, Vector3(0, 0, 1.0), 0.24)
			cyl(body, Vector3(-0.38, 0.95, -0.18), 0.012, 0.70, grey)
			ball(body, Vector3(-0.38, 1.30, -0.18), 0.035, mat(Color(1.0, 0.35, 0.2), 2.5))
		3:
			box(body, Vector3(-0.30, 0.42, 0), Vector3(0.14, 0.34, 0.34), grey)
			for i in 5:
				var z := (i - 2) * 0.135
				box(body, Vector3(-0.42 - absf(z) * -0.10 - 0.06 * (i % 2), 0.16, z), Vector3(0.05, 0.98, 0.15), accent if i % 2 == 0 else suit_d, Vector3(0, 0, -0.22))
			box(body, Vector3(-0.12, 0.66, 0), Vector3(0.36, 0.09, 0.62), accent)
			ball(body, Vector3(0.10, 0.66, 0.26), 0.05, mat(Color(1.0, 0.80, 0.30), 0.6))
			ball(body, Vector3(0.10, 0.66, -0.26), 0.05, mat(Color(1.0, 0.80, 0.30), 0.6))
		4:
			box(body, Vector3(-0.34, 0.40, 0), Vector3(0.18, 0.42, 0.30), grey)
			for z in [-1.0, 1.0]:
				limb(body, Vector3(-0.40, 0.50, 0.12 * z), Vector3(-0.56, 0.90, 0.48 * z), 0.04, white)
				for i in 4:
					box(body, Vector3(-0.56 + i * 0.015, 0.78 - i * 0.13, (0.50 - i * 0.07) * z), Vector3(0.04, 0.46 - i * 0.05, 0.13), white if i % 2 == 0 else accent, Vector3(0.45 * z, 0, -0.18))
		5:
			box(body, Vector3(-0.38, 0.28, 0), Vector3(0.28, 0.32, 0.42), mat(Color(0.62, 0.34, 0.20), 0.0, 0.95))
			box(body, Vector3(-0.38, 0.45, 0), Vector3(0.32, 0.06, 0.46), mat(Color(0.50, 0.26, 0.15), 0.0, 0.95))
			limb(body, Vector3(-0.38, 0.46, 0), Vector3(-0.40, 0.98, 0.03), 0.03, mat(Color(0.42, 0.32, 0.20), 0.0, 0.9))
			for q in [[-0.40, 1.06, 0.02, 0.17], [-0.50, 0.92, 0.14, 0.12], [-0.34, 0.90, -0.15, 0.13], [-0.52, 0.80, -0.08, 0.09]]:
				ball(body, Vector3(q[0], q[1], q[2]), q[3], mat(Color(0.32, 0.72, 0.28), 0.12, 0.9, 0.0, true))
		6:
			box(body, Vector3(-0.36, 0.30, 0), Vector3(0.24, 0.36, 0.40), mat(Color(0.22, 0.26, 0.42), 0.0, 0.5, 0.3))
			cyl(body, Vector3(-0.40, 0.72, 0), 0.07, 0.56, mat(Color(0.86, 0.60, 0.26), 0.0, 0.4, 0.5))
			for i in 4:
				ring(body, Vector3(-0.40, 0.56 + i * 0.11, 0), 0.11, 0.026, mat(Color(0.60, 0.85, 1.0), 2.4))
			ball(body, Vector3(-0.40, 1.06, 0), 0.12, mat(Color(0.75, 0.92, 1.0), 2.6))
		7:
			var jelly := mat(Color(0.35, 0.95, 0.90), 0.9, 0.3)
			box(body, Vector3(-0.32, 0.38, 0), Vector3(0.12, 0.36, 0.30), dark)
			ball(body, Vector3(-0.48, 0.66, 0), 0.27, jelly, Vector3(0.85, 0.75, 1.05))
			ball(body, Vector3(-0.50, 0.66, 0), 0.13, mat(Color(1.0, 0.60, 0.75), 2.0))
			for i in 6:
				var z := (i - 2.5) * 0.085
				limb(body, Vector3(-0.50, 0.52, z), Vector3(-0.58 - 0.05 * (i % 2), 0.02 + 0.09 * (i % 3), z * 1.4), 0.022, mat(Color(1.0, 0.70, 0.82), 1.0))
		8:
			var bone := mat(Color(0.90, 0.84, 0.70), 0.0, 0.8)
			limb(body, Vector3(-0.36, 0.04, 0), Vector3(-0.36, 0.72, 0), 0.06, bone)
			for i in 4:
				for z in [-1.0, 1.0]:
					var y := 0.14 + i * 0.16
					limb(body, Vector3(-0.38, y, 0), Vector3(-0.50, y + 0.10, 0.24 * z), 0.032, bone)
					limb(body, Vector3(-0.50, y + 0.10, 0.24 * z), Vector3(-0.30, y + 0.16, 0.42 * z), 0.026, bone)
			ball(body, Vector3(-0.46, 0.42, 0), 0.13, mat(Color(1.0, 0.28, 0.26), 1.8))
		9:
			var cloth := mat(Color(0.44, 0.36, 0.24), 0.0, 0.95)
			box(body, Vector3(-0.40, 0.36, 0), Vector3(0.30, 0.54, 0.46), cloth)
			for z in [-0.12, 0.12]:
				box(body, Vector3(-0.56, 0.36, z), Vector3(0.03, 0.50, 0.05), dark)
			cyl(body, Vector3(-0.40, 0.72, 0), 0.12, 0.66, accent, Vector3(PI / 2, 0, 0))
			cyl(body, Vector3(-0.54, 0.20, 0.30), 0.07, 0.20, white)
			box(body, Vector3(-0.44, 0.24, -0.30), Vector3(0.16, 0.24, 0.12), mat(Color(0.30, 0.38, 0.30), 0.0, 0.9))
			ball(body, Vector3(-0.50, 0.58, -0.28), 0.06, mat(Color(1.0, 0.80, 0.40), 2.4))
	limb(body, Vector3(-0.42, 0.62, 0.2), Vector3(-0.02, 0.66, 0.27), 0.03, dark)
	var jet: Array = []
	for z in [-0.15, 0.15]:
		var fl := cyl(body, Vector3(-0.44, -0.16, z), 0.02, 0.34, mat(Color(0.4, 0.85, 1.0), 3.0), Vector3.ZERO, 0.09)
		fl.visible = false
		fl.set_meta("dyn", true)
		jet.append(fl)

	# шлем
	var head := pivot(body, Vector3(0.02, 0.92, 0))
	var shell := white
	if helmet == 7:
		shell = mat(Color(1.0, 0.76, 0.20), 0.15, 0.3, 0.6)
	elif helmet == 6:
		shell = mat(Color(0.88, 0.86, 0.76), 0.0, 0.9)
	elif helmet == 10:
		shell = mat(Color(0.80, 0.56, 0.24), 0.0, 0.35, 0.6)
	elif helmet == 11:
		shell = mat(Color(0.50, 0.12, 0.16), 0.0, 0.7)
	elif helmet == 12:
		shell = mat(Color(0.16, 0.22, 0.34), 0.0, 0.5, 0.2)
	ring(head, Vector3(0, -0.24, 0), 0.22, 0.05, grey)
	ball(head, Vector3.ZERO, 0.33, shell)
	if helmet == 6:
		for z in [-0.12, 0.12]:
			ball(head, Vector3(0.27, 0.03, z), 0.09, dark)
			ball(head, Vector3(0.33, 0.03, z), 0.035, mat(Color(1.0, 0.25, 0.15), 3.0))
		box(head, Vector3(0.31, -0.08, 0), Vector3(0.05, 0.07, 0.05), dark)
		for z in [-0.12, -0.04, 0.04, 0.12]:
			box(head, Vector3(0.27, -0.19, z), Vector3(0.10, 0.09, 0.05), white)
	else:
		ball(head, Vector3(0.085, 0.01, 0), 0.292, dark, Vector3(1.0, 0.82, 1.0))
		ball(head, Vector3(0.105, 0.01, 0), 0.280, mat(visor.darkened(0.45), 0.18, 0.12, 0.5), Vector3(1.0, 0.78, 0.96))
		ball(head, Vector3(0.31, 0.12, -0.11), 0.045, mat(Color(1, 1, 1), 1.5))
		ball(head, Vector3(0.35, 0.05, -0.15), 0.022, mat(Color(1, 1, 1), 1.5))
	for z in [-0.32, 0.32]:
		cyl(head, Vector3(0, 0, z), 0.10, 0.07, grey, Vector3(PI / 2, 0, 0))
		cyl(head, Vector3(0, 0, z * 1.1), 0.05, 0.05, suit, Vector3(PI / 2, 0, 0))
	if helmet != 5 and helmet != 2 and helmet < 8:
		box(head, Vector3(-0.02, 0.32, 0), Vector3(0.34, 0.05, 0.07), suit)
	var vm := mat(visor, 0.5, 0.4)
	match helmet:
		1:
			for z in [-0.17, 0.17]:
				box(head, Vector3(-0.02, 0.27, z), Vector3(0.40, 0.05, 0.06), vm, Vector3(0.5 * signf(z), 0, 0))
			box(head, Vector3(0.30, 0.24, 0), Vector3(0.10, 0.08, 0.26), grey)
		2:
			for i in 5:
				var a := -0.9 + i * 0.5
				cyl(head, Vector3(sin(-a) * 0.36, cos(a) * 0.38, 0), 0.07, 0.24, vm, Vector3(0, 0, a), 0.0)
		3:
			box(head, Vector3(-0.10, 0.36, 0), Vector3(0.42, 0.18, 0.05), vm, Vector3(0, 0, 0.25))
			cyl(head, Vector3(0.34, 0.03, 0.12), 0.09, 0.10, grey, Vector3(0, 0, PI / 2))
			cyl(head, Vector3(0.40, 0.03, 0.12), 0.06, 0.03, mat(Color(1, 0.2, 0.15), 3.0), Vector3(0, 0, PI / 2))
		4:
			cyl(head, Vector3(-0.08, 0.50, 0.24), 0.014, 0.42, grey)
			ball(head, Vector3(-0.08, 0.73, 0.24), 0.05, mat(visor, 2.0))
			cyl(head, Vector3(-0.12, 0.42, -0.20), 0.05, 0.12, white, Vector3(-0.6, 0, 0.5), 0.17)
		5:
			ring(head, Vector3(0, 0.22, 0), 0.27, 0.05, vm)
			for i in 7:
				var a := TAU * i / 7.0
				cyl(head, Vector3(cos(a) * 0.27, 0.36, sin(a) * 0.27), 0.055, 0.22, vm, Vector3.ZERO, 0.0)
		7:
			ring(head, Vector3(0, 0.52, 0), 0.24, 0.03, mat(Color(1.0, 0.9, 0.4), 2.0))

		8:
			# шляпка мухомора
			ball(head, Vector3(-0.02, 0.26, 0), 0.46, mat(Color(0.82, 0.20, 0.18), 0.0, 0.7), Vector3(1.0, 0.52, 1.0))
			for i in 8:
				var a := i * 2.4
				ball(head, Vector3(cos(a) * 0.12 * (1 + i % 3), 0.47 - 0.035 * (i % 3) * (i % 3), sin(a) * 0.12 * (1 + i % 3)), 0.055, white)
		9:
			cyl(head, Vector3(-0.02, 0.46, 0), 0.035, 0.40, mat(Color(0.86, 0.60, 0.26), 0.0, 0.4, 0.5))
			for i in 3:
				ring(head, Vector3(-0.02, 0.36 + i * 0.09, 0), 0.10 - i * 0.02, 0.022, mat(visor, 2.2))
			ball(head, Vector3(-0.02, 0.70, 0), 0.075, mat(Color(0.80, 0.94, 1.0), 2.8))
		10:
			# медный водолазный шлем с решёткой
			var brass := mat(Color(0.90, 0.68, 0.32), 0.0, 0.3, 0.6)
			ring(head, Vector3(0.24, 0.01, 0), 0.20, 0.045, brass, Vector3(0, 0, PI / 2))
			for z in [-0.09, 0.0, 0.09]:
				box(head, Vector3(0.38, 0.01, z), Vector3(0.03, 0.36, 0.025), brass)
			ball(head, Vector3(-0.02, 0.35, 0), 0.08, brass)
			for i in 8:
				var a := TAU * i / 8.0
				ball(head, Vector3(cos(a) * 0.24, -0.22, sin(a) * 0.24), 0.045, brass)
		11:
			var horn := mat(Color(0.92, 0.86, 0.72), 0.0, 0.7)
			for z in [-1.0, 1.0]:
				limb(head, Vector3(-0.02, 0.18, 0.26 * z), Vector3(-0.04, 0.34, 0.46 * z), 0.075, horn)
				limb(head, Vector3(-0.04, 0.34, 0.46 * z), Vector3(0.06, 0.62, 0.44 * z), 0.045, horn)
			ball(head, Vector3(0.24, 0.26, 0), 0.06, mat(Color(1.0, 0.30, 0.26), 2.4))
		12:
			# капитанская фуражка поверх шлема
			cyl(head, Vector3(-0.03, 0.30, 0), 0.30, 0.10, dark)
			cyl(head, Vector3(-0.05, 0.40, 0), 0.32, 0.12, mat(Color(0.92, 0.93, 0.95), 0.0, 0.8), Vector3(0, 0, 0.12), 0.39)
			box(head, Vector3(0.28, 0.25, 0), Vector3(0.20, 0.035, 0.36), dark, Vector3(0, 0, -0.25))
			ball(head, Vector3(0.28, 0.36, 0), 0.06, mat(Color(1.0, 0.75, 0.30), 1.6))

	# руки и оружие — одной группой, чтобы работала отдача
	var arms := pivot(body, Vector3(0, 0.50, 0))
	for z in [-1.0, 1.0]:
		ball(arms, Vector3(0, 0.02, 0.36 * z), 0.165, white, Vector3(1.1, 0.9, 1.0))
		box(arms, Vector3(0, 0.10, 0.42 * z), Vector3(0.18, 0.03, 0.10), suit)
	var er := Vector3(0.10, -0.24, 0.42)
	var el := Vector3(0.24, -0.22, -0.34)
	var hr := Vector3(0.36, -0.19, 0.20)
	var hl := Vector3(0.66, -0.16, 0.10)
	for q in [[Vector3(0, 0, 0.37), er, hr], [Vector3(0, 0, -0.37), el, hl]]:
		limb(arms, q[0], q[1], 0.105, suit)
		ball(arms, q[1], 0.115, suit_d)
		limb(arms, q[1], q[2], 0.095, suit)
		ball(arms, q[2], 0.115, white)
	var guns := []
	for i in Defs.WEAPONS.size():
		var gn := pivot(arms, Vector3(0.42, -0.10, 0.17))
		_gun(gn, i, skin)
		gn.visible = false
		guns.append(gn)
	bake(root)
	return {"vp": vp, "root": root, "legs": legs, "thighs": thighs, "shins": shins, "body": body, "head": head, "arms": arms, "guns": guns,
		"jet": jet, "yaw": 0.0, "lyaw": 0.0, "phase": 0.0, "kick": 0.0, "color": color, "helmet": helmet, "look": look & 0xFFFF, "seen": 0.0}


## skin 0 — заводская раскраска, у остальных свои корпус, металл, накладки и свечение
static func _gun(g: Node3D, w: int, skin := 0) -> void:
	var m := mat(Color(0.30, 0.34, 0.38), 0.0, 0.4, 0.5)
	var l := mat(Color(0.66, 0.70, 0.74), 0.0, 0.4, 0.4)
	var acc: Material = mat([Color(0.86, 0.88, 0.90), Color(0.95, 0.75, 0.25), Color(0.52, 0.32, 0.16), Color(0.80, 0.22, 0.12), Color(0.86, 0.88, 0.90), Color(0.30, 0.34, 0.38),
		Color(0.60, 0.40, 0.22), Color(0.42, 0.52, 0.24), Color(0.45, 0.42, 0.75), Color(0.36, 0.46, 0.34), Color(0.95, 0.72, 0.18), Color(0.80, 0.90, 0.96), Color(0.85, 0.34, 0.22), Color(0.78, 0.60, 0.22),
		Color(0.80, 0.86, 0.92), Color(0.55, 0.40, 0.24), Color(0.36, 0.26, 0.50), Color(0.48, 0.56, 0.20), Color(0.80, 0.72, 0.36), Color(0.66, 0.28, 0.20), Color(0.30, 0.46, 0.60)][w])
	var glow: Material = mat([Color(0.4, 0.95, 1.0), Color(1.0, 0.8, 0.3), Color(1.0, 0.6, 0.2), Color(1.0, 0.55, 0.15), Color(1.0, 0.22, 0.18), Color(0.35, 0.95, 1.0),
		Color(1.0, 0.85, 0.5), Color(0.75, 1.0, 0.35), Color(0.65, 0.60, 1.0), Color(0.50, 1.0, 0.60), Color(0.35, 1.0, 0.70), Color(0.55, 0.92, 1.0), Color(1.0, 0.45, 0.20), Color(1.0, 0.70, 0.30),
		Color(0.60, 0.95, 1.0), Color(1.0, 0.80, 0.40), Color(0.80, 0.40, 1.0), Color(0.70, 1.0, 0.20), Color(1.0, 0.95, 0.45), Color(1.0, 0.35, 0.18), Color(0.50, 0.85, 1.0)][w], 2.5)
	if skin > 0:
		var q: Dictionary = Defs.LOOK.gun[skin]
		var shine := 0.6 if skin == 7 else 0.2
		m = mat(q.m, 0.0, 0.5, shine)
		l = mat(q.l, 0.0, 0.4, shine)
		acc = mat(q.a, 0.5 if skin == 5 or skin == 6 else 0.0, 0.7)
		glow = mat(q.g, 3.0)
		# полосы скина на корпусе
		for i in 2:
			box(g, Vector3(0.02 + i * 0.13, 0.0, 0), Vector3(0.05, 0.19, 0.155), glow if (skin >= 4 and skin <= 6) or (skin >= 8 and skin <= 10) else acc)
	var d := mat(Color(0.09, 0.10, 0.12), 0.0, 0.7)
	var along := Vector3(0, 0, -PI / 2)
	box(g, Vector3(-0.10, -0.12, 0), Vector3(0.09, 0.18, 0.07), d, Vector3(0, 0, -0.3))
	match w:
		0:
			box(g, Vector3(0.10, 0, 0), Vector3(0.42, 0.15, 0.12), l)
			cyl(g, Vector3(0.42, 0.01, 0), 0.05, 0.26, m, along)
			box(g, Vector3(0.10, 0.085, 0), Vector3(0.26, 0.03, 0.05), glow)
			ring(g, Vector3(0.54, 0.01, 0), 0.05, 0.02, glow, along)
		1:
			box(g, Vector3(0.08, 0, 0), Vector3(0.62, 0.15, 0.11), m)
			box(g, Vector3(-0.32, -0.03, 0), Vector3(0.22, 0.14, 0.08), d)
			box(g, Vector3(0.16, -0.17, 0), Vector3(0.11, 0.24, 0.07), acc, Vector3(0, 0, 0.2))
			cyl(g, Vector3(0.58, 0.02, 0), 0.032, 0.42, l, along)
			box(g, Vector3(0.05, 0.12, 0), Vector3(0.20, 0.07, 0.05), d)
		2:
			box(g, Vector3(0.0, 0, 0), Vector3(0.36, 0.17, 0.13), acc)
			for z in [-0.04, 0.04]:
				cyl(g, Vector3(0.48, 0.03, z), 0.045, 0.62, l, along)
			box(g, Vector3(0.40, -0.05, 0), Vector3(0.24, 0.10, 0.14), acc)
			box(g, Vector3(-0.28, -0.05, 0), Vector3(0.24, 0.13, 0.08), acc)
		3:
			cyl(g, Vector3(0.22, 0.02, 0), 0.07, 0.62, m, along)
			cyl(g, Vector3(0.60, 0.02, 0), 0.06, 0.18, l, along, 0.12)
			cyl(g, Vector3(0.08, -0.15, 0), 0.11, 0.34, acc, along)
			ball(g, Vector3(0.71, 0.02, 0), 0.05, glow)
		4:
			box(g, Vector3(0.05, 0, 0), Vector3(0.50, 0.17, 0.13), acc)
			cyl(g, Vector3(0.56, 0.01, 0), 0.04, 0.56, m, along)
			for i in 3:
				ring(g, Vector3(0.40 + i * 0.16, 0.01, 0), 0.065, 0.022, glow, along)
			box(g, Vector3(0.02, 0.11, 0), Vector3(0.30, 0.04, 0.05), glow)
		5:
			box(g, Vector3(-0.02, 0, 0), Vector3(0.46, 0.21, 0.15), m)
			for y in [-0.055, 0.075]:
				box(g, Vector3(0.58, y, 0), Vector3(0.86, 0.045, 0.09), l)
			box(g, Vector3(0.56, 0.01, 0), Vector3(0.80, 0.045, 0.04), glow)
			box(g, Vector3(0.0, 0.15, 0), Vector3(0.24, 0.08, 0.07), d)
		6:
			# револьвер: барабан и длинный ствол
			box(g, Vector3(-0.10, -0.10, 0), Vector3(0.11, 0.24, 0.09), acc, Vector3(0, 0, -0.35))
			cyl(g, Vector3(0.10, 0.02, 0), 0.105, 0.20, l, along)
			for i in 6:
				cyl(g, Vector3(0.21, 0.02 + sin(i * TAU / 6) * 0.065, cos(i * TAU / 6) * 0.065), 0.024, 0.03, d, along)
			cyl(g, Vector3(0.42, 0.06, 0), 0.042, 0.46, l, along)
			box(g, Vector3(0.40, 0.0, 0), Vector3(0.34, 0.05, 0.05), m)
			box(g, Vector3(0.62, 0.12, 0), Vector3(0.05, 0.05, 0.02), glow)
		7:
			# гранатомёт: толстая труба с барабаном
			cyl(g, Vector3(0.36, 0.03, 0), 0.115, 0.62, m, along)
			ring(g, Vector3(0.66, 0.03, 0), 0.115, 0.03, l, along)
			cyl(g, Vector3(0.06, -0.01, 0), 0.18, 0.24, acc, along)
			for i in 5:
				ball(g, Vector3(0.19, -0.01 + sin(i * TAU / 5) * 0.11, cos(i * TAU / 5) * 0.11), 0.035, glow)
			box(g, Vector3(-0.28, -0.03, 0), Vector3(0.30, 0.12, 0.09), acc)
		8:
			# тесла: катушка и шар на конце
			box(g, Vector3(0.02, 0, 0), Vector3(0.40, 0.18, 0.14), acc)
			cyl(g, Vector3(0.40, 0.02, 0), 0.035, 0.44, l, along)
			for i in 4:
				ring(g, Vector3(0.28 + i * 0.10, 0.02, 0), 0.10 - i * 0.012, 0.022, mat(Color(0.90, 0.55, 0.25), 0.2, 0.4, 0.5), along)
			ball(g, Vector3(0.68, 0.02, 0), 0.095, glow)
			box(g, Vector3(0.0, 0.12, 0), Vector3(0.18, 0.05, 0.06), glow)
		9:
			# снайперка: очень длинный ствол, прицел, сошки
			box(g, Vector3(0.0, -0.01, 0), Vector3(0.52, 0.12, 0.09), acc)
			box(g, Vector3(-0.38, -0.04, 0), Vector3(0.28, 0.16, 0.08), acc)
			cyl(g, Vector3(0.66, 0.02, 0), 0.028, 0.84, m, along)
			cyl(g, Vector3(1.05, 0.02, 0), 0.048, 0.10, d, along)
			cyl(g, Vector3(0.05, 0.15, 0), 0.052, 0.34, d, along)
			ball(g, Vector3(0.23, 0.15, 0), 0.045, glow)
			for z in [-0.09, 0.09]:
				limb(g, Vector3(0.52, 0.0, 0), Vector3(0.60, -0.22, z), 0.015, l)
		10:
			# плазмопила: светящаяся шина с зубьями
			box(g, Vector3(0.0, 0, 0), Vector3(0.34, 0.24, 0.17), acc)
			box(g, Vector3(0.02, 0.15, 0), Vector3(0.24, 0.05, 0.05), d)
			box(g, Vector3(0.56, 0, 0), Vector3(0.80, 0.09, 0.035), l)
			box(g, Vector3(0.58, 0, 0), Vector3(0.84, 0.15, 0.018), glow)
			for i in 7:
				for y in [-0.09, 0.09]:
					box(g, Vector3(0.26 + i * 0.12, y, 0), Vector3(0.05, 0.05, 0.03), glow, Vector3(0, 0, 0.78))
		11:
			# криопушка: два баллона и раструб с инеем
			cyl(g, Vector3(0.26, 0.03, 0), 0.075, 0.54, l, along)
			cyl(g, Vector3(0.62, 0.03, 0), 0.07, 0.18, acc, along, 0.14)
			for z in [-0.09, 0.09]:
				cyl(g, Vector3(0.02, -0.12, z), 0.075, 0.36, mat(Color(0.35, 0.70, 0.95), 0.4), along)
			ball(g, Vector3(0.70, 0.03, 0), 0.08, glow)
			_spikes(g, Vector3(0.60, 0.03, 0), 0.10, 9, 0.12, mat(Color(0.90, 0.98, 1.0), 0.8), 7, -1.0)
		12:
			# ройник: блок из девяти пусковых труб
			box(g, Vector3(0.18, 0.04, 0), Vector3(0.62, 0.30, 0.30), acc)
			for y in 3:
				for z in 3:
					cyl(g, Vector3(0.51, 0.04 + (y - 1) * 0.09, (z - 1) * 0.09), 0.036, 0.05, glow if (y + z) % 2 == 0 else d, along)
			box(g, Vector3(0.05, 0.22, 0), Vector3(0.22, 0.06, 0.08), m)
			box(g, Vector3(-0.22, -0.02, 0), Vector3(0.22, 0.12, 0.10), m)
		13:
			# миниган: шесть стволов и короб
			for i in 6:
				var a := i * TAU / 6
				cyl(g, Vector3(0.52, 0.02 + sin(a) * 0.07, cos(a) * 0.07), 0.026, 0.72, l, along)
			for x in [0.36, 0.78]:
				ring(g, Vector3(x, 0.02, 0), 0.095, 0.022, d, along)
			cyl(g, Vector3(0.04, 0.02, 0), 0.14, 0.34, m, along)
			box(g, Vector3(0.0, -0.22, 0), Vector3(0.28, 0.26, 0.24), acc)
			box(g, Vector3(0.0, 0.19, 0), Vector3(0.34, 0.04, 0.06), glow)
		14:
			# бумеранг: диск с лезвиями на метателе
			box(g, Vector3(0.04, -0.02, 0), Vector3(0.42, 0.11, 0.10), m)
			cyl(g, Vector3(0.44, 0.06, 0), 0.20, 0.045, acc, Vector3.ZERO)
			ring(g, Vector3(0.44, 0.07, 0), 0.20, 0.025, glow, Vector3.ZERO)
			for i in 3:
				var a := i * TAU / 3
				box(g, Vector3(0.44 + cos(a) * 0.24, 0.06, sin(a) * 0.24), Vector3(0.16, 0.03, 0.06), l, Vector3(0, -a - 0.6, 0))
		15:
			# гарпун: копьё на рельсе и катушка с тросом
			box(g, Vector3(0.06, 0, 0), Vector3(0.56, 0.12, 0.10), acc)
			cyl(g, Vector3(0.60, 0.05, 0), 0.026, 0.80, l, along)
			cyl(g, Vector3(1.04, 0.05, 0), 0.07, 0.18, glow, along, 0.0)
			cyl(g, Vector3(0.02, -0.14, 0), 0.12, 0.13, mat(Color(0.75, 0.58, 0.34)), Vector3(PI / 2, 0, 0))
			ring(g, Vector3(0.02, -0.14, 0.07), 0.12, 0.02, d, Vector3(PI / 2, 0, 0))
			box(g, Vector3(-0.30, -0.04, 0), Vector3(0.22, 0.14, 0.08), acc)
		16:
			# воронка: шар в клетке из колец
			box(g, Vector3(-0.02, 0, 0), Vector3(0.38, 0.20, 0.16), acc)
			ball(g, Vector3(0.48, 0.03, 0), 0.13, glow)
			for r in [Vector3.ZERO, Vector3(PI / 2, 0, 0), along]:
				ring(g, Vector3(0.48, 0.03, 0), 0.21, 0.022, l, r)
			for z in [-0.12, 0.12]:
				limb(g, Vector3(0.14, 0.03, z * 0.5), Vector3(0.40, 0.03, z * 1.5), 0.025, m)
		17:
			# кислотник: бутыль с кислотой и широкий ствол
			cyl(g, Vector3(0.34, 0.02, 0), 0.085, 0.50, m, along)
			cyl(g, Vector3(0.62, 0.02, 0), 0.08, 0.10, acc, along, 0.13)
			ball(g, Vector3(0.02, 0.17, 0), 0.15, glow)
			cyl(g, Vector3(0.02, 0.33, 0), 0.05, 0.07, d, Vector3.ZERO)
			box(g, Vector3(0.0, 0.0, 0), Vector3(0.36, 0.14, 0.14), acc)
		18:
			# рикошет: короткий, со скошенными отражателями
			box(g, Vector3(0.06, 0, 0), Vector3(0.50, 0.17, 0.12), m)
			cyl(g, Vector3(0.44, 0.03, 0), 0.05, 0.30, l, along)
			for z in [-0.10, 0.10]:
				box(g, Vector3(0.50, 0.03, z), Vector3(0.24, 0.14, 0.02), acc, Vector3(0, -signf(z) * 0.45, 0))
			box(g, Vector3(0.10, -0.15, 0), Vector3(0.14, 0.18, 0.08), acc, Vector3(0, 0, 0.3))
			box(g, Vector3(0.06, 0.10, 0), Vector3(0.34, 0.03, 0.05), glow)
		19:
			# минёр: лоток, из которого выглядывает мина
			box(g, Vector3(0.10, 0.0, 0), Vector3(0.56, 0.16, 0.22), acc)
			box(g, Vector3(0.46, 0.03, 0), Vector3(0.24, 0.05, 0.30), l)
			cyl(g, Vector3(0.48, 0.10, 0), 0.12, 0.08, d, Vector3.ZERO)
			ball(g, Vector3(0.48, 0.16, 0), 0.045, glow)
			for i in 3:
				cyl(g, Vector3(-0.10 + i * 0.10, 0.12, 0), 0.085, 0.03, m, Vector3.ZERO)
		20:
			# рупор: раструб с кольцами и усилитель
			box(g, Vector3(-0.04, 0, 0), Vector3(0.34, 0.22, 0.18), acc)
			cyl(g, Vector3(0.34, 0.03, 0), 0.05, 0.44, l, along, 0.24)
			ring(g, Vector3(0.56, 0.03, 0), 0.24, 0.03, glow, along)
			ball(g, Vector3(0.48, 0.03, 0), 0.07, m)
			for i in 3:
				box(g, Vector3(-0.12 + i * 0.09, 0.13, 0), Vector3(0.04, 0.05, 0.12), glow)


static func _turn(from: float, to: float, k: float) -> float:
	return from + wrapf(to - from, -PI, PI) * k


## Поза игрока на этот кадр. aim — вектор прицела, mv — фактическое движение.
func pose(id: int, color: int, helmet: int, look: int, weapon: int, aim: Vector2, mv: Vector2, dt: float, dash: bool, fired: bool) -> Texture2D:
	var r: Dictionary = players.get(id, {})
	if not r.is_empty() and (r.color != color or r.helmet != helmet or r.look != look & 0xFFFF):
		r.vp.queue_free()
		r = {}
	if r.is_empty():
		r = _new_astronaut(color, helmet, look)
		players[id] = r
	r.seen = t
	r.yaw = _turn(r.yaw, aim.angle(), minf(1.0, dt * 22.0))
	r.root.rotation.y = -r.yaw
	var spd := clampf(mv.length() / 5.6, 0.0, 1.3)
	var back := 1.0
	if spd > 0.1:
		var la := mv.angle()
		if absf(wrapf(la - r.yaw, -PI, PI)) > PI * 0.6:
			la += PI
			back = -1.0
		r.lyaw = _turn(r.lyaw, la, minf(1.0, dt * 12.0))
	else:
		r.lyaw = _turn(r.lyaw, r.yaw, minf(1.0, dt * 8.0))
	r.legs.rotation.y = -(r.lyaw - r.yaw)
	r.phase += dt * 11.0 * maxf(spd, 0.0) * back
	for i in 2:
		var ph: float = r.phase + PI * i
		r.thighs[i].rotation.z = sin(ph) * 0.75 * minf(spd, 1.0)
		r.shins[i].rotation.z = -maxf(0.0, cos(ph)) * 1.0 * minf(spd, 1.0) - 0.05
	var bob := absf(cos(r.phase)) * 0.05 * minf(spd, 1.0) + sin(t * 2.2 + id) * 0.008
	r.body.position.y = 0.72 + bob
	r.legs.position.y = 0.74 + bob * 0.4
	r.body.rotation.z = -0.10 * minf(spd, 1.0) * back - (0.35 if dash else 0.0)
	r.head.rotation.z = 0.05 * sin(t * 1.3)
	r.kick = lerpf(1.0 if fired else r.kick, 0.0, minf(1.0, dt * 14.0))
	r.arms.position.x = -0.10 * r.kick
	r.arms.rotation.z = 0.06 * r.kick + 0.02 * sin(t * 2.2)
	for i in Defs.WEAPONS.size():
		r.guns[i].visible = i == weapon
	for f in r.jet:
		f.visible = dash
	return r.vp.get_texture()


func cleanup() -> void:
	for id in players.keys():
		if t - players[id].seen > 1.5:
			players[id].vp.queue_free()
			players.erase(id)


# ------------------------------------------------------------------ монстры

static func _spikes(p: Node3D, c: Vector3, r: float, n: int, sz: float, m: Material, sd: int, from_y := -0.1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var made := 0
	while made < n:
		var d := Vector3(rng.randf_range(-1, 0.55), rng.randf_range(from_y, 1), rng.randf_range(-1, 1)).normalized()
		if d.y < from_y:
			continue
		made += 1
		var s := cyl(p, c + d * r, sz * 0.32, sz * rng.randf_range(0.8, 1.5), m, Vector3.ZERO, 0.0)
		var side := d.cross(Vector3(0.3, 0.2, 0.9)).normalized()
		s.basis = Basis(side, d, side.cross(d))


static func _eye(p: Node3D, pos: Vector3, r: float, c := Color(1.0, 0.86, 0.35)) -> void:
	ball(p, pos, r, mat(c, 2.2))
	ball(p, pos + Vector3(r * 0.75, 0, 0), r * 0.45, mat(Color(0.03, 0.0, 0.02)))


func _new_monster(type: int) -> Dictionary:
	var root := Node3D.new()
	# те же звери, но под каждую планету своя шкура
	var red := mat([Color(0.86, 0.13, 0.20), Color(0.42, 0.62, 0.86), Color(0.30, 0.16, 0.14), Color(0.72, 0.22, 0.66), Color(0.24, 0.30, 0.62), Color(0.12, 0.50, 0.54), Color(0.88, 0.40, 0.36)][planet], 0.05, 0.9, 0.0, true)
	var deep := mat([Color(0.50, 0.05, 0.13), Color(0.20, 0.32, 0.58), Color(0.85, 0.30, 0.08), Color(0.22, 0.42, 0.46), Color(0.13, 0.15, 0.34), Color(0.86, 0.44, 0.40), Color(0.44, 0.06, 0.16)][planet], 0.0 if planet != 2 else 0.5, 0.9, 0.0, true)
	var bone := mat([Color(0.95, 0.88, 0.76), Color(0.86, 0.96, 1.0), Color(0.16, 0.13, 0.13), Color(0.75, 1.0, 0.80), Color(0.60, 0.92, 1.0), Color(0.86, 1.0, 0.94), Color(0.96, 0.90, 0.78)][planet], 0.1)
	var mouth := mat(Color(0.10, 0.0, 0.03))
	var legs: Array = []
	var arms: Array = []
	var body := pivot(root)
	match type:
		0:
			ball(body, Vector3(-0.10, 0.30, 0), 0.27, red, Vector3(1.25, 0.85, 1.0))
			ball(body, Vector3(0.24, 0.30, 0), 0.18, deep)
			_spikes(body, Vector3(-0.12, 0.32, 0), 0.24, 9, 0.16, deep, 1, 0.2)
			for z in [-0.09, 0.09]:
				_eye(body, Vector3(0.38, 0.37, z), 0.055)
				cyl(body, Vector3(0.44, 0.22, z * 0.8), 0.035, 0.18, bone, Vector3(0, 0, -PI / 2), 0.0)
			for i in 6:
				var z := -1.0 if i % 2 else 1.0
				var lp := pivot(root, Vector3(-0.22 + (i / 2) * 0.20, 0.26, 0.16 * z))
				limb(lp, Vector3.ZERO, Vector3(0, 0.10, 0.22 * z), 0.04, deep)
				limb(lp, Vector3(0, 0.10, 0.22 * z), Vector3(0, -0.24, 0.36 * z), 0.032, deep)
				legs.append([lp, i * 2.1, 0.5, true])
		1:
			ball(body, Vector3(0, 1.0, 0), 0.72, red, Vector3(0.95, 0.92, 1.12))
			ball(body, Vector3(-0.2, 1.45, 0), 0.52, deep, Vector3(1.0, 0.8, 1.2))
			ball(body, Vector3(0.52, 1.22, 0), 0.36, red)
			ball(body, Vector3(0.70, 1.06, 0), 0.26, mouth, Vector3(0.8, 0.65, 1.1))
			for i in 5:
				cyl(body, Vector3(0.88, 1.13, -0.20 + i * 0.10), 0.045, 0.15, bone, Vector3(0, 0, PI), 0.0)
				cyl(body, Vector3(0.86, 0.95, -0.16 + i * 0.08), 0.045, 0.15, bone, Vector3.ZERO, 0.0)
			for z in [-0.17, 0.17]:
				_eye(body, Vector3(0.80, 1.40, z), 0.075)
			_spikes(body, Vector3(-0.2, 1.35, 0), 0.60, 16, 0.32, bone, 4, 0.15)
			for z in [-1.0, 1.0]:
				var a := pivot(body, Vector3(0.1, 1.35, 0.78 * z))
				ball(a, Vector3.ZERO, 0.32, deep)
				limb(a, Vector3.ZERO, Vector3(0.12, -0.55, 0.14 * z), 0.20, red)
				limb(a, Vector3(0.12, -0.55, 0.14 * z), Vector3(0.38, -0.98, 0.05 * z), 0.24, red)
				for k in 3:
					cyl(a, Vector3(0.58, -1.08, (0.05 + (k - 1) * 0.13) * z), 0.055, 0.24, bone, Vector3(0, 0, -PI / 2 - 0.3), 0.0)
				arms.append([a, PI if z > 0 else 0.0, 0.35])
				var lp := pivot(root, Vector3(-0.05, 0.55, 0.36 * z))
				limb(lp, Vector3.ZERO, Vector3(0, -0.36, 0), 0.24, deep)
				ball(lp, Vector3(0.08, -0.46, 0), 0.24, deep, Vector3(1.2, 0.6, 1.0))
				legs.append([lp, 0.0 if z > 0 else PI, 0.45, false])
		2:
			var acid := Color(0.62, 1.0, 0.30)
			ball(body, Vector3(0, 0.62, 0), 0.34, red, Vector3(0.9, 1.15, 1.0))
			ball(body, Vector3(0.18, 0.72, 0), 0.24, mat(acid, 0.9, 0.5))
			ball(body, Vector3(0.12, 1.16, 0), 0.27, red, Vector3(1.15, 0.9, 1.0))
			cyl(body, Vector3(0.44, 1.10, 0), 0.10, 0.22, deep, Vector3(0, 0, -PI / 2), 0.14)
			ball(body, Vector3(0.55, 1.10, 0), 0.09, mat(acid, 2.0))
			for z in [-0.14, 0.14]:
				_eye(body, Vector3(0.28, 1.32, z), 0.07, acid)
				limb(body, Vector3(0, 0.85, z * 2.2), Vector3(0.22, 0.52, z * 2.9), 0.06, deep)
				cyl(body, Vector3(0.30, 0.44, z * 2.9), 0.05, 0.18, bone, Vector3(0, 0, -2.2), 0.0)
			_spikes(body, Vector3(-0.05, 0.85, 0), 0.34, 9, 0.22, mat(acid.darkened(0.3), 0.5), 6, 0.0)
			for z in [-1.0, 1.0]:
				var lp := pivot(root, Vector3(0, 0.36, 0.17 * z))
				limb(lp, Vector3.ZERO, Vector3(-0.08, -0.18, 0.03 * z), 0.10, deep)
				limb(lp, Vector3(-0.08, -0.18, 0.03 * z), Vector3(0.08, -0.32, 0.03 * z), 0.08, deep)
				legs.append([lp, 0.0 if z > 0 else PI, 0.7, false])
		3:
			var hot := mat(Color(1.0, 0.62, 0.12), 2.2)
			ball(body, Vector3(0, 0.56, 0), 0.42, mat(Color(0.92, 0.30, 0.10), 0.12, 0.9, 0.0, true))
			var rng := RandomNumberGenerator.new()
			rng.seed = 8
			for i in 13:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)).normalized()
				ball(body, Vector3(0, 0.56, 0) + d * 0.36, rng.randf_range(0.08, 0.13), hot)
			for z in [-0.13, 0.13]:
				_eye(body, Vector3(0.40, 0.66, z), 0.06, Color(1, 1, 0.8))
			box(body, Vector3(0.40, 0.48, 0), Vector3(0.06, 0.05, 0.24), mouth)
			for z in [-1.0, 1.0]:
				var lp := pivot(root, Vector3(0, 0.22, 0.17 * z))
				limb(lp, Vector3.ZERO, Vector3(0.04, -0.14, 0), 0.08, deep)
				legs.append([lp, 0.0 if z > 0 else PI, 0.9, false])
		4:
			var earth := mat(Color(0.68, 0.30, 0.22), 0.0, 0.9, 0.0, true)
			for i in 5:
				ball(body, Vector3(0.36 - i * 0.24, 0.32 - i * 0.02, 0), 0.30 - i * 0.035, earth if i % 2 else red)
				if i > 0:
					cyl(body, Vector3(0.36 - i * 0.24, 0.62 - i * 0.055, 0), 0.06, 0.22, bone, Vector3(0, 0, 0.4), 0.0)
			cyl(body, Vector3(0.74, 0.32, 0), 0.20, 0.36, bone, Vector3(0, 0, -PI / 2), 0.0)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.54, 0.50, 0.14 * z), 0.055)
				var a := pivot(body, Vector3(0.36, 0.30, 0.26 * z))
				limb(a, Vector3.ZERO, Vector3(0.22, 0.02, 0.18 * z), 0.09, earth)
				for k in 3:
					cyl(a, Vector3(0.40, -0.03, (0.10 + k * 0.08) * z), 0.045, 0.28, bone, Vector3(0, 0, -PI / 2 - 0.2), 0.0)
				arms.append([a, PI if z > 0 else 0.0, 0.8])
		5:
			var mem := mat(Color(0.88, 0.24, 0.42), 0.15, 0.9, 0.0, true)
			ball(body, Vector3(0, 0.45, 0), 0.24, red, Vector3(1.25, 0.95, 1.0))
			ball(body, Vector3(0.28, 0.52, 0), 0.17, deep)
			for i in 3:
				ball(body, Vector3(-0.28 - i * 0.13, 0.42 - i * 0.03, 0), 0.10 - i * 0.02, deep)
			cyl(body, Vector3(-0.68, 0.36, 0), 0.05, 0.18, bone, Vector3(0, 0, PI / 2), 0.0)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.40, 0.58, 0.09 * z), 0.06, Color(0.5, 0.95, 1.0))
				var w := pivot(body, Vector3(0, 0.55, 0.16 * z))
				ball(w, Vector3(0.02, 0, 0.42 * z), 0.42, mem, Vector3(0.55, 0.05, 1.0))
				ball(w, Vector3(-0.20, 0, 0.30 * z), 0.28, mem, Vector3(0.6, 0.05, 1.0))
				limb(w, Vector3(0.16, 0, 0), Vector3(0.10, 0, 0.82 * z), 0.03, bone)
				arms.append([w, z, -1.0])
		6:
			ball(body, Vector3(0, 1.75, 0), 1.35, red, Vector3(1.0, 0.92, 1.12))
			ball(body, Vector3(-0.5, 2.35, 0), 0.95, deep, Vector3(1.0, 0.8, 1.2))
			ball(body, Vector3(1.0, 1.25, 0), 0.66, mouth, Vector3(0.7, 0.75, 1.25))
			for i in 9:
				var a := -0.95 + i * 0.2375
				cyl(body, Vector3(1.05 + cos(a) * 0.38, 1.62, sin(a) * 0.80), 0.10, 0.46, bone, Vector3(0, 0, PI), 0.0)
				cyl(body, Vector3(1.05 + cos(a) * 0.32, 0.92, sin(a) * 0.72), 0.09, 0.38, bone, Vector3.ZERO, 0.0)
			_eye(body, Vector3(1.10, 2.35, 0), 0.26)
			for z in [-0.58, 0.58]:
				_eye(body, Vector3(1.02, 2.12, z), 0.19)
			_spikes(body, Vector3(-0.35, 2.1, 0), 1.18, 30, 0.62, bone, 12, 0.1)
			_spikes(body, Vector3(0, 1.75, 0), 1.25, 22, 0.35, deep, 13, 0.0)
			for i in 6:
				var z := -1.0 if i % 2 else 1.0
				var lp := pivot(root, Vector3(0.7 - (i / 2) * 0.75, 1.1, 0.95 * z))
				limb(lp, Vector3.ZERO, Vector3(0.1, 0.35, 0.65 * z), 0.24, deep)
				limb(lp, Vector3(0.1, 0.35, 0.65 * z), Vector3(0.2, -1.0, 1.0 * z), 0.17, red)
				cyl(lp, Vector3(0.24, -1.02, 1.0 * z), 0.16, 0.30, bone, Vector3(0, 0, PI), 0.0)
				legs.append([lp, i * 2.1, 0.28, true])
		7:
			# Корнехват: пень с корнями-щупальцами
			var bark := mat(Color(0.36, 0.27, 0.17), 0.0, 0.95, 0.0, true)
			var leaf := mat(Color(0.30, 0.62, 0.22), 0.05, 0.9, 0.0, true)
			cyl(body, Vector3(0, 0.62, 0), 0.34, 0.95, bark, Vector3.ZERO, 0.24)
			for q in [[0.0, 1.22, 0.0, 0.36], [-0.22, 1.10, 0.22, 0.26], [-0.12, 1.12, -0.26, 0.28]]:
				ball(body, Vector3(q[0], q[1], q[2]), q[3], leaf)
			for z in [-0.11, 0.11]:
				_eye(body, Vector3(0.27, 0.86, z), 0.07, Color(0.85, 1.0, 0.35))
			box(body, Vector3(0.29, 0.62, 0), Vector3(0.08, 0.10, 0.26), mouth)
			for i in 6:
				var a := TAU * i / 6.0
				var lp := pivot(root, Vector3(cos(a) * 0.22, 0.24, sin(a) * 0.22))
				limb(lp, Vector3.ZERO, Vector3(cos(a) * 0.34, 0.02, sin(a) * 0.34), 0.08, bark)
				limb(lp, Vector3(cos(a) * 0.34, 0.02, sin(a) * 0.34), Vector3(cos(a) * 0.62, -0.20, sin(a) * 0.62), 0.05, bark)
				legs.append([lp, i * 1.4, 0.35, true])
		8:
			# Вожак: рогатый зверь с золотой гривой
			var gold := mat(Color(1.0, 0.70, 0.20), 0.7)
			ball(body, Vector3(-0.15, 0.72, 0), 0.42, red, Vector3(1.35, 0.95, 1.0))
			ball(body, Vector3(0.42, 0.98, 0), 0.30, deep)
			ball(body, Vector3(0.66, 0.88, 0), 0.17, deep)
			_spikes(body, Vector3(0.18, 0.95, 0), 0.36, 20, 0.40, gold, 31, -0.2)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.62, 1.08, 0.13 * z), 0.06)
				limb(body, Vector3(0.40, 1.20, 0.16 * z), Vector3(0.30, 1.50, 0.40 * z), 0.06, bone)
				limb(body, Vector3(0.30, 1.50, 0.40 * z), Vector3(0.55, 1.74, 0.46 * z), 0.045, bone)
				for x in [-0.5, 0.25]:
					var lp := pivot(root, Vector3(x, 0.52, 0.24 * z))
					limb(lp, Vector3.ZERO, Vector3(0.04, -0.40, 0), 0.10, deep)
					legs.append([lp, (0.0 if x > 0 else PI) + (0.0 if z > 0 else PI), 0.6, false])
		9:
			# Мерзляк: сутулый ледяной бес с сосульками
			var ice := mat(Color(0.62, 0.86, 1.0), 0.45, 0.2)
			ball(body, Vector3(0, 0.52, 0), 0.27, red, Vector3(0.95, 1.1, 1.0))
			ball(body, Vector3(0.16, 0.86, 0), 0.22, deep)
			_spikes(body, Vector3(-0.05, 0.62, 0), 0.24, 13, 0.34, ice, 41, 0.0)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.33, 0.92, 0.09 * z), 0.055, Color(0.6, 1.0, 1.0))
				var a := pivot(body, Vector3(0.05, 0.62, 0.26 * z))
				limb(a, Vector3.ZERO, Vector3(0.30, -0.16, 0.06 * z), 0.06, deep)
				for k in 3:
					cyl(a, Vector3(0.44, -0.18, (0.02 + k * 0.05) * z), 0.03, 0.24, ice, Vector3(0, 0, -PI / 2), 0.0)
				arms.append([a, PI if z > 0 else 0.0, 0.7])
				var lp := pivot(root, Vector3(0, 0.30, 0.13 * z))
				limb(lp, Vector3.ZERO, Vector3(0.03, -0.24, 0), 0.075, deep)
				legs.append([lp, 0.0 if z > 0 else PI, 0.8, false])
		10:
			# Осколочник: ходячая глыба кристаллов
			var ice := mat(Color(0.66, 0.90, 1.0), 0.5, 0.15)
			var core := mat(Color(0.30, 0.65, 1.0), 1.6)
			ball(body, Vector3(0, 0.72, 0), 0.36, core)
			_spikes(body, Vector3(0, 0.72, 0), 0.32, 30, 0.62, ice, 51, -0.7)
			for z in [-0.12, 0.12]:
				_eye(body, Vector3(0.42, 0.80, z), 0.07, Color(1, 1, 1))
			for z in [-1.0, 1.0]:
				var lp := pivot(root, Vector3(0, 0.40, 0.22 * z))
				limb(lp, Vector3.ZERO, Vector3(0, -0.32, 0.04 * z), 0.12, ice)
				legs.append([lp, 0.0 if z > 0 else PI, 0.5, false])
		11:
			# Угольник: пёс из углей с огненной холкой
			var coal := mat(Color(0.13, 0.10, 0.10), 0.0, 0.95, 0.0, true)
			var fire := mat(Color(1.0, 0.52, 0.12), 2.2)
			ball(body, Vector3(-0.08, 0.42, 0), 0.24, coal, Vector3(1.6, 0.9, 0.95))
			ball(body, Vector3(0.38, 0.54, 0), 0.18, coal)
			box(body, Vector3(0.55, 0.47, 0), Vector3(0.20, 0.08, 0.13), fire)
			_spikes(body, Vector3(-0.05, 0.46, 0), 0.22, 15, 0.34, fire, 61, 0.45)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.50, 0.62, 0.08 * z), 0.05, Color(1.0, 0.9, 0.5))
				for x in [-0.35, 0.18]:
					var lp := pivot(root, Vector3(x, 0.34, 0.15 * z))
					limb(lp, Vector3.ZERO, Vector3(0.03, -0.28, 0), 0.06, coal)
					legs.append([lp, (0.0 if x > 0 else PI) + (0.0 if z > 0 else 0.6), 0.9, false])
		12:
			# Магмовый голем: базальтовые плиты, внутри лава
			var rock := mat(Color(0.22, 0.19, 0.19), 0.0, 0.95, 0.0, true)
			var lava := mat(Color(1.0, 0.45, 0.10), 1.8)
			ball(body, Vector3(0, 1.10, 0), 0.60, lava)
			var rn := RandomNumberGenerator.new()
			rn.seed = 71
			for i in 22:
				var d := Vector3(rn.randf_range(-1, 1), rn.randf_range(-0.8, 1), rn.randf_range(-1, 1)).normalized()
				box(body, Vector3(0, 1.10, 0) + d * 0.58, Vector3(0.36, 0.30, 0.34), rock, Vector3(rn.randf() * 3, rn.randf() * 3, rn.randf() * 3))
			box(body, Vector3(0.30, 1.72, 0), Vector3(0.40, 0.34, 0.44), rock)
			for z in [-0.11, 0.11]:
				_eye(body, Vector3(0.50, 1.76, z), 0.07, Color(1.0, 0.85, 0.35))
			for z in [-1.0, 1.0]:
				var a := pivot(body, Vector3(0.05, 1.42, 0.72 * z))
				ball(a, Vector3.ZERO, 0.24, lava)
				box(a, Vector3(0.06, -0.38, 0.06 * z), Vector3(0.34, 0.56, 0.34), rock)
				box(a, Vector3(0.22, -0.86, 0.04 * z), Vector3(0.46, 0.42, 0.46), rock, Vector3(0.2, 0.3, 0.1))
				arms.append([a, PI if z > 0 else 0.0, 0.35])
				var lp := pivot(root, Vector3(0, 0.58, 0.30 * z))
				box(lp, Vector3(0, -0.28, 0), Vector3(0.38, 0.56, 0.36), rock)
				legs.append([lp, 0.0 if z > 0 else PI, 0.4, false])
		13:
			# Споровик: гриб на ножках, плюётся спорами
			var stalk := mat(Color(0.74, 0.68, 0.76), 0.0, 0.9, 0.0, true)
			var glow := mat(Color(0.65, 1.0, 0.50), 1.6)
			cyl(body, Vector3(0, 0.50, 0), 0.22, 0.62, stalk, Vector3.ZERO, 0.17)
			ball(body, Vector3(0, 0.88, 0), 0.44, red, Vector3(1.0, 0.62, 1.0))
			for i in 9:
				var a := i * 2.4
				ball(body, Vector3(cos(a) * 0.30, 1.0 + 0.10 * sin(i * 1.7), sin(a) * 0.30), 0.07, glow)
			for z in [-0.08, 0.08]:
				_eye(body, Vector3(0.20, 0.60, z), 0.05, Color(0.9, 1.0, 0.6))
			ball(body, Vector3(0.22, 0.42, 0), 0.08, glow)
			for z in [-1.0, 1.0]:
				var lp := pivot(root, Vector3(0, 0.24, 0.13 * z))
				limb(lp, Vector3.ZERO, Vector3(0.04, -0.18, 0.02 * z), 0.07, stalk)
				legs.append([lp, 0.0 if z > 0 else PI, 0.8, false])
		14:
			# Матка: раздутое брюхо с яйцами
			var sac := mat(Color(0.80, 0.42, 0.90), 0.25, 0.4, 0.0, true)
			var egg := mat(Color(0.75, 1.0, 0.65), 1.5)
			ball(body, Vector3(-0.55, 0.85, 0), 0.68, sac, Vector3(1.15, 0.95, 1.05))
			for i in 12:
				var a := i * 2.4
				var h := -0.4 + i * 0.12
				ball(body, Vector3(-0.60 + cos(a) * 0.62 * sqrt(maxf(0.1, 1.0 - h * h)), 0.88 + h * 0.60, sin(a) * 0.66 * sqrt(maxf(0.1, 1.0 - h * h))), 0.13, egg)
			ball(body, Vector3(0.28, 0.95, 0), 0.34, deep)
			ball(body, Vector3(0.62, 1.12, 0), 0.24, red)
			for z in [-1.0, 1.0]:
				for k in 2:
					_eye(body, Vector3(0.80, 1.16 + k * 0.10, (0.07 + k * 0.05) * z), 0.05, Color(0.85, 1.0, 0.5))
				cyl(body, Vector3(0.86, 0.98, 0.09 * z), 0.05, 0.26, bone, Vector3(0, 0, -PI / 2 - 0.3), 0.0)
			for i in 6:
				var z := -1.0 if i % 2 else 1.0
				var lp := pivot(root, Vector3(0.40 - (i / 2) * 0.32, 0.72, 0.28 * z))
				limb(lp, Vector3.ZERO, Vector3(0.05, 0.28, 0.42 * z), 0.075, deep)
				limb(lp, Vector3(0.05, 0.28, 0.42 * z), Vector3(0.10, -0.68, 0.70 * z), 0.055, deep)
				legs.append([lp, i * 2.1, 0.32, true])
		15:
			# Ледяной титан: глыбы льда на каменных ногах
			var ice := mat(Color(0.55, 0.82, 0.98), 0.25, 0.3)
			var pale := mat(Color(0.90, 0.97, 1.0), 0.35, 0.3)
			var rock := mat(Color(0.24, 0.32, 0.44), 0.0, 0.9)
			bulk(body, Vector3(0, 1.05, 0), 1.7, 1.9, 1.5, 0.35, 0.0, ice)
			bulk(body, Vector3(-0.10, 2.05, 0), 1.3, 2.3, 0.75, 0.3, 0.0, pale)
			ball(body, Vector3(0.62, 2.45, 0), 0.46, ice, Vector3(1, 0.9, 1.1))
			box(body, Vector3(0.98, 2.30, 0), Vector3(0.20, 0.12, 0.52), mouth)
			for z in [-0.20, 0.20]:
				_eye(body, Vector3(1.0, 2.56, z), 0.10, Color(0.35, 0.95, 1.0))
			_spikes(body, Vector3(-0.35, 2.35, 0), 0.75, 18, 0.85, pale, 41, 0.15)
			ball(body, Vector3(0.80, 1.55, 0), 0.24, mat(Color(0.30, 0.90, 1.0), 2.6))
			for z in [-1.0, 1.0]:
				var a := pivot(body, Vector3(0.05, 2.25, 1.25 * z))
				ball(a, Vector3.ZERO, 0.48, rock)
				limb(a, Vector3.ZERO, Vector3(0.25, -0.85, 0.25 * z), 0.28, ice)
				ball(a, Vector3(0.45, -1.45, 0.18 * z), 0.50, pale)
				_spikes(a, Vector3(0.45, -1.45, 0.18 * z), 0.42, 8, 0.34, ice, 42, -0.6)
				arms.append([a, PI if z > 0 else 0.0, 0.30])
				var lp := pivot(root, Vector3(-0.05, 0.85, 0.60 * z))
				limb(lp, Vector3.ZERO, Vector3(0, -0.60, 0), 0.36, rock)
				ball(lp, Vector3(0.12, -0.68, 0), 0.38, rock, Vector3(1.3, 0.5, 1.0))
				legs.append([lp, 0.0 if z > 0 else PI, 0.35, false])
		16:
			# Магмовый владыка: чёрная корка, лава в трещинах, корона рогов
			var crust := mat(Color(0.13, 0.10, 0.10), 0.0, 0.95)
			var lava := mat(Color(1.0, 0.42, 0.08), 2.4)
			var hot := mat(Color(1.0, 0.75, 0.25), 2.8)
			ball(body, Vector3(0, 1.45, 0), 1.12, lava, Vector3(1.0, 1.0, 1.05))
			for i in 26:
				var h := i * 2.399
				var y := 1.0 - 2.0 * (i + 0.5) / 26.0
				var q := Vector3(cos(h) * sqrt(1.0 - y * y), y, sin(h) * sqrt(1.0 - y * y))
				box(body, Vector3(0, 1.45, 0) + q * 1.08, Vector3(0.50, 0.42, 0.46), crust, Vector3(h, y * 2.0, i))
			ball(body, Vector3(0.55, 2.55, 0), 0.52, crust)
			box(body, Vector3(1.0, 2.36, 0), Vector3(0.14, 0.13, 0.50), hot)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(0.98, 2.66, 0.22 * z), 0.11, Color(1.0, 0.80, 0.2))
				limb(body, Vector3(0.45, 2.90, 0.30 * z), Vector3(0.20, 3.45, 0.70 * z), 0.13, crust)
				limb(body, Vector3(0.20, 3.45, 0.70 * z), Vector3(0.65, 3.80, 0.62 * z), 0.08, hot)
				var a := pivot(body, Vector3(0.10, 2.05, 1.15 * z))
				limb(a, Vector3.ZERO, Vector3(0.30, -0.70, 0.30 * z), 0.28, crust)
				limb(a, Vector3(0.30, -0.70, 0.30 * z), Vector3(0.75, -1.15, 0.10 * z), 0.24, lava)
				ball(a, Vector3(0.88, -1.25, 0.08 * z), 0.40, crust)
				arms.append([a, PI if z > 0 else 0.0, 0.40])
				var lp := pivot(root, Vector3(-0.10, 0.75, 0.55 * z))
				limb(lp, Vector3.ZERO, Vector3(0, -0.55, 0), 0.33, crust)
				ball(lp, Vector3(0.12, -0.62, 0), 0.36, crust, Vector3(1.3, 0.5, 1.0))
				legs.append([lp, 0.0 if z > 0 else PI, 0.4, false])
		17:
			# Споровая королева: шляпа-корона, мешки со спорами, длинные ноги
			var skin := mat(Color(0.55, 0.26, 0.72), 0.12, 0.8, 0.0, true)
			var cap := mat(Color(0.86, 0.34, 0.92), 0.35, 0.7, 0.0, true)
			var spore := mat(Color(0.72, 1.0, 0.45), 2.0)
			ball(body, Vector3(-0.75, 1.55, 0), 0.95, skin, Vector3(1.35, 1.0, 1.0))
			for i in 11:
				var a := i * 2.4
				ball(body, Vector3(-0.85 + cos(a) * 0.75, 1.75 + 0.55 * sin(i * 1.3), sin(a) * 0.80), 0.20 + 0.05 * (i % 3), spore)
			ball(body, Vector3(0.45, 1.75, 0), 0.52, skin)
			ball(body, Vector3(0.80, 2.15, 0), 0.38, skin)
			ball(body, Vector3(0.70, 2.55, 0), 0.92, cap, Vector3(1, 0.42, 1))
			for i in 8:
				var a := TAU * i / 8.0
				cyl(body, Vector3(0.70 + cos(a) * 0.62, 2.90, sin(a) * 0.62), 0.07, 0.55, spore, Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4), 0.0)
			for z in [-0.16, 0.16]:
				_eye(body, Vector3(1.12, 2.18, z), 0.10, Color(0.85, 1.0, 0.4))
				cyl(body, Vector3(1.10, 1.92, z * 0.7), 0.05, 0.28, bone, Vector3(0, 0, PI), 0.0)
			for i in 8:
				var z := -1.0 if i % 2 else 1.0
				var lp := pivot(root, Vector3(0.65 - (i / 2) * 0.55, 1.35, 0.45 * z))
				limb(lp, Vector3.ZERO, Vector3(0.05, 0.65, 0.75 * z), 0.12, skin)
				limb(lp, Vector3(0.05, 0.65, 0.75 * z), Vector3(0.10, -1.30, 1.35 * z), 0.07, skin)
				legs.append([lp, i * 2.1, 0.26, true])
		18:
			# Древний корень: огромный пень с пастью и лапами-корнями
			var bark := mat(Color(0.34, 0.25, 0.16), 0.0, 0.95, 0.0, true)
			var moss := mat(Color(0.34, 0.60, 0.22), 0.05, 0.95, 0.0, true)
			var sap := mat(Color(1.0, 0.75, 0.20), 2.2)
			cyl(body, Vector3(0, 1.05, 0), 1.05, 2.0, bark, Vector3.ZERO, 0.72)
			for i in 9:
				var a := TAU * i / 9.0
				limb(body, Vector3(cos(a) * 0.62, 1.95, sin(a) * 0.62), Vector3(cos(a) * 1.05, 2.70 + 0.35 * (i % 3), sin(a) * 1.05), 0.12, bark)
				ball(body, Vector3(cos(a) * 1.05, 2.70 + 0.35 * (i % 3), sin(a) * 1.05), 0.28 + 0.06 * (i % 2), moss)
			ball(body, Vector3(0.0, 2.05, 0), 0.72, moss, Vector3(1, 0.35, 1))
			box(body, Vector3(0.88, 0.95, 0), Vector3(0.24, 0.42, 1.02), mouth)
			for i in 6:
				cyl(body, Vector3(0.98, 1.10, -0.40 + i * 0.16), 0.06, 0.26, bone, Vector3(0, 0, PI), 0.0)
				cyl(body, Vector3(1.0, 0.80, -0.40 + i * 0.16), 0.06, 0.22, bone, Vector3.ZERO, 0.0)
			for z in [-0.34, 0.34]:
				_eye(body, Vector3(0.84, 1.55, z), 0.15, Color(1.0, 0.75, 0.2))
			for i in 4:
				ball(body, Vector3(0.60 - i * 0.5, 0.65 + 0.4 * (i % 2), 0.86 - i * 0.05), 0.10, sap)
			for i in 10:
				var a := TAU * i / 10.0
				var lp := pivot(root, Vector3(cos(a) * 0.75, 0.40, sin(a) * 0.75))
				limb(lp, Vector3.ZERO, Vector3(cos(a) * 0.70, 0.10, sin(a) * 0.70), 0.17, bark)
				limb(lp, Vector3(cos(a) * 0.70, 0.10, sin(a) * 0.70), Vector3(cos(a) * 1.35, -0.34, sin(a) * 1.35), 0.10, bark)
				legs.append([lp, i * 1.4, 0.16, true])
		19:
			# Снежный охотник: белый зверь с лезвиями на лапах
			var fur := mat(Color(0.90, 0.95, 1.0), 0.12, 0.95, 0.0, true)
			var dusk := mat(Color(0.32, 0.42, 0.62), 0.0, 0.9, 0.0, true)
			var blade := mat(Color(0.45, 0.92, 1.0), 1.6)
			ball(body, Vector3(-0.25, 1.10, 0), 0.66, fur, Vector3(1.5, 0.9, 0.9))
			ball(body, Vector3(0.50, 1.35, 0), 0.52, fur)
			ball(body, Vector3(0.98, 1.45, 0), 0.32, dusk, Vector3(1.4, 0.8, 0.9))
			_spikes(body, Vector3(0.05, 1.40, 0), 0.58, 24, 0.50, fur, 51, 0.0)
			limb(body, Vector3(-1.05, 1.15, 0), Vector3(-1.80, 1.75, 0), 0.16, fur)
			for z in [-1.0, 1.0]:
				_eye(body, Vector3(1.08, 1.62, 0.17 * z), 0.09, Color(1.0, 0.30, 0.30))
				cyl(body, Vector3(1.22, 1.20, 0.13 * z), 0.05, 0.30, bone, Vector3(0, 0, PI), 0.0)
				limb(body, Vector3(0.62, 1.75, 0.26 * z), Vector3(0.40, 2.15, 0.38 * z), 0.09, dusk)
				for x in [-0.75, 0.55]:
					var lp := pivot(root, Vector3(x, 0.90, 0.42 * z))
					limb(lp, Vector3.ZERO, Vector3(-0.10, -0.42, 0.10 * z), 0.17, fur)
					limb(lp, Vector3(-0.10, -0.42, 0.10 * z), Vector3(0.10, -0.80, 0.10 * z), 0.11, dusk)
					for k in 3:
						cyl(lp, Vector3(0.28, -0.80, (0.10 + (k - 1) * 0.09) * z), 0.04, 0.34, blade, Vector3(0, 0, -PI / 2), 0.0)
					legs.append([lp, (0.0 if x > 0 else PI) + (0.0 if z > 0 else PI), 0.7, false])
		20:
			# Страж горнила: каменная печь с двумя лицами
			var stone := mat(Color(0.34, 0.27, 0.24), 0.0, 0.95)
			var iron := mat(Color(0.20, 0.18, 0.19), 0.0, 0.5, 0.5)
			var fire := mat(Color(1.0, 0.55, 0.12), 2.8)
			cyl(body, Vector3(0, 1.30, 0), 0.95, 1.60, stone, Vector3.ZERO, 0.78)
			for y in [0.62, 1.30, 1.98]:
				ring(body, Vector3(0, y, 0), 0.94 - y * 0.06, 0.09, iron)
			for sd in [1.0, -1.0]:
				box(body, Vector3(0.84 * sd, 1.05, 0), Vector3(0.16, 0.46, 0.74), fire)
				for i in 4:
					box(body, Vector3(0.90 * sd, 1.05, -0.27 + i * 0.18), Vector3(0.12, 0.50, 0.05), iron)
				for z in [-0.26, 0.26]:
					_eye(body, Vector3(0.80 * sd, 1.65, z), 0.12, Color(1.0, 0.70, 0.15))
			cyl(body, Vector3(0, 2.35, 0), 0.62, 0.45, iron, Vector3.ZERO, 0.34)
			ball(body, Vector3(0, 2.62, 0), 0.32, fire)
			for z in [-1.0, 1.0]:
				var a := pivot(body, Vector3(0, 1.75, 1.05 * z))
				ball(a, Vector3.ZERO, 0.34, iron)
				limb(a, Vector3.ZERO, Vector3(0.12, -0.75, 0.22 * z), 0.20, stone)
				box(a, Vector3(0.22, -1.20, 0.24 * z), Vector3(0.62, 0.55, 0.50), stone)
				box(a, Vector3(0.22, -1.20, 0.24 * z), Vector3(0.66, 0.12, 0.54), fire)
				arms.append([a, PI if z > 0 else 0.0, 0.45])
				var lp := pivot(root, Vector3(0, 0.55, 0.45 * z))
				box(lp, Vector3(0.04, -0.28, 0), Vector3(0.58, 0.50, 0.44), stone)
				legs.append([lp, 0.0 if z > 0 else PI, 0.4, false])
		21:
			# Мыслящий гриб: прозрачный купол с мозгом и щупальца
			var brain := mat(Color(1.0, 0.52, 0.72), 0.5, 0.7, 0.0, true)
			var stem := mat(Color(0.78, 0.72, 0.86), 0.05, 0.9, 0.0, true)
			var glowp := mat(Color(0.60, 1.0, 0.95), 2.2)
			cyl(body, Vector3(0, 0.85, 0), 0.62, 1.30, stem, Vector3.ZERO, 0.42)
			ball(body, Vector3(0, 1.85, 0), 0.98, brain, Vector3(1.05, 0.78, 1.0))
			for i in 22:
				var h := i * 2.399
				var y := 1.0 - (i + 0.5) / 15.0
				var r := sqrt(maxf(0.0, 1.0 - y * y))
				ball(body, Vector3(cos(h) * r * 0.92, 1.88 + y * 0.66, sin(h) * r * 0.88), 0.22, brain)
			ring(body, Vector3(0, 1.42, 0), 0.92, 0.10, mat(Color(0.50, 0.22, 0.66), 0.2))
			for i in 9:
				var a := TAU * i / 9.0
				ball(body, Vector3(cos(a) * 0.96, 1.36, sin(a) * 0.96), 0.09, glowp)
			_eye(body, Vector3(0.58, 0.95, 0), 0.22, Color(0.6, 1.0, 0.95))
			for z in [-0.26, 0.26]:
				_eye(body, Vector3(0.52, 0.62, z), 0.10, Color(0.6, 1.0, 0.95))
			for i in 7:
				var a := TAU * i / 7.0
				var lp := pivot(root, Vector3(cos(a) * 0.42, 0.40, sin(a) * 0.42))
				limb(lp, Vector3.ZERO, Vector3(cos(a) * 0.62, 0.18, sin(a) * 0.62), 0.12, stem)
				limb(lp, Vector3(cos(a) * 0.62, 0.18, sin(a) * 0.62), Vector3(cos(a) * 1.10, -0.34, sin(a) * 1.10), 0.07, brain)
				legs.append([lp, i * 1.7, 0.30, true])
	if type < 6:
		Beasts.adorn(type, planet, body)
	elif type >= CELLS.size():
		Beasts.build(type, root, body, legs, arms)
	return {"root": root, "body": body, "legs": legs, "arms": arms}


func sheet(type: int) -> Texture2D:
	if sheets[type] == null:
		var c := cell(type)
		var vp := _stage(c * DIRS, c, _look(type), _ppm(type))
		var list := []
		var proto := _new_monster(type)
		bake(proto.root)
		for i in DIRS:
			var m := proto if i == 0 else _clone(proto)
			m.root.position.x = (i - (DIRS - 1) * 0.5) * c / _ppm(type)
			m.root.rotation.y = -TAU * i / DIRS
			vp.add_child(m.root)
			list.append(m)
		sheets[type] = {"vp": vp, "m": list, "seen": t}
	sheets[type].seen = t
	return sheets[type].vp.get_texture()


## Тот же узел в копии: идём по номерам детей, имена при копировании меняются
static func _same(a: Node, b: Node, n: Node) -> Node:
	var path := []
	while n != a:
		path.push_front(n.get_index())
		n = n.get_parent()
	for i in path:
		b = b.get_child(i)
	return b


static func _clone(p: Dictionary) -> Dictionary:
	var r: Node3D = p.root.duplicate()
	var fix := func(list: Array) -> Array:
		return list.map(func(e):
			var c: Array = e.duplicate()
			c[0] = _same(p.root, r, e[0])
			return c)
	return {"root": r, "body": _same(p.root, r, p.body), "legs": fix.call(p.legs), "arms": fix.call(p.arms)}


## Собрать все листы заранее, чтобы игра не дёргалась при первом появлении монстра
func prebuild(pl: int) -> void:
	for i in [0, 1, 2, 3, 4, 5, Defs.LAIR_BOSS[pl]] + Defs.NATIVE[pl]:
		sheet(i)
		sheets[i].seen = -10.0


## Босс остаётся огромным, остальные того же масштаба, что космонавт
static func _ppm(type: int) -> float:
	return 32.0 if Defs.ENEMIES[type].has("boss") else PPA


static func cell(type: int) -> int:
	return Beasts.CELL[type - CELLS.size()] if type >= CELLS.size() else CELLS[type]


static func _look(type: int) -> float:
	return Beasts.LOOK[type - CELLS.size()] if type >= CELLS.size() else [0.30, 1.0, 0.70, 0.50, 0.35, 0.48, 1.65, 0.75, 0.80, 0.50, 0.75, 0.45, 1.10, 0.70, 0.90, 1.75, 1.70, 1.80, 1.45, 1.05, 1.50, 1.40][type]


func monster_foot(type: int) -> float:
	return cell(type) * 0.5 + foot(_look(type), _ppm(type))


func _process(dt: float) -> void:
	t += dt
	frame += 1
	cleanup()
	props_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if (t - props_seen < 0.5 and frame % 2 == 0) or frame < 4 else SubViewport.UPDATE_DISABLED
	big_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if (t - big_seen < 0.5 and frame % 3 == 0) or frame < 4 else SubViewport.UPDATE_DISABLED
	if spin:
		spin.rotation.y = t * 9.0
	for type in KINDS:
		var s = sheets[type]
		if s == null:
			continue
		# листы обновляются через кадр по очереди: на глаз не видно, а видеокарте вдвое легче
		var on: bool = t - s.seen < 0.5 and (frame + type) % 2 == 0
		s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED
		if not on:
			continue
		var far := type - CELLS.size()
		var k: float = Beasts.STEP[far] if far >= 0 else [16.0, 6.0, 9.0, 13.0, 9.0, 18.0, 5.0, 6.0, 9.0, 12.0, 6.0, 15.0, 4.5, 8.0, 5.0, 4.0, 4.5, 6.0, 3.0, 9.0, 3.6, 4.0][type]
		var ph := t * k
		for m in s.m:
			m.body.position.y = absf(sin(ph * 0.5)) * (Beasts.BOB[far] if far >= 0 else [0.03, 0.07, 0.05, 0.06, 0.02, 0.08, 0.10, 0.03, 0.06, 0.04, 0.05, 0.05, 0.05, 0.05, 0.04, 0.08, 0.08, 0.16, 0.04, 0.10, 0.07, 0.07][type])
			if type == 3:
				m.body.scale = Vector3.ONE * (1.0 + 0.06 * sin(t * 12.0))
			for l in m.legs:
				if l[3]:
					l[0].rotation.y = sin(ph + l[1]) * l[2]
				else:
					l[0].rotation.z = sin(ph + l[1]) * l[2]
			for a in m.arms:
				if a[2] < 0.0:
					a[0].rotation.x = -a[1] * (0.15 + sin(ph) * 0.65)
				else:
					a[0].rotation.z = sin(ph + a[1]) * a[2]
	_animate_props()


# ------------------------------------------------------------------ предметы бункера и постройки

func _make_props() -> void:
	props_vp = _stage(PROP_W * PROPS.size(), PROP_H, 0.95, PPA)
	for i in PROPS.size():
		var n := pivot(props_vp, Vector3((i - (PROPS.size() - 1) * 0.5) * PROP_W / PPA, 0, 0))
		props[PROPS[i]] = n
		_prop(n, PROPS[i])
		bake(n)


## Приборы бункера и корабля: свой кадр у каждой группы
func gear_tex(kind: String) -> Texture2D:
	var ship := GearModels.SHIP.has(kind)
	var key := "ship" if ship else "bunker"
	if not gear_vp.has(key):
		var list: Array = GearModels.SHIP if ship else GearModels.LIST
		var w := GearModels.WS if ship else GearModels.W
		var vp := _stage(w * list.size(), GearModels.H, GearModels.LOOK, PPA)
		for i in list.size():
			var n := pivot(vp, Vector3((i - (list.size() - 1) * 0.5) * w / PPA, 0, 0))
			GearModels.build(n, list[i])
			bake(n)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		gear_vp[key] = vp
		gear_seen[key] = frame
	elif frame - gear_seen[key] < 4:
		# первый кадр у части видеокарт пустой, поэтому рисуем ещё пару раз
		gear_vp[key].render_target_update_mode = SubViewport.UPDATE_ONCE
	return gear_vp[key].get_texture()


static func gear_region(kind: String) -> Rect2:
	var i := GearModels.SHIP.find(kind)
	if i >= 0:
		return Rect2(i * GearModels.WS, 0, GearModels.WS, GearModels.H)
	return Rect2(maxi(0, GearModels.LIST.find(kind)) * GearModels.W, 0, GearModels.W, GearModels.H)


static func gear_foot() -> float:
	return GearModels.H * 0.5 + foot(GearModels.LOOK, PPA)


func prop_region(p: String) -> Rect2:
	return Rect2(PROPS.find(p) * PROP_W, 0, PROP_W, PROP_H)


static func prop_foot() -> float:
	return PROP_H * 0.5 + foot(0.95, PPA)


## Лицевая сторона предметов смотрит на камеру (+Z)
func _prop(n: Node3D, kind: String) -> void:
	var steel := mat(Color(0.42, 0.47, 0.52), 0.0, 0.6, 0.2)
	var dark := mat(Color(0.13, 0.15, 0.18), 0.0, 0.8)
	var light := mat(Color(0.74, 0.78, 0.80), 0.0, 0.6)
	var wood := mat(Color(0.62, 0.42, 0.22), 0.0, 0.9)
	var yellow := mat(Color(0.95, 0.74, 0.18), 0.0, 0.8)
	var green := mat(Color(0.35, 1.0, 0.55), 2.0)
	var redl := mat(Color(1.0, 0.25, 0.18), 2.0)
	var cyan := mat(Color(0.35, 0.90, 1.0), 1.6)
	match kind:
		"crate":
			# припасы: деревянный ящик, сверху видна еда
			box(n, Vector3(0, 0.26, 0), Vector3(0.84, 0.50, 0.56), wood)
			for x in [-0.39, 0.39]:
				box(n, Vector3(x, 0.27, 0), Vector3(0.08, 0.54, 0.60), mat(Color(0.42, 0.27, 0.13)))
			for y in [0.14, 0.38]:
				box(n, Vector3(0, y, 0.285), Vector3(0.80, 0.03, 0.02), mat(Color(0.38, 0.24, 0.12)))
			for i in 3:
				cyl(n, Vector3(-0.24 + i * 0.24, 0.56, -0.05 + 0.08 * (i % 2)), 0.10, 0.18, mat([Color(0.85, 0.25, 0.18), Color(0.90, 0.75, 0.25), Color(0.35, 0.65, 0.35)][i]))
				ring(n, Vector3(-0.24 + i * 0.24, 0.65, -0.05 + 0.08 * (i % 2)), 0.09, 0.015, light)
		"crate_gun":
			# оружейный: оливковый ящик с рядами патронов
			var olive := mat(Color(0.34, 0.44, 0.24), 0.0, 0.9)
			box(n, Vector3(0, 0.22, 0), Vector3(1.04, 0.44, 0.52), olive)
			box(n, Vector3(0, 0.46, -0.22), Vector3(1.08, 0.40, 0.07), mat(Color(0.26, 0.34, 0.18)), Vector3(-0.35, 0, 0))
			for x in [-0.46, 0.46]:
				box(n, Vector3(x, 0.24, 0.27), Vector3(0.10, 0.18, 0.04), steel)
			box(n, Vector3(0, 0.24, 0.27), Vector3(0.56, 0.17, 0.02), yellow)
			for i in 3:
				bullet(n, Vector3(-0.15 + i * 0.15, 0.18, 0.29), 0.9, dark)
			for i in 6:
				bullet(n, Vector3(-0.38 + i * 0.15, 0.40, 0.02), 1.5, mat(Color(0.95, 0.72, 0.25), 0.25, 0.4, 0.5))
		"crate_med":
			# аптечный: белый кейс с красным крестом
			box(n, Vector3(0, 0.27, 0), Vector3(0.86, 0.54, 0.46), light)
			box(n, Vector3(0, 0.56, 0), Vector3(0.90, 0.07, 0.50), mat(Color(0.88, 0.92, 0.93)))
			for k in [Vector3(0.36, 0.12, 0.02), Vector3(0.12, 0.36, 0.02)]:
				box(n, Vector3(0, 0.29, 0.24), k, redl)
				box(n, Vector3(0, 0.60, 0.0), Vector3(k.x, 0.02, k.y), redl)
			box(n, Vector3(0, 0.70, -0.16), Vector3(0.30, 0.05, 0.05), steel)
		"crate_eng":
			# инженерный: жёлтый кофр с шестернёй
			box(n, Vector3(0, 0.25, 0), Vector3(0.94, 0.50, 0.50), yellow)
			for x in [-0.36, 0.36]:
				box(n, Vector3(x, 0.26, 0), Vector3(0.12, 0.53, 0.53), dark)
			gear(n, Vector3(0, 0.27, 0.27), 0.17, light, Vector3(PI / 2, 0, 0))
			gear(n, Vector3(-0.12, 0.54, 0.02), 0.17, steel, Vector3.ZERO)
			box(n, Vector3(0.16, 0.56, 0.02), Vector3(0.34, 0.06, 0.09), light, Vector3(0, 0.5, 0))
		"crate_open":
			box(n, Vector3(0, 0.14, 0), Vector3(0.84, 0.28, 0.54), mat(Color(0.30, 0.30, 0.30), 0.0, 0.9))
			box(n, Vector3(0, 0.285, 0), Vector3(0.70, 0.01, 0.42), dark)
			box(n, Vector3(0, 0.36, -0.32), Vector3(0.84, 0.32, 0.05), mat(Color(0.24, 0.24, 0.25), 0.0, 0.9), Vector3(-0.55, 0, 0))
		"gen_off", "gen_on":
			box(n, Vector3(0, 0.12, 0), Vector3(1.25, 0.24, 0.66), dark)
			cyl(n, Vector3(-0.12, 0.52, 0), 0.32, 0.86, yellow, Vector3(0, 0, PI / 2))
			for x in [-0.44, -0.12, 0.20]:
				ring(n, Vector3(x, 0.52, 0), 0.33, 0.035, steel, Vector3(0, 0, PI / 2))
			box(n, Vector3(0.46, 0.55, 0.02), Vector3(0.28, 0.70, 0.58), steel)
			var on := kind == "gen_on"
			box(n, Vector3(0.46, 0.72, 0.32), Vector3(0.20, 0.16, 0.03), green if on else dark)
			ball(n, Vector3(0.46, 0.50, 0.33), 0.05, green if on else redl)
			cyl(n, Vector3(-0.40, 1.0, -0.12), 0.07, 0.36, dark)
			if on:
				var fan := pivot(n, Vector3(-0.60, 0.52, 0))
				fan.name = "fan"
				for i in 3:
					box(fan, Vector3.ZERO, Vector3(0.04, 0.54, 0.08), light, Vector3(PI * i / 3.0, 0, 0))
				ring(n, Vector3(-0.12, 0.52, 0), 0.335, 0.02, cyan, Vector3(0, 0, PI / 2))
		"door", "door_open":
			var open := kind == "door_open"
			for x in [-0.24, 0.24]:
				box(n, Vector3(x, 0.55, 0), Vector3(0.05, 1.1, 0.26), yellow)
			if open:
				box(n, Vector3(0, 1.05, 0), Vector3(0.46, 0.14, 0.24), steel)
				box(n, Vector3(0, 1.05, 0.13), Vector3(0.20, 0.05, 0.02), green)
			else:
				box(n, Vector3(0, 0.52, 0), Vector3(0.46, 1.04, 0.18), steel)
				for i in 4:
					box(n, Vector3(0, 0.16 + i * 0.24, 0.10), Vector3(0.44, 0.09, 0.02), yellow if i % 2 else dark, Vector3(0, 0, 0.35))
				box(n, Vector3(0, 1.0, 0.11), Vector3(0.24, 0.07, 0.02), redl)
		"term", "term_done":
			box(n, Vector3(0, 0.34, 0), Vector3(0.62, 0.68, 0.36), steel)
			box(n, Vector3(0, 0.72, 0.12), Vector3(0.66, 0.07, 0.34), dark, Vector3(0.35, 0, 0))
			box(n, Vector3(0, 1.06, -0.08), Vector3(0.72, 0.56, 0.12), dark)
			box(n, Vector3(0, 1.06, -0.01), Vector3(0.62, 0.45, 0.02), mat(Color(0.05, 0.28, 0.16), 0.6) if kind == "term" else mat(Color(0.05, 0.16, 0.28), 0.6))
			for i in 4:
				box(n, Vector3(-0.08 + (i % 2) * 0.05, 1.20 - i * 0.09, 0.01), Vector3(0.36 - (i % 3) * 0.08, 0.035, 0.01), green if kind == "term" else cyan)
			for i in 5:
				box(n, Vector3(-0.22 + i * 0.11, 0.78, 0.18), Vector3(0.07, 0.03, 0.05), light)
		"med", "med_used":
			box(n, Vector3(0, 0.62, 0), Vector3(0.70, 1.24, 0.40), light)
			box(n, Vector3(0, 0.80, 0.21), Vector3(0.52, 0.52, 0.02), mat(Color(0.10, 0.30, 0.34), 0.5) if kind == "med" else dark)
			var cross := redl if kind == "med" else steel
			box(n, Vector3(0, 0.80, 0.23), Vector3(0.36, 0.11, 0.02), cross)
			box(n, Vector3(0, 0.80, 0.23), Vector3(0.11, 0.36, 0.02), cross)
			box(n, Vector3(0, 0.30, 0.21), Vector3(0.44, 0.20, 0.03), steel)
			box(n, Vector3(0, 1.27, 0), Vector3(0.50, 0.06, 0.24), green if kind == "med" else dark)
		"barrel":
			cyl(n, Vector3(0, 0.42, 0), 0.30, 0.84, mat(Color(0.80, 0.18, 0.10), 0.0, 0.6))
			for y in [0.10, 0.42, 0.74]:
				ring(n, Vector3(0, y, 0), 0.305, 0.03, dark)
			box(n, Vector3(0, 0.58, 0.29), Vector3(0.22, 0.20, 0.03), yellow, Vector3(0, 0, PI / 4))
			cyl(n, Vector3(0.10, 0.87, 0), 0.05, 0.06, steel)
		"egg":
			var skin := mat(Color(0.74, 0.16, 0.24), 0.12, 0.7, 0.0, true)
			ball(n, Vector3(0, 0.04, 0), 0.50, mat(Color(0.34, 0.04, 0.10), 0.0, 0.9, 0.0, true), Vector3(1.0, 0.22, 0.9))
			for q in [[0.0, 0.0, 0.32], [-0.32, 0.12, 0.21], [0.30, 0.10, 0.23], [0.12, 0.30, 0.17]]:
				var e := ball(n, Vector3(q[0], q[2] * 0.95, q[1]), q[2], skin, Vector3(1, 1.25, 1))
				e.set_meta("dyn", true)
				eggs.append(e)
				ball(n, Vector3(q[0] + 0.02, q[2] * 1.2, q[1] + q[2] * 0.72), q[2] * 0.40, mat(Color(1.0, 0.62, 0.25), 1.6))
		"shelf":
			for x in [-0.52, 0.52]:
				box(n, Vector3(x, 0.66, 0), Vector3(0.06, 1.32, 0.34), steel)
			var cols := [Color(0.70, 0.30, 0.18), Color(0.30, 0.52, 0.42), Color(0.78, 0.66, 0.34), Color(0.40, 0.46, 0.60)]
			for y in 3:
				box(n, Vector3(0, 0.14 + y * 0.44, 0), Vector3(1.06, 0.05, 0.36), steel)
				for i in 3:
					var hh := 0.18 + ((i * 7 + y * 5) % 3) * 0.05
					box(n, Vector3(-0.32 + i * 0.31, 0.17 + y * 0.44 + hh * 0.5, 0.02), Vector3(0.24, hh, 0.24), mat(cols[(i + y * 2) % 4]))
		"bed":
			box(n, Vector3(0, 0.26, 0), Vector3(1.24, 0.10, 0.58), steel)
			box(n, Vector3(0.05, 0.37, 0), Vector3(1.10, 0.14, 0.54), mat(Color(0.32, 0.46, 0.44)))
			box(n, Vector3(-0.44, 0.47, 0), Vector3(0.28, 0.10, 0.40), light)
			for x in [-0.58, 0.58]:
				box(n, Vector3(x, 0.32, 0), Vector3(0.06, 0.64, 0.58), dark)
		"table":
			box(n, Vector3(0, 0.58, 0), Vector3(1.14, 0.07, 0.56), light)
			for x in [-0.50, 0.50]:
				box(n, Vector3(x, 0.28, 0), Vector3(0.07, 0.56, 0.46), steel)
			cyl(n, Vector3(-0.32, 0.76, 0.04), 0.09, 0.28, mat(Color(0.35, 1.0, 0.60), 1.0), Vector3.ZERO, 0.04)
			cyl(n, Vector3(-0.06, 0.73, -0.08), 0.07, 0.22, mat(Color(0.75, 0.45, 1.0), 1.0))
			box(n, Vector3(0.32, 0.72, 0), Vector3(0.28, 0.20, 0.24), dark)
			box(n, Vector3(0.32, 0.74, 0.13), Vector3(0.22, 0.13, 0.01), cyan)
		"server":
			box(n, Vector3(0, 0.72, 0), Vector3(0.74, 1.44, 0.44), dark)
			for i in 6:
				box(n, Vector3(0, 0.22 + i * 0.20, 0.23), Vector3(0.62, 0.13, 0.02), steel)
				ball(n, Vector3(0.22, 0.22 + i * 0.20, 0.25), 0.03, green if i % 3 else redl)
				ball(n, Vector3(0.12, 0.22 + i * 0.20, 0.25), 0.03, cyan if i % 2 else green)
		"turret":
			for a in 3:
				var d := Vector3(cos(a * TAU / 3 + 0.5), 0, sin(a * TAU / 3 + 0.5))
				limb(n, Vector3(0, 0.45, 0), d * 0.38 + Vector3(0, 0.04, 0), 0.05, dark)
			cyl(n, Vector3(0, 0.48, 0), 0.16, 0.16, steel)
			ball(n, Vector3(0, 0.66, 0), 0.24, mat(Color(0.36, 0.62, 0.52)), Vector3(1.1, 0.8, 1.0))
			ball(n, Vector3(0, 0.80, 0.06), 0.06, green)
		"barricade":
			for i in 3:
				box(n, Vector3(0, 0.16 + i * 0.22, 0.02), Vector3(0.62, 0.18, 0.12), mat(Color(0.58 - i * 0.05, 0.40, 0.23)), Vector3(0, 0, 0.05 * (i - 1)))
			for x in [-0.22, 0.22]:
				box(n, Vector3(x, 0.38, 0.09), Vector3(0.08, 0.76, 0.06), steel)
				cyl(n, Vector3(x, 0.84, 0.02), 0.05, 0.18, light, Vector3.ZERO, 0.0)
		"station_off", "station_on":
			var on := kind == "station_on"
			box(n, Vector3(0, 0.16, 0), Vector3(1.10, 0.32, 0.80), dark)
			box(n, Vector3(0, 0.52, 0), Vector3(0.80, 0.42, 0.60), steel)
			box(n, Vector3(0, 0.54, 0.31), Vector3(0.40, 0.22, 0.03), green if on else redl)
			cyl(n, Vector3(0, 1.20, -0.05), 0.07, 1.0, light)
			for y in [0.92, 1.24, 1.56]:
				ring(n, Vector3(0, y, -0.05), 0.20 - (y - 0.9) * 0.12, 0.035, yellow)
			ball(n, Vector3(0, 1.80, -0.05), 0.13, mat(Color(0.45, 1.0, 0.75), 3.0) if on else mat(Color(0.35, 0.12, 0.10), 0.3))
			for x in [-0.44, 0.44]:
				cyl(n, Vector3(x, 0.50, 0.10), 0.12, 0.44, mat(Color(0.62, 0.30, 0.18)))
		"lift":
			for x in [-0.52, 0.52]:
				box(n, Vector3(x, 0.82, -0.18), Vector3(0.12, 1.64, 0.46), steel)
				box(n, Vector3(x, 0.82, 0.06), Vector3(0.05, 1.60, 0.04), yellow)
			box(n, Vector3(0, 0.82, -0.40), Vector3(1.0, 1.60, 0.05), mat(Color(0.20, 0.24, 0.27)))
			for i in 5:
				box(n, Vector3(0, 0.22 + i * 0.28, -0.36), Vector3(0.90, 0.03, 0.03), steel)
			box(n, Vector3(0, 1.68, -0.14), Vector3(1.22, 0.22, 0.58), dark)
			box(n, Vector3(0, 0.03, 0.0), Vector3(1.10, 0.06, 0.78), yellow)
			# табло со стрелкой вверх
			cyl(n, Vector3(0, 1.69, 0.17), 0.11, 0.03, mat(Color(1.0, 0.85, 0.35), 2.6), Vector3(PI / 2, 0, 0), 0.11)
			box(n, Vector3(0, 1.66, 0.19), Vector3(0.05, 0.12, 0.03), dark)
			for x in [-0.045, 0.045]:
				box(n, Vector3(x, 1.72, 0.19), Vector3(0.04, 0.11, 0.03), dark, Vector3(0, 0, 0.8 * signf(x)))
			ball(n, Vector3(0.46, 0.86, 0.10), 0.05, green)
		"camp":
			for i in 6:
				var a := TAU * i / 6.0
				ball(n, Vector3(cos(a) * 0.32, 0.06, sin(a) * 0.32), 0.11, steel)
				limb(n, Vector3(cos(a) * 0.26, 0.05, sin(a) * 0.26), Vector3(cos(a) * 0.04, 0.26, sin(a) * 0.04), 0.045, wood)
			for i in 5:
				var fl := cyl(n, Vector3(sin(i * 2.4) * 0.10, 0.32 + (i % 2) * 0.10, cos(i * 2.4) * 0.10), 0.12, 0.40, mat([Color(1.0, 0.42, 0.08), Color(1.0, 0.75, 0.22)][i % 2], 3.0), Vector3.ZERO, 0.0)
				fl.set_meta("dyn", true)
				flames.append(fl)
		"valve_off", "valve_on":
			var on := kind == "valve_on"
			cyl(n, Vector3(0, 0.45, -0.10), 0.17, 0.90, mat(Color(0.30, 0.45, 0.52)))
			for x in [-0.42, 0.42]:
				limb(n, Vector3(0, 0.55, -0.10), Vector3(x, 0.55, -0.10), 0.12, steel)
				cyl(n, Vector3(x, 0.30, -0.10), 0.13, 0.60, steel)
			ring(n, Vector3(0, 0.80, 0.16), 0.36, 0.055, cyan if on else redl, Vector3(PI / 2, 0, 0))
			for i in 3:
				box(n, Vector3(0, 0.80, 0.16), Vector3(0.68, 0.06, 0.05), mat(Color(0.75, 0.25, 0.18)) if not on else steel, Vector3(0, 0, PI * i / 3.0 + (0.5 if on else 0.0)))
			ball(n, Vector3(0, 1.28, -0.10), 0.09, green if on else redl)
		"pod", "pod_open":
			cyl(n, Vector3(0, 0.12, 0), 0.62, 0.24, dark)
			ring(n, Vector3(0, 0.26, 0), 0.58, 0.05, yellow)
			if kind == "pod":
				# Вера в капсуле: рыжие волосы, бирюзовый костюм
				cyl(n, Vector3(0, 0.72, 0.05), 0.20, 0.80, mat(Color(0.20, 0.72, 0.72)), Vector3.ZERO, 0.14)
				ball(n, Vector3(0, 1.28, 0.05), 0.20, mat(Color(1.0, 0.82, 0.68)))
				ball(n, Vector3(0, 1.36, -0.03), 0.23, mat(Color(1.0, 0.42, 0.16)))
				for x in [-0.07, 0.07]:
					ball(n, Vector3(x, 1.29, 0.24), 0.035, dark)
			for i in 6:
				var a := TAU * i / 6.0 + 0.5
				limb(n, Vector3(cos(a) * 0.55, 0.25, sin(a) * 0.55), Vector3(cos(a) * 0.50, 1.55, sin(a) * 0.50), 0.03, cyan if kind == "pod" else steel)
			ring(n, Vector3(0, 1.58, 0), 0.50, 0.05, steel)
			ball(n, Vector3(0, 1.60, 0), 0.48, mat(Color(0.35, 0.62, 0.70), 0.2), Vector3(1, 0.45, 1))
			ball(n, Vector3(0, 1.88, 0), 0.08, cyan if kind == "pod" else green)
		"emitter":
			cyl(n, Vector3(0, 0.55, 0), 0.34, 1.10, mat(Color(0.36, 0.24, 0.20)), Vector3.ZERO, 0.26)
			for y in [0.25, 0.80]:
				ring(n, Vector3(0, y, 0), 0.34, 0.05, mat(Color(0.95, 0.65, 0.25), 0.3, 0.4, 0.5))
			ball(n, Vector3(0.05, 1.32, 0), 0.30, mat(Color(1.0, 0.55, 0.15), 3.0))
			ring(n, Vector3(0.05, 1.32, 0), 0.38, 0.05, mat(Color(0.95, 0.65, 0.25), 0.3, 0.4, 0.5), Vector3(0, 0, PI / 2))
		"lock", "lock_on":
			var on := kind == "lock_on"
			var gold := mat(Color(0.95, 0.65, 0.25), 0.3, 0.4, 0.5)
			cyl(n, Vector3(0, 0.85, 0.25), 0.40, 0.14, mat(Color(0.30, 0.20, 0.18)), Vector3(PI / 2, 0, 0), 0.40)
			ring(n, Vector3(0, 0.85, 0.33), 0.38, 0.06, gold, Vector3(PI / 2, 0, 0))
			ball(n, Vector3(0, 0.85, 0.36), 0.20, mat(Color(1.0, 0.85, 0.35), 3.0) if on else redl)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4
				ball(n, Vector3(cos(a) * 0.38, 0.85 + sin(a) * 0.38, 0.36), 0.07, mat(Color(1.0, 0.85, 0.35), 2.0) if on else dark)
		"altar":
			var st := mat(Color(0.34, 0.26, 0.25), 0.0, 0.9)
			for i in 3:
				cyl(n, Vector3(0, 0.10 + i * 0.18, 0), 0.66 - i * 0.14, 0.20, st)
			ring(n, Vector3(0, 0.58, 0), 0.40, 0.06, mat(Color(1.0, 0.50, 0.15), 1.8))
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4
				limb(n, Vector3(cos(a) * 0.46, 0.50, sin(a) * 0.46), Vector3(cos(a) * 0.36, 1.05, sin(a) * 0.36), 0.07, mat(Color(0.95, 0.65, 0.25), 0.3, 0.4, 0.5))
		"mirror0", "mirror1":
			var gold := mat(Color(0.95, 0.65, 0.25), 0.3, 0.4, 0.5)
			cyl(n, Vector3(0, 0.12, 0), 0.40, 0.24, mat(Color(0.34, 0.26, 0.25)))
			ring(n, Vector3(0, 0.25, 0), 0.34, 0.04, gold)
			var m := pivot(n, Vector3(0, 0.72, 0))
			m.rotation.y = PI / 4 if kind == "mirror0" else -PI / 4
			box(m, Vector3.ZERO, Vector3(0.98, 0.84, 0.09), gold)
			for z in [-0.05, 0.05]:
				box(m, Vector3(0, 0, z), Vector3(0.84, 0.70, 0.02), mat(Color(0.62, 0.90, 1.0), 0.7, 0.1))
				box(m, Vector3(-0.12, 0, z * 1.3), Vector3(0.10, 0.80, 0.01), mat(Color(1, 1, 1), 1.2), Vector3(0, 0, 0.5))
		"shroom":
			var white := mat(Color(0.95, 0.93, 0.90), 0.25, 0.8, 0.0, true)
			cyl(n, Vector3(0, 0.45, 0), 0.20, 0.90, mat(Color(0.80, 0.76, 0.74)), Vector3.ZERO, 0.14)
			ball(n, Vector3(0, 0.98, 0), 0.60, white, Vector3(1, 0.55, 1))
			ring(n, Vector3(0, 0.88, 0), 0.52, 0.07, mat(Color(0.55, 0.50, 0.50)))
			for q in [[-0.25, 1.22, 0.22], [0.22, 1.18, 0.32], [0.05, 1.30, -0.05], [-0.42, 1.06, 0.25], [0.42, 1.10, 0.10]]:
				ball(n, Vector3(q[0], q[1], q[2]), 0.09, mat(Color(1, 1, 1), 1.6))
			for x in [-0.32, 0.36]:
				cyl(n, Vector3(x, 0.14, 0.26), 0.05, 0.28, white)
				ball(n, Vector3(x, 0.30, 0.26), 0.14, white, Vector3(1, 0.6, 1))
		"rod":
			cyl(n, Vector3(0, 0.30, 0), 0.11, 1.10, mat(Color(1.0, 0.50, 0.12), 2.6), Vector3(0, 0, 1.15))
			for x in [-0.46, 0.46]:
				cyl(n, Vector3(x, 0.30 + x * 0.44, 0), 0.17, 0.18, steel, Vector3(0, 0, 1.15))
			ring(n, Vector3(0, 0.30, 0), 0.14, 0.04, dark, Vector3(0, 0, 1.15))
		"heart_ice", "heart_fire":
			var hc := Color(0.55, 0.92, 1.0) if kind == "heart_ice" else Color(1.0, 0.45, 0.12)
			for x in [-0.15, 0.15]:
				ball(n, Vector3(x, 0.66, 0), 0.23, mat(hc, 1.6))
			cyl(n, Vector3(0, 0.36, 0), 0.02, 0.52, mat(hc, 1.6), Vector3.ZERO, 0.34)
			_spikes(n, Vector3(0, 0.56, 0), 0.30, 7, 0.26, mat(hc.lightened(0.5), 2.2), 3)
		"sprout":
			var body := mat(Color(0.72, 0.50, 0.95), 0.3, 0.8, 0.0, true)
			ball(n, Vector3(0, 0.42, 0), 0.34, body, Vector3(1, 1.1, 1))
			for x in [-0.16, 0.16]:
				ball(n, Vector3(x, 0.10, 0.08), 0.12, mat(Color(0.50, 0.32, 0.72)))
				ball(n, Vector3(x * 0.8, 0.50, 0.30), 0.085, mat(Color(1, 1, 1), 0.8))
				ball(n, Vector3(x * 0.8, 0.50, 0.375), 0.045, dark)
				limb(n, Vector3(x * 2.0, 0.40, 0.05), Vector3(x * 2.9, 0.56, 0.12), 0.05, body)
			ball(n, Vector3(0, 0.84, 0), 0.42, mat(Color(0.45, 1.0, 0.70), 0.5), Vector3(1, 0.42, 1))
			for q in [[-0.2, 0.96, 0.18], [0.18, 0.98, 0.14], [0.0, 1.0, -0.1]]:
				ball(n, Vector3(q[0], q[1], q[2]), 0.07, mat(Color(1, 1, 1), 1.4))
		"fwire":
			# щиток с катушкой провода
			box(n, Vector3(0, 0.62, -0.12), Vector3(0.80, 1.20, 0.34), steel)
			box(n, Vector3(0, 0.90, 0.07), Vector3(0.62, 0.46, 0.04), dark)
			for i in 3:
				box(n, Vector3(-0.18 + i * 0.18, 0.92, 0.10), Vector3(0.09, 0.26, 0.04), [yellow, redl, green][i])
			cyl(n, Vector3(0, 0.34, 0.20), 0.30, 0.26, mat(Color(0.92, 0.50, 0.12)), Vector3(PI / 2, 0, 0))
			ring(n, Vector3(0, 0.34, 0.34), 0.30, 0.05, light, Vector3(PI / 2, 0, 0))
			cyl(n, Vector3(0, 0.34, 0.35), 0.09, 0.06, dark, Vector3(PI / 2, 0, 0))
			for x in [-0.28, 0.28]:
				cyl(n, Vector3(x, 1.34, -0.12), 0.05, 0.28, light)
				ball(n, Vector3(x, 1.50, -0.12), 0.09, yellow)
		"flava":
			# чан с лавой и вентиль
			var rust := mat(Color(0.52, 0.28, 0.16), 0.0, 0.9)
			var hot := mat(Color(1.0, 0.42, 0.08), 2.6)
			cyl(n, Vector3(0, 0.62, -0.06), 0.46, 1.10, rust, Vector3.ZERO, 0.52)
			for y in [0.30, 0.92]:
				ring(n, Vector3(0, y, -0.06), 0.50, 0.045, steel)
			cyl(n, Vector3(0, 1.17, -0.06), 0.45, 0.05, hot)
			for q in [[-0.16, 1.21, 0.10, 0.10], [0.18, 1.20, -0.12, 0.13]]:
				ball(n, Vector3(q[0], q[1], q[2]), q[3], mat(Color(1.0, 0.78, 0.25), 3.0), Vector3(1, 0.5, 1))
			box(n, Vector3(0, 0.62, 0.44), Vector3(0.10, 0.52, 0.03), hot)
			ring(n, Vector3(0, 0.56, 0.56), 0.27, 0.05, redl, Vector3(PI / 2, 0, 0))
			for i in 2:
				box(n, Vector3(0, 0.56, 0.56), Vector3(0.52, 0.05, 0.05), light, Vector3(0, 0, PI * i / 2.0 + 0.4))
		"fcool":
			# бак с охлаждением и ручной насос
			var blue := mat(Color(0.20, 0.50, 0.78), 0.0, 0.6)
			cyl(n, Vector3(-0.14, 0.62, -0.08), 0.36, 1.10, blue)
			ball(n, Vector3(-0.14, 1.16, -0.08), 0.36, blue, Vector3(1, 0.45, 1))
			for y in [0.24, 0.98]:
				ring(n, Vector3(-0.14, y, -0.08), 0.37, 0.035, light)
			box(n, Vector3(-0.14, 0.62, 0.28), Vector3(0.14, 0.60, 0.03), cyan)
			cyl(n, Vector3(0.36, 0.34, 0.06), 0.12, 0.68, steel)
			limb(n, Vector3(0.36, 0.74, 0.06), Vector3(0.06, 1.02, 0.30), 0.05, yellow)
			ball(n, Vector3(0.05, 1.03, 0.31), 0.09, redl)
		"cargo":
			# груз с парашютом
			box(n, Vector3(0, 0.40, 0), Vector3(0.96, 0.78, 0.70), mat(Color(0.30, 0.42, 0.26)))
			for x in [-0.32, 0.32]:
				box(n, Vector3(x, 0.40, 0), Vector3(0.10, 0.82, 0.74), yellow)
			box(n, Vector3(0, 0.44, 0.36), Vector3(0.28, 0.22, 0.03), redl)
			ball(n, Vector3(-0.05, 0.92, -0.18), 0.62, mat(Color(0.94, 0.52, 0.16)), Vector3(1.35, 0.20, 0.9))
			for i in 4:
				limb(n, Vector3(-0.7 + i * 0.45, 0.95, -0.1), Vector3(-0.3 + i * 0.2, 0.80, 0.2), 0.014, light)
		"tele_off", "tele_on":
			var on := kind == "tele_on"
			var gl := cyan if on else mat(Color(0.16, 0.28, 0.32))
			cyl(n, Vector3(0, 0.08, 0), 0.78, 0.16, dark)
			ring(n, Vector3(0, 0.18, 0), 0.60, 0.05, gl)
			cyl(n, Vector3(0, 0.17, 0), 0.34, 0.04, gl)
			for i in 3:
				var a := TAU * i / 3.0 + PI / 2
				var d := Vector3(cos(a), 0, sin(a) * 0.9)
				limb(n, d * 0.70 + Vector3(0, 0.1, 0), d * 0.86 + Vector3(0, 0.9, 0), 0.08, steel)
				limb(n, d * 0.86 + Vector3(0, 0.9, 0), d * 0.52 + Vector3(0, 1.6, 0), 0.06, steel)
				ball(n, d * 0.52 + Vector3(0, 1.6, 0), 0.10, gl)
			if on:
				for i in 4:
					ring(n, Vector3(0, 0.45 + i * 0.32, 0), 0.46 - i * 0.07, 0.022, cyan)
		"robot", "robot_on":
			var on := kind == "robot_on"
			var n2 := pivot(n)
			if not on:
				n2.rotation = Vector3(-0.5, 0, 0.35)
				n2.position = Vector3(0, 0.05, 0)
			box(n2, Vector3(0, 0.62, 0), Vector3(0.56, 0.54, 0.42), yellow)
			box(n2, Vector3(0, 0.62, 0.22), Vector3(0.30, 0.22, 0.03), dark)
			box(n2, Vector3(0, 1.06, 0), Vector3(0.44, 0.30, 0.36), light)
			box(n2, Vector3(0, 1.08, 0.19), Vector3(0.32, 0.11, 0.03), green if on else mat(Color(0.3, 0.1, 0.08)))
			cyl(n2, Vector3(0.14, 1.34, 0), 0.015, 0.28, steel)
			ball(n2, Vector3(0.14, 1.48, 0), 0.05, green if on else redl)
			for x in [-1.0, 1.0]:
				cyl(n2, Vector3(0.24 * x, 0.18, 0), 0.18, 0.16, dark, Vector3(0, 0, PI / 2))
				limb(n2, Vector3(0.32 * x, 0.78, 0), Vector3(0.44 * x, 0.46, 0.14), 0.06, steel)
			cyl(n2, Vector3(0.45, 0.48, 0.30), 0.05, 0.36, dark, Vector3(PI / 2, 0, 0))
		"altar_on", "altar_out":
			var stone := mat(Color(0.36, 0.38, 0.44))
			var gl := mat(Color(0.85, 0.45, 1.0), 2.2) if kind == "altar_on" else mat(Color(0.22, 0.20, 0.26))
			cyl(n, Vector3(0, 0.12, 0), 0.70, 0.24, stone)
			cyl(n, Vector3(0, 0.50, 0), 0.34, 0.60, stone, Vector3.ZERO, 0.24)
			cyl(n, Vector3(0, 0.86, 0), 0.32, 0.12, stone, Vector3.ZERO, 0.46)
			ball(n, Vector3(0, 1.14, 0), 0.20, gl)
			for i in 5:
				var a := TAU * i / 5.0 + 0.3
				box(n, Vector3(cos(a) * 0.62, 0.62, sin(a) * 0.55), Vector3(0.13, 0.80 + 0.2 * (i % 2), 0.13), stone, Vector3(0, a, 0.12))
				box(n, Vector3(cos(a) * 0.62, 0.80, sin(a) * 0.55 + 0.07), Vector3(0.05, 0.26, 0.03), gl)
		"siren", "siren_on":
			var on := kind == "siren_on"
			cyl(n, Vector3(0, 0.10, 0), 0.40, 0.20, dark)
			cyl(n, Vector3(0, 0.95, 0), 0.07, 1.6, steel)
			for i in 5:
				box(n, Vector3(0, 0.40 + i * 0.26, 0), Vector3(0.17, 0.11, 0.17), yellow if i % 2 == 0 else dark)
			for x in [-1.0, 1.0]:
				cyl(n, Vector3(0.24 * x, 1.70, 0.04), 0.07, 0.36, mat(Color(0.85, 0.25, 0.16)), Vector3(0, 0, -PI / 2 * x), 0.24)
			ball(n, Vector3(0, 1.98, 0), 0.15, redl if on else mat(Color(0.40, 0.10, 0.08)))
			box(n, Vector3(0, 0.72, 0.14), Vector3(0.28, 0.34, 0.10), steel)
			ball(n, Vector3(0, 0.74, 0.20), 0.07, redl)
		"dig":
			# рыхлая земля и крестик
			ball(n, Vector3(0, 0.0, 0), 0.52, mat(Color(0.36, 0.26, 0.17), 0.0, 1.0), Vector3(1.2, 0.28, 0.9))
			for a in [0.75, -0.75]:
				box(n, Vector3(0, 0.17, 0.06), Vector3(0.60, 0.05, 0.12), mat(Color(0.95, 0.30, 0.20), 0.6), Vector3(0, a, 0))
			limb(n, Vector3(0.42, 0.05, -0.1), Vector3(0.62, 0.85, -0.16), 0.03, wood)
			box(n, Vector3(0.40, 0.10, -0.1), Vector3(0.16, 0.24, 0.04), steel, Vector3(0, 0, -0.25))
		"slot":
			# автомат удачи: окошко с тремя знаками и рычаг
			box(n, Vector3(0, 0.72, 0), Vector3(0.84, 1.42, 0.56), mat(Color(0.72, 0.16, 0.30)))
			box(n, Vector3(0, 1.50, 0), Vector3(0.92, 0.22, 0.62), yellow)
			box(n, Vector3(0, 0.98, 0.27), Vector3(0.70, 0.34, 0.06), dark)
			for i in 3:
				box(n, Vector3(-0.21 + i * 0.21, 0.98, 0.31), Vector3(0.16, 0.24, 0.03), light)
				ball(n, Vector3(-0.21 + i * 0.21, 0.98, 0.34), 0.06, [redl, yellow, green][i])
			box(n, Vector3(0, 0.36, 0.30), Vector3(0.50, 0.16, 0.10), dark)
			limb(n, Vector3(0.44, 0.80, 0), Vector3(0.60, 1.25, 0.05), 0.035, steel)
			ball(n, Vector3(0.60, 1.30, 0.05), 0.09, redl)
			for i in 5:
				ball(n, Vector3(-0.36 + i * 0.18, 1.64, 0.20), 0.05, mat(Color(1.0, 0.9, 0.5), 2.4))
		"lair":
			# логово: кости и черепа вокруг ямы
			cyl(n, Vector3(0, 0.03, 0), 0.92, 0.05, dark)
			var bn := mat(Color(0.86, 0.82, 0.70))
			for i in 7:
				var a := TAU * i / 7.0 + 0.2
				var d := Vector3(cos(a), 0, sin(a) * 0.9)
				limb(n, d * 0.86, d * 0.56 + Vector3(0, 0.80 + 0.2 * (i % 2), 0), 0.055, bn)
			for x in [-0.34, 0.40]:
				ball(n, Vector3(x, 0.16, 0.52), 0.17, bn)
				for e in [-0.06, 0.06]:
					ball(n, Vector3(x + e, 0.19, 0.66), 0.045, dark)
		"pearl":
			ball(n, Vector3(0, 0.34, 0), 0.30, mat(Color(0.80, 1.0, 0.96), 1.3))
			ball(n, Vector3(-0.08, 0.44, 0.16), 0.12, mat(Color(1.0, 1.0, 1.0), 2.2))
			ball(n, Vector3(0, 0.06, 0), 0.34, mat(Color(0.86, 0.62, 0.66)), Vector3(1.1, 0.35, 0.9))
		"spark":
			ball(n, Vector3(0, 0.42, 0), 0.22, mat(Color(0.65, 0.95, 1.0), 2.8))
			for i in 3:
				ring(n, Vector3(0, 0.42, 0), 0.32, 0.03, mat(Color(0.92, 0.72, 0.34)), Vector3(i * 1.05, 0, i * 0.7))
		"jelly":
			var bell_ := mat(Color(0.45, 0.95, 0.95), 1.0)
			var core_ := mat(Color(1.0, 0.95, 0.65), 2.8)
			ball(n, Vector3(0, 1.75, 0), 0.72, bell_, Vector3(1, 0.62, 1))
			ball(n, Vector3(0, 1.72, 0.30), 0.34, core_)
			ring(n, Vector3(0, 1.55, 0), 0.66, 0.08, mat(Color(0.75, 0.55, 1.0), 0.9))
			for i in 9:
				var a := TAU * i / 9.0
				var d := Vector3(cos(a) * 0.52, 0, sin(a) * 0.40)
				limb(n, d + Vector3(0, 1.50, 0), d * 1.15 + Vector3(0.06 * sin(i * 2.0), 0.62 + 0.18 * (i % 3), 0), 0.045, bell_ if i % 2 else core_)
		"key":
			box(n, Vector3(0, 0.35, 0), Vector3(0.46, 0.30, 0.04), cyan, Vector3(-0.3, 0, 0))


func _animate_props() -> void:
	for i in flames.size():
		flames[i].scale = Vector3(1, 0.8 + 0.45 * absf(sin(t * 9.0 + i * 1.7)), 1)
	var fan := props.gen_on.get_node_or_null("fan") as Node3D
	if fan:
		fan.rotation.x = t * 14.0
	for c in eggs:
			c.scale = Vector3(1, 1.25, 1) * (1.0 + 0.05 * sin(t * 4.0 + c.position.x * 9.0))


# ------------------------------------------------------------------ ракета и значки оружия

const ROCKET_W := 210
const ROCKET_H := 340
const FIN_A := 0.30         # разворот килей: ни один не смотрит на камеру ребром
const CAB_W := 124
const CAB_H := 200
const CAB_N := 7           # 0 — рама и механизмы, 1 — платформа, 2..6 — ворота от закрытых до открытых
var cab_vp: SubViewport
const GUN_W := 146
const GUN_H := 52


func _make_guns() -> void:
	guns_vp = _stage(GUN_W * Defs.WEAPONS.size(), GUN_H, 0.0, 78.0)
	guns_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	set_gun_skin(0)


## Значки оружия в HUD показывают выбранный скин
func set_gun_skin(skin: int) -> void:
	if skin == gun_skin:
		return
	gun_skin = skin
	for n in gun_nodes:
		n.queue_free()
	gun_nodes.clear()
	for i in Defs.WEAPONS.size():
		var n := pivot(guns_vp, Vector3((i - (Defs.WEAPONS.size() - 1) * 0.5) * GUN_W / 78.0 - 0.18, 0.02, 0))
		n.rotation.x = PITCH
		_gun(n, i, skin)
		bake(n)
		gun_nodes.append(n)
	guns_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


const TX := 0.4545         # ширина тайла в единицах модели
const TZ := 0.7415         # глубина тайла: камера наклонена, поэтому больше

## Кабина лифта: задняя часть рисуется за игроком, двери и козырёк — перед ним
func _make_cabin() -> void:
	cab_vp = _stage(CAB_W * CAB_N, CAB_H, 1.1)
	cab_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var steel := mat(Color(0.52, 0.56, 0.60), 0.0, 0.45, 0.3)
	var dark := mat(Color(0.10, 0.11, 0.13))
	var yellow := mat(Color(0.95, 0.72, 0.16), 0.0, 0.8)
	var warm := mat(Color(1.0, 0.86, 0.55), 2.4)
	var mesh := mat(Color(0.34, 0.38, 0.41), 0.0, 0.5, 0.3)
	var red := mat(Color(1.0, 0.28, 0.18), 2.4)
	var green := mat(Color(0.4, 1.0, 0.55), 2.5)
	var hw := TX * 1.56              # половина ширины проёма
	var zb := -TZ * 2.0              # задний край площадки
	for k in CAB_N:
		var n := pivot(cab_vp, Vector3((k - (CAB_N - 1) * 0.5) * CAB_W / PPU, 0, 0))
		if k == 0:
			# рама шахты: стойки, крестовины, верхние балки с барабаном и мотором
			for x in [-1.0, 1.0]:
				box(n, Vector3(x * hw, 1.15, zb), Vector3(0.10, 2.30, 0.10), steel)
				for y in [0.75, 1.50]:
					box(n, Vector3(x * hw, y, zb * 0.5), Vector3(0.05, 0.05, TZ * 2.0), mesh)
				limb(n, Vector3(x * hw, 0.05, zb), Vector3(x * hw, 1.50, 0.0), 0.022, mesh)
				limb(n, Vector3(x * hw, 1.50, zb), Vector3(x * hw, 0.05, 0.0), 0.022, mesh)
				box(n, Vector3(x * hw, 2.26, zb * 0.5), Vector3(0.12, 0.12, TZ * 2.0 + 0.1), yellow)
			for i in 9:
				box(n, Vector3(-hw + (i + 0.5) * hw * 2.0 / 9.0, 0.78, zb), Vector3(0.022, 1.50, 0.022), mesh)
			for y in [0.40, 0.95, 1.55]:
				box(n, Vector3(0, y, zb), Vector3(hw * 2.0, 0.05, 0.05), mesh)
			box(n, Vector3(0, 2.26, zb), Vector3(hw * 2.0 + 0.1, 0.12, 0.12), yellow)
			box(n, Vector3(0, 2.30, zb * 0.5), Vector3(hw * 2.0, 0.10, 0.14), steel)
			for x in [-0.38, 0.38]:
				cyl(n, Vector3(x, 2.42, zb * 0.5), 0.17, 0.09, dark, Vector3(0, 0, PI / 2))
				ring(n, Vector3(x, 2.42, zb * 0.5), 0.15, 0.03, steel, Vector3(0, 0, PI / 2))
			# слева лебёдка с мотором, справа пульт
			box(n, Vector3(-TX * 2.02, 0.20, -TZ * 0.55), Vector3(0.36, 0.40, 0.95), dark)
			cyl(n, Vector3(-TX * 2.02, 0.56, -TZ * 0.55), 0.23, 0.70, mat(Color(0.62, 0.36, 0.20)), Vector3(PI / 2, 0, 0))
			for z in [-0.36, 0.36]:
				cyl(n, Vector3(-TX * 2.02, 0.56, -TZ * 0.55 + z), 0.30, 0.05, yellow, Vector3(PI / 2, 0, 0))
			box(n, Vector3(-TX * 2.02, 0.42, -TZ * 1.55), Vector3(0.38, 0.84, 0.50), mat(Color(0.30, 0.44, 0.40)))
			ball(n, Vector3(-TX * 2.02, 0.95, -TZ * 1.55), 0.07, red)
			box(n, Vector3(TX * 2.02, 0.45, -TZ * 0.55), Vector3(0.36, 0.90, 0.34), steel)
			box(n, Vector3(TX * 2.02, 0.94, -TZ * 0.50), Vector3(0.40, 0.06, 0.40), dark, Vector3(0.5, 0, 0))
			for i in 3:
				ball(n, Vector3(TX * 2.02 - 0.10 + i * 0.10, 0.99, -TZ * 0.44), 0.035, [green, red, warm][i])
			cyl(n, Vector3(TX * 2.02, 0.62, -TZ * 1.55), 0.18, 1.20, mat(Color(0.75, 0.30, 0.16)))
			ring(n, Vector3(TX * 2.02, 0.90, -TZ * 1.55), 0.185, 0.025, light_())
		elif k == 1:
			# платформа: рифлёный настил, жёлтая кромка, перила сзади, проушины для тросов
			box(n, Vector3(0, 0.05, zb * 0.5), Vector3(hw * 2.0 - 0.08, 0.10, TZ * 2.0 - 0.06), steel)
			for i in 7:
				box(n, Vector3(0, 0.105, zb + 0.14 + i * 0.205), Vector3(hw * 2.0 - 0.30, 0.012, 0.05), dark)
			for i in 8:
				box(n, Vector3(-hw + 0.10 + i * (hw * 2.0 - 0.2) / 7.0, 0.108, -0.09), Vector3(0.10, 0.014, 0.12), yellow if i % 2 == 0 else dark)
			box(n, Vector3(0, 0.60, zb + 0.08), Vector3(hw * 2.0 - 0.14, 0.05, 0.05), yellow)
			for i in 5:
				box(n, Vector3(-hw + 0.10 + i * (hw * 2.0 - 0.2) / 4.0, 0.34, zb + 0.08), Vector3(0.035, 0.52, 0.035), yellow)
			for x in [-1.0, 1.0]:
				cyl(n, Vector3(x * (hw - 0.10), 0.22, zb * 0.5), 0.045, 0.26, dark)
		else:
			# ворота: решётчатые створки разъезжаются, над ними балка с табло
			var gap := (k - 2) / 4.0
			for x in [-1.0, 1.0]:
				box(n, Vector3(x * hw, 1.15, 0.0), Vector3(0.11, 2.30, 0.11), steel)
				for i in 4:
					box(n, Vector3(x * hw, 0.25 + i * 0.5, 0.06), Vector3(0.12, 0.12, 0.02), yellow)
				var w := hw * (1.0 - gap * 0.86)
				var bars := 5
				for i in bars:
					box(n, Vector3(x * (hw - 0.04 - (w - 0.06) * i / (bars - 1)), 0.33, 0.0), Vector3(0.026, 0.58, 0.026), yellow)
				for y in [0.06, 0.62]:
					box(n, Vector3(x * (hw - w * 0.5), y, 0.0), Vector3(w, 0.05, 0.05), yellow)
				for i in 2:
					var xa: float = x * (hw - w * 0.5 * i)
					var xb: float = x * (hw - w * 0.5 * (i + 1))
					limb(n, Vector3(xa, 0.08, 0.01), Vector3(xb, 0.60, 0.01), 0.012, mesh)
					limb(n, Vector3(xa, 0.60, 0.01), Vector3(xb, 0.08, 0.01), 0.012, mesh)
			box(n, Vector3(0, 2.26, 0.0), Vector3(hw * 2.0 + 0.2, 0.17, 0.14), yellow)
			box(n, Vector3(0, 2.26, 0.08), Vector3(0.56, 0.20, 0.04), dark)
			for q in [[-0.13, 1.0], [0.13, -1.0]]:
				box(n, Vector3(q[0], 2.26 + 0.015 * q[1], 0.11), Vector3(0.035, 0.12, 0.02), warm)
				for x in [-0.03, 0.03]:
					box(n, Vector3(q[0] + x, 2.26 - 0.035 * q[1], 0.11), Vector3(0.03, 0.09, 0.02), warm, Vector3(0, 0, -0.8 * signf(x) * q[1]))
			for x in [-1.0, 1.0]:
				ball(n, Vector3(x * hw, 2.42, 0.0), 0.07, green if gap > 0.9 else red)
		bake(n)


static func light_() -> Material:
	return mat(Color(0.88, 0.90, 0.90), 0.0, 0.6)


static func cab_foot() -> float:
	return CAB_H * 0.5 + foot(1.1)


const ITEM_W := 44
var items_vp: SubViewport


## Модели всех предметов, порядок как в Defs.ITEM_NAMES
func _make_items() -> void:
	var cnt := Defs.ITEM_NAMES.size()
	items_vp = _stage(ITEM_W * cnt, ITEM_W, 0.36, 40.0)
	items_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var steel := mat(Color(0.62, 0.67, 0.70), 0.0, 0.4, 0.4)
	var dark := mat(Color(0.13, 0.14, 0.16))
	var light := mat(Color(0.88, 0.90, 0.90), 0.0, 0.6)
	var brass := mat(Color(0.98, 0.74, 0.26), 0.2, 0.35, 0.5)
	for k in cnt:
		var n := pivot(items_vp, Vector3((k - (cnt - 1) * 0.5) * ITEM_W / 40.0, 0, 0))
		match k:
			0:
				# патроны: зелёная коробка, из неё торчат пули
				box(n, Vector3(0, 0.18, 0), Vector3(0.62, 0.36, 0.34), mat(Color(0.36, 0.52, 0.26)))
				box(n, Vector3(0, 0.18, 0.18), Vector3(0.40, 0.14, 0.02), mat(Color(0.95, 0.85, 0.45)))
				for i in 4:
					bullet(n, Vector3(-0.21 + i * 0.14, 0.34, 0.0), 2.0, brass)
			1:
				# дробь: три толстых красных патрона
				for i in 3:
					var x := -0.24 + i * 0.24
					var z := 0.10 if i == 1 else -0.04
					cyl(n, Vector3(x, 0.08, z), 0.115, 0.16, brass)
					cyl(n, Vector3(x, 0.34, z), 0.105, 0.36, mat(Color(0.90, 0.18, 0.14), 0.1))
			2:
				# горючее для огнемёта: красная канистра
				box(n, Vector3(0, 0.32, 0), Vector3(0.52, 0.60, 0.24), mat(Color(0.88, 0.22, 0.10), 0.05))
				box(n, Vector3(-0.06, 0.68, 0), Vector3(0.28, 0.06, 0.08), dark)
				cyl(n, Vector3(0.18, 0.68, 0), 0.06, 0.14, brass)
				for a in [0.7, -0.7]:
					box(n, Vector3(0, 0.32, 0.13), Vector3(0.52, 0.06, 0.02), light, Vector3(0, 0, a))
			3:
				# энергоячейки: светящиеся голубые стержни в обойме
				for i in 3:
					cyl(n, Vector3(-0.22 + i * 0.22, 0.32, 0), 0.085, 0.46, mat(Color(0.30, 0.92, 1.0), 1.6))
					cyl(n, Vector3(-0.22 + i * 0.22, 0.58, 0), 0.09, 0.08, steel)
				box(n, Vector3(0, 0.10, 0), Vector3(0.72, 0.18, 0.26), dark)
			4:
				# еда: консерва и яблоко
				cyl(n, Vector3(-0.14, 0.26, 0), 0.21, 0.50, mat(Color(0.86, 0.28, 0.24)))
				cyl(n, Vector3(-0.14, 0.27, 0), 0.215, 0.20, mat(Color(0.98, 0.90, 0.70)))
				ring(n, Vector3(-0.14, 0.51, 0), 0.20, 0.02, steel)
				ball(n, Vector3(0.26, 0.17, 0.12), 0.18, mat(Color(0.45, 0.85, 0.25), 0.1))
				cyl(n, Vector3(0.27, 0.37, 0.12), 0.015, 0.10, dark)
			5:
				# кислород: голубой баллон с вентилем
				cyl(n, Vector3(0, 0.30, 0), 0.19, 0.50, mat(Color(0.35, 0.68, 1.0), 0.15))
				ball(n, Vector3(0, 0.55, 0), 0.19, mat(Color(0.35, 0.68, 1.0), 0.15))
				cyl(n, Vector3(0, 0.30, 0), 0.195, 0.12, light)
				cyl(n, Vector3(0, 0.76, 0), 0.05, 0.12, steel)
				box(n, Vector3(0, 0.83, 0), Vector3(0.26, 0.05, 0.06), mat(Color(0.95, 0.75, 0.2)))
			6:
				# батарея: зелёно-чёрный элемент с молнией
				box(n, Vector3(0, 0.30, 0), Vector3(0.44, 0.58, 0.30), dark)
				box(n, Vector3(0, 0.50, 0), Vector3(0.46, 0.20, 0.32), mat(Color(0.60, 0.95, 0.25), 0.4))
				box(n, Vector3(0, 0.63, 0), Vector3(0.18, 0.09, 0.14), steel)
				box(n, Vector3(0.03, 0.31, 0.16), Vector3(0.07, 0.20, 0.02), mat(Color(1.0, 0.95, 0.3), 2.0), Vector3(0, 0, -0.45))
				box(n, Vector3(-0.03, 0.18, 0.16), Vector3(0.07, 0.20, 0.02), mat(Color(1.0, 0.95, 0.3), 2.0), Vector3(0, 0, -0.45))
			7:
				# лом: шестерня, труба и пластина
				gear(n, Vector3(-0.10, 0.28, 0.02), 0.27, steel, Vector3(1.1, 0, 0.2))
				cyl(n, Vector3(0.18, 0.14, 0.10), 0.055, 0.56, mat(Color(0.66, 0.40, 0.24), 0.0, 0.7), Vector3(0.3, 0, 1.2))
				box(n, Vector3(0.20, 0.32, -0.12), Vector3(0.30, 0.05, 0.26), mat(Color(0.45, 0.50, 0.54)), Vector3(0.5, 0.4, 0.3))
			8:
				# аптечка: белый чемоданчик с крестом
				box(n, Vector3(0, 0.27, 0), Vector3(0.72, 0.48, 0.26), light)
				box(n, Vector3(0, 0.56, 0), Vector3(0.24, 0.06, 0.08), dark)
				box(n, Vector3(0, 0.27, 0.14), Vector3(0.34, 0.11, 0.02), mat(Color(1.0, 0.16, 0.14), 1.0))
				box(n, Vector3(0, 0.27, 0.14), Vector3(0.11, 0.34, 0.02), mat(Color(1.0, 0.16, 0.14), 1.0))
			19, 20, 21, 22, 23, 24, 25, 26:
				var gn := pivot(n, Vector3([-0.22, -0.16, -0.22, -0.28, -0.26, -0.18, -0.10, -0.24][k - 19], 0.34, 0))
				gn.rotation = Vector3(0.35, 0, 0.22)
				gn.scale = Vector3.ONE * [0.86, 0.78, 0.76, 0.52, 0.60, 0.74, 0.84, 0.64][k - 19]
				_gun(gn, k - 13)
			27, 28, 29, 30, 31, 32:
				# модуль: плата в рамке со своим светящимся знаком
				var mc: Color = Defs.ITEM_COL[k]
				var c := pivot(n, Vector3(0, 0.36, 0))
				c.rotation = Vector3(-0.30, 0.30, 0)
				box(c, Vector3.ZERO, Vector3(0.66, 0.60, 0.12), dark)
				box(c, Vector3(0, 0, 0.03), Vector3(0.54, 0.48, 0.12), mat(mc.darkened(0.65)))
				for x in [-0.36, 0.36]:
					for y in [-0.16, 0.0, 0.16]:
						box(c, Vector3(x, y, 0), Vector3(0.08, 0.06, 0.06), brass)
				var gl := mat(mc, 2.0)
				match k - 27:
					0:
						cyl(c, Vector3(0, 0.0, 0.12), 0.13, 0.34, gl, Vector3.ZERO, 0.0)
						ball(c, Vector3(0, -0.12, 0.12), 0.13, gl)
					1:
						for a in 3:
							box(c, Vector3(0, 0, 0.11), Vector3(0.40, 0.055, 0.03), gl, Vector3(0, 0, a * PI / 3))
					2:
						for x in [-0.10, 0.10]:
							cyl(c, Vector3(x, -0.02, 0.12), 0.06, 0.30, gl, Vector3(PI, 0, 0), 0.0)
						box(c, Vector3(0, 0.13, 0.11), Vector3(0.34, 0.06, 0.03), gl)
					3:
						for x in [-0.14, 0.0, 0.14]:
							box(c, Vector3(x, 0, 0.11), Vector3(0.08, 0.30, 0.03), gl)
					4:
						for x in [-0.10, 0.06]:
							box(c, Vector3(x, 0.07, 0.11), Vector3(0.20, 0.06, 0.03), gl, Vector3(0, 0, -0.8))
							box(c, Vector3(x, -0.07, 0.11), Vector3(0.20, 0.06, 0.03), gl, Vector3(0, 0, 0.8))
					5:
						ring(c, Vector3(0, 0, 0.11), 0.15, 0.025, gl, Vector3(PI / 2, 0, 0))
						ball(c, Vector3(0, 0, 0.11), 0.05, gl)
			33:
				# ядро босса: пульсирующий кристалл в когтях
				ball(n, Vector3(0, 0.40, 0), 0.22, mat(Defs.ITEM_COL[33], 2.4))
				_spikes(n, Vector3(0, 0.40, 0), 0.20, 12, 0.20, mat(Color(1.0, 0.75, 0.95), 1.4), 61, -1.0)
				for i in 4:
					var a := TAU * i / 4.0 + 0.4
					limb(n, Vector3(cos(a) * 0.12, 0.04, sin(a) * 0.12), Vector3(cos(a) * 0.32, 0.22, sin(a) * 0.32), 0.045, dark)
					limb(n, Vector3(cos(a) * 0.32, 0.22, sin(a) * 0.32), Vector3(cos(a) * 0.26, 0.48, sin(a) * 0.26), 0.035, dark)
			9, 10, 11, 12, 13, 17:
				var gn := pivot(n, Vector3(-0.17, 0.34, 0))
				gn.rotation = Vector3(0.35, 0, 0.22)
				gn.scale = Vector3.ONE * [0.72, 0.72, 0.72, 0.70, 0.62][k - 9] if k != 17 else Vector3.ONE * 0.95
				_gun(gn, 0 if k == 17 else k - 8)
			14:
				# ключ-карта
				var c := pivot(n, Vector3(0, 0.36, 0))
				c.rotation = Vector3(-0.35, 0.35, 0.12)
				box(c, Vector3.ZERO, Vector3(0.70, 0.46, 0.04), mat(Color(0.20, 0.85, 0.80), 0.5))
				box(c, Vector3(0, 0.12, 0.03), Vector3(0.70, 0.09, 0.01), dark)
				box(c, Vector3(-0.20, -0.09, 0.03), Vector3(0.16, 0.13, 0.01), brass)
			15:
				# деталь ракеты: сопло двигателя
				cyl(n, Vector3(0, 0.26, 0), 0.38, 0.46, steel, Vector3.ZERO, 0.16)
				ring(n, Vector3(0, 0.05, 0), 0.38, 0.035, brass)
				ring(n, Vector3(0, 0.28, 0), 0.28, 0.025, brass)
				cyl(n, Vector3(0, 0.58, 0), 0.20, 0.20, mat(Color(0.85, 0.22, 0.15)))
				for x in [-0.16, 0.16]:
					limb(n, Vector3(x, 0.62, 0.08), Vector3(x * 1.7, 0.30, 0.18), 0.03, brass)
			16:
				# ракетное топливо: оранжевая бочка со светящимся окном
				cyl(n, Vector3(0, 0.36, 0), 0.27, 0.70, mat(Color(1.0, 0.50, 0.12), 0.1))
				for y in [0.06, 0.36, 0.68]:
					ring(n, Vector3(0, y, 0), 0.275, 0.03, dark)
				box(n, Vector3(0, 0.52, 0.27), Vector3(0.14, 0.16, 0.03), mat(Color(1.0, 0.92, 0.45), 2.5))
				box(n, Vector3(0, 0.21, 0.27), Vector3(0.24, 0.12, 0.02), light)
			18:
				# стимулятор: шприц
				var c := pivot(n, Vector3(0, 0.34, 0))
				c.rotation = Vector3(0, 0, -0.75)
				cyl(c, Vector3.ZERO, 0.10, 0.44, mat(Color(1.0, 0.35, 0.90), 1.2))
				cyl(c, Vector3(0, 0.30, 0), 0.04, 0.18, light)
				cyl(c, Vector3(0, 0.40, 0), 0.12, 0.04, light)
				cyl(c, Vector3(0, -0.25, 0), 0.11, 0.06, steel)
				cyl(c, Vector3(0, -0.38, 0), 0.015, 0.24, steel)
		bake(n)


## Ракета собирается по мере постройки: готовые ступени стоят, следующая светится голограммой,
## рядом башня обслуживания с кранами. livery — ливрея из настроек внешности.
func rocket_tex(progress: float, stage: int, livery := 0) -> Texture2D:
	if rocket_vp == null:
		rocket_vp = _stage(ROCKET_W, ROCKET_H, 3.7)
	if rocket_liv != livery:
		rocket_liv = livery
		if not rocket.is_empty():
			rocket.root.queue_free()
			rocket.tower.queue_free()
		_build_rocket(Defs.LOOK.rocket[livery])
	rocket_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var shown := 0 if stage == 0 else (clampi(int(progress * 5.0), 0, 5) if stage == 1 else 5)
	for i in 5:
		rocket.parts[i].visible = i < shown
		# недостроенное видно целиком: текущая ступень мерцает ярче, остальные — бледный силуэт
		rocket.holo[i].visible = stage <= 1 and i >= shown
		rocket.hmat[i].albedo_color = Color(0.30, 0.82, 0.95, 0.46 + 0.14 * sin(t * 4.0) if i == shown and stage == 1 else 0.26)
	rocket.tower.visible = stage <= 3
	# мостики отъезжают перед стартом
	for i in rocket.arms.size():
		rocket.arms[i].rotation.y = 1.25 if stage >= 3 else 0.0
	rocket.fire.visible = stage >= 3
	for i in rocket.fire.get_child_count():
		rocket.fire.get_child(i).scale = Vector3(1, (0.45 if stage == 3 else 1.35) + 0.5 * absf(sin(t * 17.0 + i)), 1)
	# сварка на текущей ступени
	var weld: Node3D = rocket.weld
	weld.visible = stage == 1 and fmod(t, 1.7) < 0.9 and sin(t * 43.0) > -0.2
	var wa := floorf(t / 1.7) * 2.3
	weld.position = Vector3(cos(wa) * 0.80, [0.9, 2.0, 3.4, 4.6, 5.8, 5.8][shown] + 0.3 * sin(wa * 3.0), absf(sin(wa)) * 0.80)
	return rocket_vp.get_texture()


func _build_rocket(q: Dictionary) -> void:
	var root := pivot(rocket_vp)
	var hull := mat(q.a, 0.0, 0.45, 0.15)
	var hull_d := mat((q.a as Color).darkened(0.22), 0.0, 0.5, 0.15)
	var red := mat(q.b, 0.05, 0.5, 0.1)
	var steel := mat(Color(0.42, 0.46, 0.50), 0.0, 0.4, 0.5)
	var dark := mat(Color(0.10, 0.11, 0.13), 0.0, 0.7)
	var yellow := mat(Color(0.92, 0.70, 0.16), 0.0, 0.8)
	var glass := mat(Color(0.35, 0.85, 1.0), 1.5, 0.2)
	var parts: Array = []
	for i in 5:
		parts.append(pivot(root))
	# 1. двигатели: юбка, центральное сопло, четыре малых и рулевые камеры
	var e: Node3D = parts[0]
	cyl(e, Vector3(0, 1.02, 0), 0.86, 0.50, dark, Vector3.ZERO, 0.80)
	cyl(e, Vector3(0, 0.55, 0), 0.44, 0.62, steel, Vector3.ZERO, 0.18)
	ring(e, Vector3(0, 0.26, 0), 0.44, 0.04, dark)
	for i in 4:
		var a := TAU * i / 4.0 + FIN_A + PI / 4
		var d := Vector3(cos(a), 0, sin(a))
		cyl(e, d * 0.56 + Vector3(0, 0.62, 0), 0.20, 0.42, steel, Vector3.ZERO, 0.10)
	# стабилизаторы: четыре широких стреловидных киля, на концах опоры
	for i in 4:
		var a := TAU * i / 4.0 + FIN_A
		var d := Vector3(cos(a), 0, sin(a))
		fin(e, [Vector2(0.70, 2.75), Vector2(1.10, 2.05), Vector2(1.95, 0.85), Vector2(2.02, 0.16), Vector2(1.72, 0.16), Vector2(0.70, 0.86)], 0.11, a, red)
		# светлая законцовка и передняя кромка
		fin(e, [Vector2(1.70, 1.20), Vector2(1.95, 0.85), Vector2(2.02, 0.16), Vector2(1.72, 0.16), Vector2(1.62, 0.40)], 0.14, a, hull)
		limb(e, d * 0.78 + Vector3(0, 2.70, 0), d * 1.12 + Vector3(0, 2.06, 0), 0.055, steel)
		limb(e, d * 1.12 + Vector3(0, 2.06, 0), d * 1.97 + Vector3(0, 0.86, 0), 0.055, steel)
		# руль на задней кромке
		fin(e, [Vector2(1.00, 0.70), Vector2(1.64, 0.28), Vector2(1.60, 0.10), Vector2(0.98, 0.46)], 0.07, a, dark)
		cyl(e, d * 1.88 + Vector3(0, 0.05, 0), 0.20, 0.08, dark)
	# 2. нижняя ступень: бак с поясами и шпангоутами
	var b: Node3D = parts[1]
	cyl(b, Vector3(0, 2.02, 0), 0.84, 1.62, hull, Vector3.ZERO, 0.82)
	for y in [1.28, 2.02, 2.76]:
		ring(b, Vector3(0, y, 0), 0.83, 0.035, hull_d)
	cyl(b, Vector3(0, 1.62, 0), 0.848, 0.26, red, Vector3.ZERO, 0.842)
	for i in 12:
		var a := TAU * i / 12.0
		box(b, Vector3(cos(a) * 0.83, 2.38, sin(a) * 0.83), Vector3(0.015, 0.62, 0.02), hull_d, Vector3(0, -a, 0))
	for a in [FIN_A + PI / 4, FIN_A + PI * 0.75]:
		# кабельные короба по бортам
		box(b, Vector3(cos(a) * 0.86, 2.02, sin(a) * 0.86), Vector3(0.10, 1.50, 0.16), hull_d, Vector3(0, -a, 0))
	# 3. корпус: кабина с иллюминаторами, люк, поручни
	var h: Node3D = parts[2]
	cyl(h, Vector3(0, 3.55, 0), 0.80, 1.50, hull, Vector3.ZERO, 0.76)
	cyl(h, Vector3(0, 2.86, 0), 0.815, 0.12, dark)
	cyl(h, Vector3(0, 4.12, 0), 0.785, 0.20, red)
	for i in 3:
		var a := PI / 2 + (i - 1) * 0.72
		var p := Vector3(cos(a) * 0.76, 3.72, sin(a) * 0.76)
		cyl(h, p, 0.21, 0.09, steel, Vector3(PI / 2, 0, 0) if i == 1 else Vector3(PI / 2, 0, (i - 1) * 0.72))
		ball(h, p + Vector3(cos(a), 0, sin(a)) * 0.03, 0.155, glass)
	box(h, Vector3(0, 3.14, 0.79), Vector3(0.40, 0.46, 0.05), hull_d)
	box(h, Vector3(0, 3.14, 0.82), Vector3(0.30, 0.36, 0.03), steel)
	ball(h, Vector3(0.10, 3.14, 0.85), 0.035, mat(Color(0.4, 1.0, 0.5), 2.5))
	for i in 6:
		box(h, Vector3(0, 1.10 + i * 0.32, 0.83), Vector3(0.26, 0.035, 0.05), steel)
	# 4. приборный отсек: маневровые двигатели, антенны, бортовые огни
	var g: Node3D = parts[3]
	cyl(g, Vector3(0, 4.58, 0), 0.76, 0.62, hull, Vector3.ZERO, 0.66)
	cyl(g, Vector3(0, 4.34, 0), 0.79, 0.10, dark)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		ball(g, Vector3(cos(a) * 0.74, 4.62, sin(a) * 0.74), 0.055, mat(Color(0.5, 1.0, 0.7) if i % 2 else Color(1.0, 0.75, 0.3), 2.5))
	for i in 4:
		# малые балансиры наверху и маневровые двигатели между ними
		var a := TAU * i / 4.0 + FIN_A
		fin(g, [Vector2(0.62, 4.86), Vector2(0.86, 4.66), Vector2(1.18, 4.36), Vector2(1.18, 4.24), Vector2(0.66, 4.30)], 0.07, a, red)
		var d := Vector3(cos(a + PI / 4), 0, sin(a + PI / 4))
		cyl(g, d * 0.80 + Vector3(0, 4.44, 0), 0.07, 0.14, dark, Vector3(0, 0, 0), 0.04)
	# 5. острый нос: плавное сужение в иглу
	var o: Node3D = parts[4]
	var n := 11
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var r0 := 0.665 * (1.0 - pow(u0, 1.75))
		var r1 := 0.665 * (1.0 - pow(u1, 1.75))
		cyl(o, Vector3(0, 4.88 + (u0 + u1) * 0.5 * 2.35, 0), r0, 2.35 / n + 0.01, red if i == 0 or i >= 7 else hull, Vector3.ZERO, maxf(0.012, r1))
	ring(o, Vector3(0, 5.12, 0), 0.655, 0.03, steel)
	cyl(o, Vector3(0, 7.42, 0), 0.035, 0.62, steel, Vector3.ZERO, 0.004)
	ball(o, Vector3(0, 7.16, 0), 0.05, mat(Color(1.0, 0.35, 0.2), 3.0))
	for p in parts:
		bake(p)
	# голограмма ступени, которую сейчас собирают
	var holo: Array = []
	var hmat: Array = []
	for p in parts:
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.append(hm)
		var c: Node3D = p.duplicate()
		root.add_child(c)
		for m in c.get_children():
			m.material_override = hm
		holo.append(c)
	var fire := pivot(root)
	for i in 9:
		var d := Vector3(cos(i * 0.785) * 0.52, 0, sin(i * 0.785) * 0.52) if i > 0 else Vector3.ZERO
		var f := cyl(fire, d + Vector3(0, -0.45, 0), 0.0, 1.9, mat([Color(1.0, 0.85, 0.40), Color(1.0, 0.45, 0.10), Color(0.6, 0.85, 1.0)][i % 3], 4.0), Vector3.ZERO, 0.30 if i == 0 else 0.17)
		f.set_meta("dyn", true)
	var weld := pivot(root)
	ball(weld, Vector3.ZERO, 0.13, mat(Color(0.85, 0.97, 1.0), 6.0))
	for i in 6:
		cyl(weld, Vector3(cos(i * 1.05), sin(i * 1.05), 0.2) * 0.20, 0.0, 0.34, mat(Color(1.0, 0.80, 0.35), 4.0), Vector3(0, 0, i * 1.05 - PI / 2), 0.03)
	# башня обслуживания: решётчатая мачта, площадки, поворотные мостики, прожекторы
	var tower := pivot(rocket_vp)
	var tx := -2.15
	for x in [-0.32, 0.32]:
		for z in [-0.32, 0.32]:
			box(tower, Vector3(tx + x, 3.05, z - 0.4), Vector3(0.08, 6.1, 0.08), yellow)
	for i in 8:
		var y := 0.45 + i * 0.76
		for z in [-0.72, -0.08]:
			box(tower, Vector3(tx, y, z), Vector3(0.70, 0.05, 0.05), steel)
			box(tower, Vector3(tx, y + 0.38, z), Vector3(0.04, 0.98, 0.04), steel, Vector3(0, 0, 0.70 if i % 2 else -0.70))
		if i % 2 == 1:
			box(tower, Vector3(tx, y, -0.4), Vector3(0.86, 0.06, 0.86), hull_d)
	box(tower, Vector3(tx + 0.55, 6.12, -0.4), Vector3(2.1, 0.14, 0.20), yellow)
	box(tower, Vector3(tx + 1.35, 5.72, -0.4), Vector3(0.03, 0.75, 0.03), dark)
	for y in [2.0, 6.25]:
		ball(tower, Vector3(tx - 0.30, y, -0.02), 0.10, mat(Color(1.0, 0.92, 0.65), 3.0))
	ball(tower, Vector3(tx, 6.40, -0.4), 0.09, mat(Color(1.0, 0.25, 0.15), 3.0))
	var arms: Array = []
	for y in [2.35, 3.90]:
		var a := pivot(tower, Vector3(tx + 0.32, y, -0.35))
		box(a, Vector3(0.52, 0, 0), Vector3(1.05, 0.07, 0.34), steel)
		for z in [-0.16, 0.16]:
			box(a, Vector3(0.52, 0.20, z), Vector3(1.05, 0.03, 0.03), yellow)
			for k in 4:
				box(a, Vector3(0.08 + k * 0.30, 0.10, z), Vector3(0.03, 0.20, 0.03), yellow)
		arms.append(a)
	# заправочный шланг и баки у подножия
	limb(tower, Vector3(tx + 0.3, 1.0, 0.1), Vector3(-1.15, 0.95, 0.25), 0.06, dark)
	for i in 2:
		cyl(tower, Vector3(1.75 + i * 0.52, 0.42, -0.3 + i * 0.35), 0.24, 0.80, mat(Color(0.86, 0.44, 0.16), 0.0, 0.7))
		ring(tower, Vector3(1.75 + i * 0.52, 0.62, -0.3 + i * 0.35), 0.245, 0.025, dark)
	bake(tower)
	rocket = {"root": root, "parts": parts, "holo": holo, "hmat": hmat, "tower": tower, "arms": arms, "fire": fire, "weld": weld}


static func rocket_foot() -> float:
	return ROCKET_H * 0.5 + foot(3.7)


# ------------------------------------------------------------------ большие постройки заданий

func big_region(p: String) -> Rect2:
	return Rect2(BIGS.find(p) * BIG_W, 0, BIG_W, BIG_H)


static func big_foot() -> float:
	return BIG_H * 0.5 + foot(2.7, PPA)


func _make_big() -> void:
	big_vp = _stage(BIG_W * BIGS.size(), BIG_H, 2.7, PPA)
	for i in BIGS.size():
		var n := pivot(big_vp, Vector3((i - (BIGS.size() - 1) * 0.5) * BIG_W / PPA, 0, 0))
		_big(n, BIGS[i])
		bake(n)


func _big(n: Node3D, kind: String) -> void:
	var steel := mat(Color(0.46, 0.51, 0.56), 0.0, 0.6, 0.2)
	var dark := mat(Color(0.13, 0.15, 0.18), 0.0, 0.8)
	var light := mat(Color(0.78, 0.82, 0.84), 0.0, 0.6)
	var orange := mat(Color(0.92, 0.36, 0.14), 0.0, 0.8)
	var green := mat(Color(0.35, 1.0, 0.55), 2.4)
	var redl := mat(Color(1.0, 0.25, 0.18), 2.2)
	match kind:
		"tower_off", "tower_on":
			var on := kind == "tower_on"
			var h := 5.4
			for i in 3:
				var a := TAU * i / 3.0 + PI / 6
				var d := Vector3(cos(a), 0, sin(a))
				limb(n, d * 0.85, d * 0.10 + Vector3(0, h, 0), 0.055, orange if i else light)
				cyl(n, d * 0.85 + Vector3(0, 0.08, 0), 0.18, 0.16, dark)
			# раскосы фермы: красные и белые пояса
			for k in 8:
				var y0 := h * k / 8.0
				var y1 := h * (k + 1) / 8.0
				for i in 3:
					var a := TAU * i / 3.0 + PI / 6
					var b := a + TAU / 3.0
					var r0 := lerpf(0.85, 0.10, k / 8.0)
					var r1 := lerpf(0.85, 0.10, (k + 1) / 8.0)
					var m := orange if k % 2 else light
					limb(n, Vector3(cos(a) * r0, y0, sin(a) * r0), Vector3(cos(b) * r1, y1, sin(b) * r1), 0.028, m)
					limb(n, Vector3(cos(a) * r1, y1, sin(a) * r1), Vector3(cos(b) * r1, y1, sin(b) * r1), 0.028, m)
			# тарелка и пульт
			ball(n, Vector3(0.42, 3.5, 0.30), 0.55, light, Vector3(1, 1, 0.30))
			ball(n, Vector3(0.42, 3.5, 0.38), 0.45, mat(Color(0.40, 0.46, 0.50)), Vector3(1, 1, 0.25))
			limb(n, Vector3(0.42, 3.5, 0.40), Vector3(0.42, 3.5, 0.85), 0.035, dark)
			ball(n, Vector3(0.42, 3.5, 0.88), 0.09, green if on else redl)
			box(n, Vector3(0, 0.45, 0.62), Vector3(0.62, 0.90, 0.34), steel)
			box(n, Vector3(0, 0.66, 0.80), Vector3(0.44, 0.28, 0.03), green if on else mat(Color(0.35, 0.12, 0.08), 0.5))
			cyl(n, Vector3(0, h + 0.35, 0), 0.03, 0.8, light)
			ball(n, Vector3(0, h + 0.80, 0), 0.15, green if on else redl)
		"drill", "drill_on":
			var on := kind == "drill_on"
			var yel := mat(Color(0.92, 0.68, 0.16), 0.0, 0.7)
			cyl(n, Vector3(0, 0.10, 0), 1.10, 0.20, dark)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4
				var d := Vector3(cos(a), 0, sin(a))
				limb(n, d * 1.05 + Vector3(0, 0.1, 0), d * 0.34 + Vector3(0, 3.0, 0), 0.10, yel)
				ball(n, d * 1.05 + Vector3(0, 0.12, 0), 0.20, steel)
			for y in [1.1, 2.1]:
				ring(n, Vector3(0, y, 0), 1.0 - y * 0.24, 0.06, steel)
			cyl(n, Vector3(0, 3.15, 0), 0.50, 0.50, dark)
			cyl(n, Vector3(0, 3.55, 0), 0.40, 0.40, yel, Vector3.ZERO, 0.24)
			cyl(n, Vector3(0.55, 3.10, 0.1), 0.10, 1.1, mat(Color(0.40, 0.24, 0.18)))
			var s := pivot(n, Vector3.ZERO)
			for i in 9:
				box(s, Vector3(0, 0.35 + i * 0.30, 0), Vector3(0.62 - 0.03 * (8 - i), 0.07, 0.22), light, Vector3(0, i * 0.7, 0.25))
			cyl(s, Vector3(0, 1.6, 0), 0.10, 2.8, steel)
			if on:
				s.name = "spin"
				s.set_meta("dyn", true)
				spin = s
			# гнёзда стержней
			for i in 3:
				var p := Vector3(-0.42 + i * 0.42, 0.52, 0.98)
				cyl(n, p, 0.15, 0.66, steel)
				cyl(n, p + Vector3(0, 0.36, 0), 0.10, 0.16, mat(Color(1.0, 0.50, 0.12), 2.8) if on else dark)
		"forge", "forge_on":
			var on := kind == "forge_on"
			var brick := mat(Color(0.50, 0.29, 0.21), 0.0, 0.95)
			var brick2 := mat(Color(0.38, 0.21, 0.17), 0.0, 0.95)
			var yel := mat(Color(0.95, 0.72, 0.16), 0.0, 0.7)
			var hot := mat(Color(1.0, 0.46, 0.10), 3.0) if on else mat(Color(0.42, 0.13, 0.06), 0.7)
			# печь: кирпичная кладка с железными рёбрами
			box(n, Vector3(0, 0.16, 0.0), Vector3(2.90, 0.32, 1.00), dark)
			for r in 5:
				for i in 6:
					var bx := -1.05 + i * 0.42 + (0.21 if r % 2 else 0.0) - 0.10
					box(n, Vector3(clampf(bx, -1.04, 1.04), 0.47 + r * 0.30, -0.05), Vector3(0.38, 0.27, 0.80), brick if (i * 3 + r * 5) % 4 else brick2)
			box(n, Vector3(0, 1.10, -0.10), Vector3(2.20, 1.50, 0.70), brick2)
			for x in [-1.24, 1.24]:
				box(n, Vector3(x, 1.02, 0.0), Vector3(0.24, 1.75, 0.90), steel)
				for y in [0.45, 1.05, 1.65]:
					ball(n, Vector3(x, y, 0.47), 0.055, light)
			box(n, Vector3(0, 1.96, 0.0), Vector3(2.80, 0.18, 0.98), steel)
			# топка
			box(n, Vector3(0, 0.92, 0.37), Vector3(1.40, 0.86, 0.06), dark)
			box(n, Vector3(0, 0.90, 0.42), Vector3(1.18, 0.66, 0.05), hot)
			if on:
				for i in 5:
					cyl(n, Vector3(-0.44 + i * 0.22, 0.82 + 0.08 * (i % 2), 0.46), 0.11, 0.42 + 0.14 * (i % 2), mat(Color(1.0, 0.80, 0.30), 3.4), Vector3.ZERO, 0.0)
			else:
				for i in 5:
					box(n, Vector3(-0.44 + i * 0.22, 0.90, 0.47), Vector3(0.05, 0.66, 0.04), steel)
			# лоток под оружие
			box(n, Vector3(0, 0.42, 0.66), Vector3(1.70, 0.14, 0.44), steel)
			for i in 7:
				box(n, Vector3(-0.72 + i * 0.24, 0.42, 0.89), Vector3(0.12, 0.14, 0.03), yel if i % 2 == 0 else dark)
			# труба и маяк
			cyl(n, Vector3(-0.62, 2.60, -0.18), 0.30, 1.20, brick, Vector3.ZERO, 0.24)
			ring(n, Vector3(-0.62, 3.16, -0.18), 0.27, 0.07, steel)
			cyl(n, Vector3(0.80, 2.16, 0.0), 0.16, 0.24, dark)
			ball(n, Vector3(0.80, 2.36, 0.0), 0.17, green if on else redl)
		"mast_off", "mast_on", "coil", "shell", "heart":
			Beasts.big(n, kind)
		"mother":
			var flesh := mat(Color(0.86, 0.80, 0.84), 0.05, 0.9, 0.0, true)
			var cap := mat(Color(0.62, 0.26, 0.82), 0.25, 0.8, 0.0, true)
			var spot := mat(Color(0.70, 1.0, 0.85), 1.8)
			cyl(n, Vector3(0, 1.2, 0), 0.92, 2.4, flesh, Vector3.ZERO, 0.52)
			ball(n, Vector3(0, 0.10, 0), 1.10, mat(Color(0.32, 0.18, 0.42)), Vector3(1, 0.25, 1))
			ball(n, Vector3(0, 2.75, 0), 1.95, cap, Vector3(1, 0.55, 1))
			ball(n, Vector3(0, 2.50, 0), 1.75, mat(Color(0.95, 0.70, 0.95), 0.35), Vector3(1, 0.30, 1))
			for i in 13:
				var a := i * 2.4
				var r := 0.35 + 1.15 * sqrt(i / 13.0)
				ball(n, Vector3(cos(a) * r, 2.75 + 1.07 * sqrt(maxf(0.05, 1.0 - pow(r / 1.95, 2))), sin(a) * r), 0.13 + 0.05 * (i % 3), spot)
			# добродушное лицо
			for x in [-0.30, 0.30]:
				ball(n, Vector3(x, 1.45, 0.62), 0.17, mat(Color(1, 1, 1), 0.6))
				ball(n, Vector3(x, 1.42, 0.77), 0.09, dark)
			ball(n, Vector3(0, 1.02, 0.72), 0.17, mat(Color(0.45, 0.16, 0.36)), Vector3(1.3, 0.7, 0.6))
			for q in [[-1.15, 0.5], [1.20, 0.35], [-0.75, 1.0]]:
				cyl(n, Vector3(q[0], 0.28, q[1]), 0.09, 0.56, flesh)
				ball(n, Vector3(q[0], 0.62, q[1]), 0.30, cap, Vector3(1, 0.55, 1))
