class_name FpTiles
extends Node3D
## Неподвижная часть мира от первого лица: земля, стены, деревья, скалы, предметы на клетках.
## Собирается кусками вокруг игрока, модели сделаны в Blender (art/3d), предметы — те же, что в виде сверху.

const T := Defs.T
const NEAR := 48              # сторона подробной земли в клетках
const FAR := 46.0             # дальше этого куски не строятся, там туман
const WALL_H := 3.2           # рост космонавта — 1.9 м
const HK := WALL_H / 2.7      # стены из Blender высотой 2.7 м тянем до этой высоты
const WELL := 9.0             # глубина колодца под входом в бункер
const BWALLS := [T.WALL, T.LAMP, T.LAMP_OFF, T.CRACK, T.BASE]
const HWALLS := [T.HWALL, T.HWALL_L, T.BASE]
const CLIFFS := [T.ROCK, T.CLIFF]
const DIR4 := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
# что лежит под стоячими вещами: по этому красится земля
const UNDER := {T.TREE: T.GRASS, T.PINE: T.GRASS, T.BUSH: T.GRASS, T.CRYSTAL: T.PEBBLES, T.BOULDER: T.PEBBLES, T.ROCK: T.PEBBLES, T.CLIFF: T.PEBBLES,
	T.RUIN_WALL: T.RUIN_FLOOR, T.WRECK: T.WRECK_FLOOR, T.WALL: T.FLOOR, T.LAMP: T.FLOOR, T.LAMP_OFF: T.FLOOR, T.CRACK: T.FLOOR, T.HWALL: T.HFLOOR, T.HWALL_L: T.HFLOOR,
	T.EMITTER: T.RUIN_FLOOR, T.LOCK: T.RUIN_FLOOR, T.LOCK_ON: T.RUIN_FLOOR, T.FIRE: T.BURNT}
const ROCK_TINT := [Color(1.0, 1.0, 1.0), Color(1.55, 1.75, 2.0), Color(0.62, 0.46, 0.42), Color(0.95, 0.75, 1.15), Color(0.62, 0.72, 1.25), Color(0.75, 1.05, 1.0), Color(1.7, 0.80, 0.75)]
const LEAF_TINT := [Color(1.0, 1.0, 1.0), Color(3.6, 2.5, 8.6), Color(1.5, 0.45, 0.6), Color(1.4, 0.42, 3.2), Color(0.75, 0.62, 3.6), Color(0.42, 0.78, 2.3), Color(2.5, 0.28, 0.9)]
const AUTUMN := Vector3(5.2, 1.0, 0.7)
# поверхность под ногами (номера текстур, 20 — вода, 21 — лава); трава и камни на каждой планете свои
const SOIL := [10, 12, 9, 10, 4, 11, 8]
const STONY := [11, 12, 4, 9, 4, 11, 8]
const FAR_TINT := [Color(1.0, 1.0, 1.0), Color(3.2, 3.0, 3.2), Color(1.0, 0.60, 0.50), Color(1.4, 0.85, 1.7), Color(0.9, 0.95, 1.7), Color(0.9, 1.1, 1.1), Color(2.4, 0.65, 0.65)]
const WALL_TINT := [Color(1.10, 1.02, 0.90), Color(1.15, 1.35, 1.40), Color(0.90, 1.05, 0.78), Color(1.05, 0.72, 0.72), Color(0.75, 1.10, 1.25), Color(1.2, 1.25, 1.35)]

var v: View
var zone := -1
var size := 16                # сторона куска
var chunks := {}              # Vector2i -> Node3D
var stale := {}               # куски, которые надо пересобрать
var lut := PackedByteArray()
var tiles_img: Image
var tiles_tex: ImageTexture
var gvp: SubViewport          # сюда рисуется подробная земля
var gmat: ShaderMaterial
var grect: ColorRect
var floor_m: ShaderMaterial
var ceil_m: ShaderMaterial
var plane := PlaneMesh.new()
var kind_img: Image
var kind_tex: ImageTexture
var leaf_m := {}             # материалы листвы: дуб, осенний дуб, ель, куст
var paint: ShaderMaterial
var paint_grass: ShaderMaterial
var extra: Node3D             # крыши, вывески
var frame := 0
static var meshes := {}


func _init(view: View) -> void:
	v = view


func _ready() -> void:
	lut.resize(256)
	for i in 256:
		lut[i] = UNDER.get(i, i)
	paint = FpSkin.shader("fp_paint")
	var lt: Color = LEAF_TINT[v._pl()]
	for q in [["tree0", "leaf", Vector3.ONE, 2.3], ["tree0_red", "leaf", AUTUMN, 2.3], ["pine0", "pine", Vector3.ONE, 1.6], ["tree1", "pine", Vector3.ONE, 1.6],
			["bush", "leaf", Vector3(lt.r, lt.g, lt.b), 0.1], ["bush_red", "leaf", AUTUMN, 0.1]]:
		var m := FpSkin.shader("fp_leaf")
		m.set_shader_parameter("card", load("res://textures/card_%s.png" % q[1]))
		m.set_shader_parameter("leaf_tint", q[2])
		m.set_shader_parameter("heart", Vector3(0, q[3], 0))
		leaf_m[q[0]] = m
	paint_grass = FpSkin.shader("fp_paint")
	paint_grass.set_shader_parameter("sway", 0.35)
	gvp = SubViewport.new()
	gvp.size = Vector2i(NEAR, NEAR) * View.APT
	gvp.disable_3d = true
	gvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(gvp)
	gmat = ShaderMaterial.new()
	gmat.shader = load("res://shaders/ground.gdshader")
	grect = ColorRect.new()
	grect.size = Vector2(gvp.size)
	grect.material = gmat
	gvp.add_child(grect)
	floor_m = FpSkin.shader("fp_ground")
	floor_m.set_shader_parameter("near_tex", gvp.get_texture())
	floor_m.set_shader_parameter("near_n", float(NEAR))
	ceil_m = FpSkin.shader("fp_paint")
	plane.size = Vector2.ONE


## Лист потолка метр на метр: цвет и «бетон» — в вершинах, как у моделей
static func ceil_mesh() -> Mesh:
	if not meshes.has("ceil"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		var ar := pm.get_mesh_arrays()
		for i in ar[Mesh.ARRAY_INDEX]:
			st.set_color(Color(0.20, 0.20, 0.19, 1.0 / 32.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(ar[Mesh.ARRAY_VERTEX][i])
		meshes["ceil"] = st.commit()
	return meshes["ceil"]


## Модель предмета из Blender (art/3d/m_props.py), если она есть
static func has_prop(kind: String) -> bool:
	return ResourceLoader.exists("res://models/p_%s.glb" % kind)


## Где в полу (наверху) или в потолке (в бункере) дыра для спуска. Лифту — под кабину, лестнице — узкий лаз
static func hole_of(c: Vector2i, idx: int) -> Rect2:
	if is_lift(idx):
		return Rect2(c.x + 0.5 - 0.99, c.y + 0.2 - 0.99, 1.98, 1.98)
	return Rect2(c.x + 0.5 - 0.5, c.y + 0.5 - 0.5, 1.0, 1.0)


static func is_lift(idx: int) -> bool:
	return WorldGen.entry_kind(maxi(0, idx)) == 0 or BunkerGen.theme_of(maxi(0, idx)) == 4


## Входы этой зоны: [клетка, номер бункера]
func entries() -> Array:
	if zone > 0:
		return [] if v.game.is_ship() else [[v.game.bunkers[zone - 1].ladder, zone - 1]]
	var out := []
	for i in v.game.world.hatches.size():
		out.append([v.game.world.hatches[i], i])
	return out


## Лист пола или потолка с вырезом под вход
func _sheet(n: Node3D, o: Vector3, y: float, m: Mesh, mt: Material, down: bool) -> void:
	var all := Rect2(o.x, o.z, size, size)
	var parts := [all]
	for e in (entries() if down == (zone > 0) else []):
		var h := hole_of(e[0], e[1]).intersection(all)
		if h.has_area():
			parts = [Rect2(all.position, Vector2(size, h.position.y - all.position.y)), Rect2(all.position.x, h.end.y, size, all.end.y - h.end.y),
				Rect2(all.position.x, h.position.y, h.position.x - all.position.x, h.size.y), Rect2(h.end.x, h.position.y, all.end.x - h.end.x, h.size.y)]
			break
	for r: Rect2 in parts:
		if r.size.x < 0.01 or r.size.y < 0.01:
			continue
		var f := MeshInstance3D.new()
		f.mesh = m
		f.scale = Vector3(r.size.x, 1, r.size.y)
		f.material_override = mt
		f.position = Vector3(r.get_center().x, y, r.get_center().y) - Vector3(o.x, 0, o.z)
		if down:
			f.rotation.x = PI
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(f)


## Колодец: стены уходят в темноту — наверху вниз, в бункере вверх
func _well(n: Node3D, h: Rect2, o: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := WALL_H if zone > 0 else 0.0
	var dir := 1.0 if zone > 0 else -1.0
	var p := [h.position, Vector2(h.end.x, h.position.y), h.end, Vector2(h.position.x, h.end.y)]
	var mid := h.get_center()
	var steps := 6
	for i in 4:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % 4]
		var inn := (mid - (a + b) * 0.5).normalized()
		for s in steps:
			var u0 := float(s) / steps
			var u1 := float(s + 1) / steps
			var c0 := Color(0.26, 0.25, 0.23, 1.0 / 32.0) * Color(1 - u0, 1 - u0, 1 - u0, 1)
			var c1 := Color(0.26, 0.25, 0.23, 1.0 / 32.0) * Color(1 - u1, 1 - u1, 1 - u1, 1)
			for q in [[a, u0, c0], [b, u0, c0], [b, u1, c1], [a, u0, c0], [b, u1, c1], [a, u1, c1],
					[a, u0, c0], [b, u1, c1], [b, u0, c0], [a, u0, c0], [a, u1, c1], [b, u1, c1]]:
				st.set_color(q[2])
				st.set_normal(Vector3(inn.x, 0, inn.y))
				st.add_vertex(Vector3(q[0].x, y0 + dir * WELL * q[1], q[0].y) - Vector3(o.x, 0, o.z))
	for i in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		st.set_color(Color(0, 0, 0, 0))
		st.set_normal(Vector3(0, -dir, 0))
		st.add_vertex(Vector3(p[i].x, y0 + dir * WELL, p[i].y) - Vector3(o.x, 0, o.z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = paint
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


## Сетка из файла модели, сделанной в Blender
static func mesh_of(name_: String) -> Mesh:
	if name_ == "slab" and not meshes.has(name_):
		var b := BoxMesh.new()
		b.size = Vector3(1.04, 0.12, 1.04)
		meshes[name_] = b
	name_ = name_.trim_suffix("_red")
	if not meshes.has(name_):
		var s: Node = (load("res://models/%s.glb" % name_) as PackedScene).instantiate()
		meshes[name_] = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		s.free()
	return meshes[name_]


func set_zone(z: int) -> void:
	zone = z
	size = 16 if z == 0 else 8
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	stale.clear()
	if extra:
		extra.queue_free()
	extra = Node3D.new()
	add_child(extra)
	var g: Grid = v.game.maps[z]
	# та же карта, но на месте стен и деревьев — голая земля
	var b: PackedByteArray = v.tile_img[z].get_data()
	for i in b.size():
		b[i] = lut[b[i]]
	tiles_img = Image.create_from_data(g.w, g.h, false, Image.FORMAT_R8, b)
	tiles_tex = ImageTexture.create_from_image(tiles_img)
	for i in b.size():
		b[i] = _soil(b[i])
	kind_img = Image.create_from_data(g.w, g.h, false, Image.FORMAT_R8, b)
	kind_tex = ImageTexture.create_from_image(kind_img)
	floor_m.set_shader_parameter("kind_tex", kind_tex)
	floor_m.set_shader_parameter("jitter", 1.0 if z == 0 else 0.0)
	if z == 0:
		_roofs()


## Какая поверхность у тайла: снаружи зависит от планеты
func _soil(tt: int) -> int:
	var pl := v._pl()
	if zone > 0:
		return {T.SLIME: 8, T.ICE: 15, T.WATER: 20, T.SHALLOW: 20, T.DEEP: 20, T.BURNT: 9, T.PEBBLES: 11, T.SAND: 11}.get(tt, 13)
	match tt:
		T.WATER, T.SHALLOW, T.DEEP:
			return 21 if pl == 2 else 20
		T.PATH, T.BURNT: return 9
		T.PEBBLES, T.HILL: return STONY[pl]
		T.SAND: return 11
		T.ICE: return 15
		T.BRIDGE: return 14
		T.RUIN_FLOOR, T.PAD: return 1
		T.FLOOR, T.HFLOOR, T.LIFTF, T.WRECK_FLOOR, T.BASE: return 13
	return SOIL[pl] if tt < 25 else 13


func tile_changed(z: int, x: int, y: int, tt: int) -> void:
	if z != zone:
		return
	tiles_img.set_pixel(x, y, Color(lut[View.GROUND_AS.get(tt, tt)] / 255.0, 0, 0))
	tiles_tex.update(tiles_img)
	kind_img.set_pixel(x, y, Color(_soil(lut[View.GROUND_AS.get(tt, tt)]) / 255.0, 0, 0))
	kind_tex.update(kind_img)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			stale[Vector2i((x + dx) / size, (y + dy) / size)] = true


## Достраивает куски вокруг; возвращает, сколько ещё осталось
func tick(eye: Vector2, all_now := false, budget := 2500) -> int:
	frame += 1
	var g: Grid = v.game.maps[zone]
	_ground(eye, g)
	# сначала ближние куски, не больше пары за кадр
	var c0 := Vector2i((eye / size).floor())
	var r := ceili(FAR / size)
	var want: Array = []
	for y in range(maxi(0, c0.y - r), mini((g.h - 1) / size, c0.y + r) + 1):
		for x in range(maxi(0, c0.x - r), mini((g.w - 1) / size, c0.x + r) + 1):
			var k := Vector2i(x, y)
			var d := (Vector2(k) + Vector2(0.5, 0.5)) * size
			var dist := d.distance_to(eye)
			if dist < FAR and (not chunks.has(k) or stale.has(k)):
				want.append([dist, k])
	want.sort_custom(func(a, b): return a[0] < b[0])
	var t0 := Time.get_ticks_usec()
	var left := want.size()
	for q in want:
		_build(g, q[1])
		left -= 1
		if not all_now and Time.get_ticks_usec() - t0 > budget:
			break
	if frame % 30 == 0:
		for k in chunks.keys():
			if ((Vector2(k) + Vector2(0.5, 0.5)) * size).distance_to(eye) > FAR + size * 1.5:
				chunks[k].queue_free()
				chunks.erase(k)
	return left


func _ground(eye: Vector2, g: Grid) -> void:
	floor_m.set_shader_parameter("far_tex", v.map_tex[zone])
	floor_m.set_shader_parameter("map_size", Vector2(g.w, g.h))
	floor_m.set_shader_parameter("far_tint", FAR_TINT[v._pl()] if zone == 0 else Color.WHITE)
	if frame % 3 != 1:
		return
	for k in ["map_size", "time", "planet", "bplanet", "btheme", "orb", "trim_a", "trim_b", "flood", "pad", "simtime"]:
		gmat.set_shader_parameter(k, v.mat.get_shader_parameter(k))
	var o := ((eye - Vector2(NEAR, NEAR) * 0.5) / 4.0).floor() * 4.0
	gmat.set_shader_parameter("tiles", tiles_tex)
	gmat.set_shader_parameter("ofs_px", o * View.APT)
	gmat.set_shader_parameter("screen", Vector2(gvp.size))
	gmat.set_shader_parameter("hrect", Vector4(-99, -99, -99, -99))
	gmat.set_shader_parameter("void_tile", T.PEBBLES if zone == 0 else T.FLOOR)
	floor_m.set_shader_parameter("near_o", o)
	gvp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ------------------------------------------------------------------ кусок мира

func _build(g: Grid, k: Vector2i) -> void:
	if chunks.has(k):
		chunks[k].queue_free()
	stale.erase(k)
	var n := Node3D.new()
	var o := Vector3(k.x * size, 0, k.y * size)
	n.position = o
	chunks[k] = n
	var sets := {}           # модель -> [положения, цвета]
	for y in range(k.y * size, mini(g.h, (k.y + 1) * size)):
		for x in range(k.x * size, mini(g.w, (k.x + 1) * size)):
			var tt := g.t[y * g.w + x]
			if zone == 0:
				_outdoor(g, n, sets, o, x, y, tt)
			else:
				_indoor(g, n, sets, o, x, y, tt)
	for m in sets:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh_of(m)
		mm.instance_count = sets[m][0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, sets[m][0][i])
			mm.set_instance_color(i, sets[m][1][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = paint
		if m == "grass":
			mi.material_override = paint_grass
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 21.0
		elif leaf_m.has(m):
			mi.material_override = leaf_m[m]
		n.add_child(mi)
	_sheet(n, o, 0.0, plane, floor_m, false)
	if zone > 0:
		_sheet(n, o, WALL_H, ceil_mesh(), ceil_m, true)
	add_child(n)


static func _put(sets: Dictionary, m: String, at: Vector3, yaw := 0.0, sc := Vector3.ONE, col := Color.WHITE) -> void:
	if not sets.has(m):
		sets[m] = [[], []]
	sets[m][0].append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(sc), at))
	sets[m][1].append(col)


## Готовая модель из вида сверху (её узел стоит в своём кадре, берём копию)
func _prop(n: Node3D, sets: Dictionary, kind: String, at: Vector3, yaw := 0.0, sc := 1.0) -> void:
	if has_prop(kind):
		_put(sets, "p_" + kind, at, yaw, Vector3.ONE * sc)
		return
	var c: Node3D = v.rigs.props[kind].duplicate()
	_stand(n, c, at, yaw, sc)


func _stand(n: Node3D, c: Node3D, at: Vector3, yaw: float, sc: float) -> void:
	c.position = at
	c.rotation = Vector3(0, yaw, 0)
	c.scale = Vector3.ONE * sc
	FpSkin.dress(c)
	for q in c.find_children("*", "GeometryInstance3D", true, false):
		q.visibility_range_end = 40.0
	n.add_child(c)


## Лицом туда, где пусто: приборы у стены не должны смотреть в стену
func _facing(g: Grid, x: int, y: int) -> float:
	for i in 4:
		var d: Vector2i = DIR4[i]
		if g.walkable(x + d.x, y + d.y):
			return i * PI * 0.5
	return 0.0


func _faces(g: Grid, sets: Dictionary, at: Vector3, x: int, y: int, m: String, like: Array, col: Color) -> void:
	for i in 4:
		var d: Vector2i = DIR4[i]
		if g.inb(x + d.x, y + d.y) and not like.has(g.t[(y + d.y) * g.w + x + d.x]):
			_put(sets, m, at, i * PI * 0.5, Vector3(1, HK, 1), col)


func _indoor(g: Grid, n: Node3D, sets: Dictionary, o: Vector3, x: int, y: int, tt: int) -> void:
	var at := Vector3(x + 0.5, 0, y + 0.5) - o
	if BWALLS.has(tt):
		var col: Color = WALL_TINT[clampi(int(v.game.bunkers[zone - 1].theme), 0, 5)]
		col = col.darkened(float(Defs.hash2(x, y) % 10) * 0.012)
		_faces(g, sets, at, x, y, "wall_lamp" if tt == T.LAMP else ("wall_crack" if tt == T.CRACK else "wall"), BWALLS, col)
		return
	if tt == T.LADDER:
		_entry(n, sets, at, zone - 1, true, o, Vector2i(x, y))
	elif View.PROP_OF.has(tt):
		var yaw := _facing(g, x, y)
		if tt == T.DOOR or tt == T.DOOR_OPEN:
			yaw = PI * 0.5 if BWALLS.has(g.at(x, y - 1)) and BWALLS.has(g.at(x, y + 1)) else 0.0
		_prop(n, sets, View.PROP_OF[tt], at, yaw)


func _outdoor(g: Grid, n: Node3D, sets: Dictionary, o: Vector3, x: int, y: int, tt: int) -> void:
	var h := Defs.hash2(x, y)
	var pl := v._pl()
	var at := Vector3(x + 0.5, 0, y + 0.5) - o
	var turn := float(h % 628) * 0.01
	var k := float((h >> 10) & 255) / 255.0
	match tt:
		T.GRASS, T.GRASS2, T.TALLGRASS, T.FLOWERS, T.HILL, T.MOSS:
			var cnt: int = {T.GRASS2: 2, T.TALLGRASS: 6, T.FLOWERS: 2}.get(tt, 1)
			if tt == T.GRASS and h % 5 < 2:
				return
			for i in cnt:
				var q := Defs.hash2(x * 7 + i, y * 5 - i)
				var off := Vector3(float(q % 97) / 97.0 - 0.5, 0, float((q >> 8) % 97) / 97.0 - 0.5)
				var s := (1.0 if tt != T.TALLGRASS else 1.9) * (0.8 + float((q >> 16) & 63) / 100.0)
				_put(sets, "grass", at + off, float(q % 628) * 0.01, Vector3(s, s, s), (LEAF_TINT[pl] as Color).darkened(float(q % 30) * 0.01))
		T.TREE, T.PINE:
			var m := "tree%d" % pl
			var col := Color.WHITE.darkened(k * 0.18)
			if pl == 0:
				m = "pine0" if tt == T.PINE else "tree0"
				if tt == T.TREE and v.grove.get_noise_2d(x, y) > 0.12:
					m = "tree0_red"
			var s := 1.4 + 0.75 * k
			_put(sets, m, at + Vector3(0.12 * sin(turn), 0, 0.12 * cos(turn)), turn, Vector3(s, s * (0.95 + 0.2 * sin(turn * 3.0)), s), col)
		T.BUSH:
			_put(sets, "bush_red" if pl == 0 and v.grove.get_noise_2d(x, y) > 0.12 else "bush", at, turn, Vector3.ONE * (0.85 + 0.6 * k), Color.WHITE.darkened(0.25 * k))
		T.BOULDER:
			_put(sets, "boulder", at, turn, Vector3(0.85, 0.7 + 0.7 * k, 0.85), ROCK_TINT[pl])
		T.CRYSTAL:
			_put(sets, "crystal", at, turn, Vector3.ONE * (0.8 + 0.5 * k))
		T.ROCK, T.CLIFF:
			# глубина от края: у края ниже, дальше выше, внутри массива ничего не видно
			var deep := 9
			for ry in range(-3, 4):
				for rx in range(-3, 4):
					if maxi(absi(rx), absi(ry)) < deep and g.inb(x + rx, y + ry) and not CLIFFS.has(g.t[(y + ry) * g.w + x + rx]):
						deep = maxi(absi(rx), absi(ry))
			if deep > 3:
				return
			var hh: float = [0.0, 0.62, 1.0, 1.45][deep] * (0.85 + 0.4 * k) * (1.0 if tt == T.ROCK else 1.25)
			_put(sets, "cliff%d" % (h % 3), at, turn, Vector3(1.0, hh * 1.3, 1.0), (ROCK_TINT[pl] as Color).darkened(0.12 * k))
		T.RUIN_WALL:
			_put(sets, "ruin", at, (h % 2) * PI, Vector3(1.0, 1.25 + 0.65 * k, 1.12), Color(1.15, 1.10, 1.0) if pl != 1 else Color(1.4, 1.5, 1.6))
		T.WRECK:
			# обшивка разбитого корабля: рваные листы разной высоты
			var up := 1.0 + 0.28 * k
			for i in 4:
				var d: Vector2i = DIR4[i]
				if g.at(x + d.x, y + d.y) != T.WRECK:
					_put(sets, "wall", at, i * PI * 0.5, Vector3(1.0, up, 1.0), Color(0.95, 0.95, 0.98))
			_put(sets, "slab", at + Vector3(0, up * 2.7 - 0.04, 0), 0.0, Vector3.ONE, Color(0.10, 0.12, 0.13, 3.0 / 32.0))
		T.HWALL, T.HWALL_L, T.BASE:
			for i in 4:
				var d: Vector2i = DIR4[i]
				if not HWALLS.has(g.at(x + d.x, y + d.y)):
					_put(sets, "house_win" if (x if d.x == 0 else y) % 4 == 1 and tt != T.BASE else "house", at, i * PI * 0.5, Vector3(1, HK, 1), Color.WHITE.darkened(0.08 * k))
		T.HATCH:
			_entry(n, sets, at, v.game.world.hatches.find(Vector2i(x, y)), false, o, Vector2i(x, y))
		T.STATION_OFF, T.STATION_ON:
			_prop(n, sets, "station_on" if tt == T.STATION_ON else "station_off", at, 0.0, 1.2)
		T.MIRROR, T.SHROOM:
			pass             # поворачиваются и поют: их рисует FpActors
		_:
			if View.PROP_OF.has(tt):
				_prop(n, sets, View.PROP_OF[tt], at, _facing(g, x, y))
			elif View.BIG_OF.has(tt):
				_big(g, n, at, x, y, tt)


## Вышка, бур, гриб-мать
func _big(g: Grid, n: Node3D, at: Vector3, x: int, y: int, tt: int) -> void:
	if tt == T.DRILL or tt == T.MOTHER:
		if g.at(x - 1, y) != tt or g.at(x + 1, y) != tt or g.at(x, y - 1) != tt or g.at(x, y + 1) != tt:
			return
	var kind: String = View.BIG_OF[tt]
	var pl := v._pl()
	if pl == 4:
		kind = {T.TOWER_OFF: "mast_off", T.TOWER_ON: "mast_on", T.MOTHER: "coil"}.get(tt, kind)
	elif pl > 4:
		kind = "shell" if pl == 5 else "heart"
	_stand(n, kid(v.rigs.big_vp, Rigs.BIGS.find(kind)).duplicate(), at, 0.0, 1.6)


## i-я модель в кадре-листе: перед ними там камера и два светильника
static func kid(vp: SubViewport, i: int) -> Node3D:
	for c in vp.get_children():
		if c is Camera3D or c is Light3D:
			continue
		if i == 0:
			return c
		i -= 1
	return null


## Вход в бункер: колодец и лестница. Кабину лифта ставит FpActors: она ездит
func _entry(n: Node3D, sets: Dictionary, at: Vector3, idx: int, below: bool, o: Vector3, c: Vector2i) -> void:
	if v.game.is_ship():
		_put(sets, "lift", at + Vector3(0, 0.01, -0.3))
		return
	_well(n, hole_of(c, idx), o)
	if is_lift(idx):
		return
	if not below:
		_put(sets, "p_hatch", at)
	var e := Node3D.new()
	e.position = at
	climb(e, 0.0 if below else -WELL, WALL_H + WELL if below else 0.2)
	FpSkin.dress(e)
	n.add_child(e)


## Лестница от a до b
static func climb(e: Node3D, a: float, b: float) -> void:
	var steel := Rigs.mat(Color(0.42, 0.46, 0.50), 0.0, 0.5, 0.4)
	var yellow := Rigs.mat(Color(0.90, 0.66, 0.16), 0.0, 0.7)
	for x in [-0.28, 0.28]:
		Rigs.box(e, Vector3(x, (a + b) * 0.5, -0.44), Vector3(0.05, b - a, 0.05), yellow)
	for i in ceili((b - a) / 0.3):
		Rigs.box(e, Vector3(0, a + 0.15 + i * 0.3, -0.44), Vector3(0.52, 0.035, 0.035), steel)


## Крыши зданий и светящиеся вывески над входом
func _roofs() -> void:
	var conc := Rigs.mat(Color(0.30, 0.31, 0.30), 0.0, 0.9)
	var hatches: Array = v.game.world.hatches
	for i in mini(Quest.SEA, hatches.size()):
		if WorldGen.entry_kind(i) > 0:
			continue
		var r := WorldGen.house_rect(hatches[i], i)
		var c := Vector2(r.position) + Vector2(r.size) * 0.5
		var col: Color = View.THEME_COL[BunkerGen.theme_of(i)]
		for q in [Rigs.box(extra, Vector3(c.x, 3.68, c.y), Vector3(r.size.x + 0.5, 0.26, r.size.y + 0.5), conc),
				Rigs.box(extra, Vector3(c.x + 2.0, 4.16, c.y - 1.0), Vector3(3.0, 0.8, 2.2), conc),
				Rigs.cyl(extra, Vector3(c.x - 4.0, 4.56, c.y - 1.5), 0.32, 1.6, Rigs.mat(Color(0.36, 0.40, 0.44), 0.0, 0.5, 0.4))]:
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var d := WorldGen.door_pos(hatches[i], i)
		Rigs.box(extra, Vector3(d.x + 0.5, 3.20, r.end.y + 0.12), Vector3(3.4, 0.10, 0.10), Rigs.mat(col, 3.0))
		Rigs.box(extra, Vector3(d.x + 0.5, 3.40, r.end.y - 0.5), Vector3(3.2, 0.56, 0.9), conc)
	FpSkin.dress(extra)
