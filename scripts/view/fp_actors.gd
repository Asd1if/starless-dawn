class_name FpActors
extends Node3D
## Всё живое и подвижное от первого лица: напарники, монстры, снаряды, эффекты, находки.

const GUN_Y := 1.22           # на этой высоте летят пули
# шкура зверей по планетам: кожа, тёмные места, кость
const HIDE := [[Color(0.60, 0.07, 0.11), Color(0.27, 0.03, 0.07), Color(0.85, 0.76, 0.60)], [Color(0.24, 0.42, 0.70), Color(0.10, 0.18, 0.38), Color(0.80, 0.92, 1.0)],
	[Color(0.16, 0.08, 0.07), Color(0.62, 0.17, 0.04), Color(0.10, 0.08, 0.08)], [Color(0.48, 0.10, 0.44), Color(0.10, 0.24, 0.27), Color(0.60, 1.0, 0.68)],
	[Color(0.11, 0.15, 0.42), Color(0.06, 0.07, 0.20), Color(0.42, 0.82, 1.0)], [Color(0.05, 0.28, 0.32), Color(0.66, 0.24, 0.20), Color(0.76, 1.0, 0.88)], [Color(0.70, 0.22, 0.19), Color(0.24, 0.03, 0.08), Color(0.90, 0.80, 0.62)]]

var v: View
var men := {}                 # id игрока -> модель
var mobs := {}                # id монстра -> модель
var protos := {}              # вид монстра -> образец
var dyn := {}                 # ключ -> [узел, кадр]: находки, постройки, приборы
var frame := 0
var t := 0.0
var im := {}                  # мгновенная геометрия: вид -> [положения, цвета]
var mms := {}
var overlays := {}
var rocket_here := false
var spark: Texture2D          # мягкое пятно света


func _init(view: View) -> void:
	v = view


func _ready() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	spark = gt
	var quad := QuadMesh.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 1.0
	rod.bottom_radius = 1.0
	rod.height = 1.0
	rod.radial_segments = 8
	rod.rings = 0
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 4
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 32
	disc.rings = 0
	for q in [["glow", quad, true, true], ["smoke", quad, false, true], ["rod", rod, true, false], ["ball", ball, false, false], ["ring", ring, true, false], ["disc", disc, false, false], ["box", BoxMesh.new(), false, false]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		if q[0] != "ball" and q[0] != "box":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if q[2]:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if q[3]:
			m.albedo_texture = gt
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q[1]
		mm.instance_count = 512
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-1000, -50, -1000), Vector3(3000, 700, 3000))
		add_child(mi)
		mms[q[0]] = mm
		im[q[0]] = [[], []]


# ------------------------------------------------------------------ мгновенная геометрия

func put(kind: String, at: Vector3, sc: Vector3, col: Color, b := Basis.IDENTITY) -> void:
	if im[kind][0].size() < 512:
		im[kind][0].append(Transform3D(b.scaled_local(sc), at))
		im[kind][1].append(col)


func glow(at: Vector3, r: float, col: Color) -> void:
	put("glow", at, Vector3(r, r, r) * 2.0, col)


func smoke(at: Vector3, r: float, col: Color) -> void:
	put("smoke", at, Vector3(r, r, r) * 2.0, col)


func rod(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	put("rod", (a + b) * 0.5, Vector3(r, d.length(), r), col, Basis(x, y, x.cross(y)))


func ring(at: Vector2, r: float, col: Color, y := 0.05) -> void:
	put("ring", Vector3(at.x, y, at.y), Vector3(r, 1.0, r), col)


func disc(at: Vector2, r: float, col: Color, y := 0.03) -> void:
	put("disc", Vector3(at.x, y, at.y), Vector3(r, 1.0, r), col)


func _flush() -> void:
	for k in im:
		var mm: MultiMesh = mms[k]
		var n: int = im[k][0].size()
		for i in n:
			mm.set_instance_transform(i, im[k][0][i])
			mm.set_instance_color(i, im[k][1][i])
		mm.visible_instance_count = n
		im[k][0].clear()
		im[k][1].clear()


# ------------------------------------------------------------------ кадр

func tick(dt: float) -> void:
	t = v.t
	frame += 1
	var s: Dictionary = v.game.snap
	_players(s, dt)
	_monsters(s)
	_things(s)
	_cabins()
	_bullets(s)
	_fx()
	_quest(s)
	if v.zone == 0:
		_rocket(s)
	_flush()
	for k in dyn.keys():
		if dyn[k][1] != frame:
			dyn[k][0].queue_free()
			dyn.erase(k)


func _exit_tree() -> void:
	give_rocket_back()
	for k in protos:
		if is_instance_valid(protos[k].root):
			protos[k].root.free()
	protos.clear()


func clear() -> void:
	for d in [men, mobs]:
		for k in d:
			d[k].root.queue_free()
		d.clear()
	for k in dyn:
		dyn[k][0].queue_free()
	dyn.clear()
	give_rocket_back()


func _dyn(key: String, make: Callable) -> Node3D:
	if not dyn.has(key):
		var n: Node3D = make.call()
		if not key.begins_with("fgun"):
			FpSkin.dress(n)
		add_child(n)
		dyn[key] = [n, frame]
	dyn[key][1] = frame
	return dyn[key][0]


func _mesh(name_: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FpTiles.mesh_of(name_)
	mi.material_override = v.fp.tiles.paint
	return mi


func _prop(key: String, kind: String, at: Vector2, y := 0.0, sc := 1.0) -> Node3D:
	var n := _dyn(key + kind, func(): return _mesh("p_" + kind) if FpTiles.has_prop(kind) else v.rigs.props[kind].duplicate())
	n.position = Vector3(at.x, y, at.y)
	n.scale = Vector3.ONE * sc
	return n


# ------------------------------------------------------------------ космонавты

static func _paint(n: Node, by_name: Dictionary) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and by_name.has(m.resource_name):
				var c: StandardMaterial3D = m.duplicate()
				var col: Color = by_name[m.resource_name]
				c.albedo_color = col
				if c.emission_enabled:
					c.emission = col
				mi.set_surface_override_material(i, c)


## Цвета скафандра: ткань кремовая, как на рисунке, с оттенком цвета игрока; пояс, повязка и наушники — чистый цвет
static func suit_paint(p: Array) -> Dictionary:
	var c := Defs.suit(int(p[Defs.P_COL]))
	var vi := Defs.look_of(int(p[Defs.P_LOOK]), "visor")
	var vc: Color = Defs.LOOK.visor[vi].col if vi > 0 else Defs.HELMETS[clampi(int(p[Defs.P_HELM]), 0, Defs.HELMETS.size() - 1)].visor
	return {"cream": Color(0.92, 0.82, 0.72).lerp(c, 0.30), "cream_d": Color(0.70, 0.56, 0.45).lerp(c, 0.35), "suit": c, "visor_low": vc.darkened(0.45), "glow": vc}


## Оружие из Blender (art/3d/m_guns.py, m_guns2.py), раскраска скина — по именам материалов
static func gun(w: int, skin: int) -> Node3D:
	var n: Node3D = (load("res://models/gun%d.glb" % w) as PackedScene).instantiate()
	if skin > 0:
		var q: Dictionary = Defs.LOOK.gun[skin]
		_paint(n, {"metal": q.m, "steel": q.l, "accent": q.a, "wood": q.a, "gunglow": q.g})
	FpSkin.dress(n, false, 1.6)
	return n


func _man(p: Array) -> Dictionary:
	var root: Node3D = (load("res://models/astronaut.glb") as PackedScene).instantiate()
	_paint(root, suit_paint(p))
	FpSkin.dress(root)
	add_child(root)
	var legs := Rigs.pivot(root)
	var r := {"root": root, "legs": legs, "yaw": 0.0, "lyaw": 0.0, "phase": 0.0, "kick": 0.0, "key": _man_key(p), "gun": null, "w": -1}
	for k in ["body", "head", "arm_r", "arm_l", "thigh_r", "thigh_l", "shin_r", "shin_l"]:
		r[k] = root.find_child(k, true, false)
	for k in ["thigh_r", "thigh_l"]:
		r[k].reparent(legs)
	r["hold"] = Rigs.pivot(r.body, Vector3(0.50, 0.33, 0.12))
	return r


func _man_key(p: Array) -> String:
	return "%d|%d|%d" % [int(p[Defs.P_COL]), int(p[Defs.P_HELM]), int(p[Defs.P_LOOK]) & 0xFFFF]


func _players(s: Dictionary, dt: float) -> void:
	var seen := {}
	for p in s.pl:
		var id := int(p[Defs.P_ID])
		if int(p[Defs.P_Z]) != v.zone or int(p[Defs.P_ST]) == 2 or int(p[Defs.P_FL]) & 32:
			continue
		var fl := int(p[Defs.P_FL])
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		if fl & 8:
			# дрон висит над плечом
			var dp := Vector3(p[Defs.P_DX], 2.15 + 0.12 * sin(t * 5.0), p[Defs.P_DY])
			put("ball", dp, Vector3(0.17, 0.10, 0.17), Color(0.75, 0.80, 0.84))
			put("ball", dp + Vector3(0, -0.05, 0), Vector3(0.08, 0.08, 0.08), Color(0.75, 0.40, 1.0))
			glow(dp, 0.45, Color(0.6, 0.3, 0.9, 0.5))
		if id == v.fp.eye_id and not v.fp.outside:
			continue
		seen[id] = true
		if men.has(id) and men[id].key != _man_key(p):
			men[id].root.queue_free()
			men.erase(id)
		if not men.has(id):
			men[id] = _man(p)
		var r: Dictionary = men[id]
		if r.w != int(p[Defs.P_W]):
			r.w = int(p[Defs.P_W])
			if r.gun:
				r.gun.queue_free()
			r.gun = gun(r.w, Defs.look_of(int(p[Defs.P_LOOK]), "gun"))
			r.gun.scale = Vector3.ONE * 0.95
			r.hold.add_child(r.gun)
		var aim := Vector2(p[Defs.P_AX], p[Defs.P_AY]) - pos
		var mv: Vector2 = v.moving.get(id, Vector2.ZERO)
		r.yaw = Rigs._turn(r.yaw, aim.angle(), minf(1.0, dt * 18.0))
		var spd := clampf(mv.length() / 5.6, 0.0, 1.3)
		var back := 1.0
		var la: float = r.yaw
		if spd > 0.1:
			la = mv.angle()
			if absf(wrapf(la - r.yaw, -PI, PI)) > PI * 0.6:
				la += PI
				back = -1.0
		r.lyaw = Rigs._turn(r.lyaw, la, minf(1.0, dt * 10.0))
		r.phase += dt * 11.0 * spd * back
		var lk: float = p[Defs.P_LEAP]
		var y := sin(PI * lk) * 1.6 if lk > 0.0 else 0.0
		y -= v.fp.lift_drop(p)
		r.root.position = Vector3(pos.x, y, pos.y)
		r.root.rotation = Vector3(0, -r.yaw, 0)
		if int(p[Defs.P_ST]) == 1:
			# ранен: лежит на боку
			r.root.rotation = Vector3(PI * 0.5, -r.yaw, 0)
			r.root.position.y = 0.35
			spd = 0.0
		r.legs.rotation.y = -(r.lyaw - r.yaw)
		var sw := minf(spd, 1.0)
		for q in [["thigh_r", "shin_r", 0.0], ["thigh_l", "shin_l", PI]]:
			var ph: float = r.phase + q[2]
			r[q[0]].rotation.z = sin(ph) * 0.70 * sw
			r[q[1]].rotation.z = -maxf(0.0, cos(ph)) * 0.95 * sw
		r.body.position.y = 0.72 + absf(cos(r.phase)) * 0.05 * sw + sin(t * 2.2 + id) * 0.008
		r.body.rotation.z = -0.08 * sw * back - (0.3 if fl & 2 else 0.0)
		r.kick = lerpf(1.0 if v.fired.get(id, false) else r.kick, 0.0, minf(1.0, dt * 14.0))
		r.hold.position.x = 0.50 - 0.10 * r.kick
		_tint(r.root, Color(1.0, 0.15, 0.1, 0.45) if float(p[Defs.P_HURT]) > 0.0 else Color(0, 0, 0, 0), r)
		if fl & 1:
			glow(Vector3(pos.x, 1.0, pos.y), 1.5, Color(0.3, 0.75, 1.0, 0.35 + 0.1 * sin(t * 15.0)))
		if v._ambient(s).r < 0.8 and fl & 4 and float(p[Defs.P_BAT]) > 0.0:
			glow(Vector3(pos.x, 1.35, pos.y) + Vector3(cos(r.yaw), 0, sin(r.yaw)) * 0.35, 0.30, Color(1.0, 0.95, 0.75, 0.8))
	for id in men.keys():
		if not seen.has(id):
			men[id].root.queue_free()
			men.erase(id)


## Цветная плёнка поверх модели: попадание, холод, огонь
func _tint(root: Node3D, c: Color, store: Dictionary) -> void:
	if store.get("tint", Color(0, 0, 0, 0)) == c:
		return
	store["tint"] = c
	var m: StandardMaterial3D = null
	if c.a > 0.0:
		if not overlays.has(c):
			var o := StandardMaterial3D.new()
			o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			o.albedo_color = c
			overlays[c] = o
		m = overlays[c]
	for q in root.find_children("*", "MeshInstance3D", true, false):
		q.material_overlay = m


# ------------------------------------------------------------------ монстры

func _proto(type: int) -> Dictionary:
	if protos.has(type):
		return protos[type]
	var m := {}
	if type > 5:
		m = v.rigs._new_monster(type)
		Rigs.bake(m.root)
	else:
		var root: Node3D = (load("res://models/beast%d.glb" % type) as PackedScene).instantiate()
		var h: Array = HIDE[v._pl()]
		_paint(root, {"skin": h[0], "deep": h[1], "bone": h[2]})
		var q := func(k: String) -> Node3D: return root.find_child(k, true, false)
		m = {"root": root, "body": q.call("body"), "legs": [], "arms": []}
		match type:
			0:
				for i in 6:
					m.legs.append([q.call("leg_%d" % i), i * 2.1, 0.40, true])
			1:
				m.legs = [[q.call("leg_0"), 0.0, 0.45, false], [q.call("leg_1"), PI, 0.45, false]]
				m.arms = [[q.call("arm_0"), PI, 0.35], [q.call("arm_1"), 0.0, 0.35]]
			2, 3:
				m.legs = [[q.call("leg_0"), 0.0, 0.6, false], [q.call("leg_1"), PI, 0.6, false]]
			4:
				m.arms = [[q.call("arm_0"), 0.0, 0.5], [q.call("arm_1"), PI, 0.5]]
			5:
				m.arms = [[q.call("arm_0"), -1.0, -1.0], [q.call("arm_1"), 1.0, -1.0]]
	FpSkin.dress(m.root, true)
	protos[type] = m
	return m


func _monsters(s: Dictionary) -> void:
	var en: PackedFloat32Array = s.en
	var seen := {}
	for k in range(0, en.size(), 8):
		if int(en[k + 3]) != v.zone:
			continue
		var type := int(en[k])
		var id := int(en[k + 7])
		var pos := Vector2(en[k + 1], en[k + 2])
		if int(en[k + 5]) == 1:
			# роет под землёй: видно только бугор и пыль
			put("ball", Vector3(pos.x, 0.0, pos.y), Vector3(0.45, 0.16, 0.45), Color(0.20, 0.15, 0.10))
			smoke(Vector3(pos.x, 0.25 + 0.1 * sin(t * 9.0 + id), pos.y), 0.4, Color(0.45, 0.36, 0.26, 0.5))
			continue
		seen[id] = true
		if not mobs.has(id) or mobs[id].type != type:
			if mobs.has(id):
				mobs[id].root.queue_free()
			var c := Rigs._clone(_proto(type))
			c["type"] = type
			mobs[id] = c
			add_child(c.root)
		var m: Dictionary = mobs[id]
		var boss: bool = Defs.ENEMIES[type].has("boss")
		var sc := 1.35 if boss else 1.0
		# вплотную отодвигаем модель от глаз, иначе видно её изнутри
		var off: Vector2 = pos - v.fp.eye2
		var room: float = 0.85 + Defs.ENEMIES[type].r * (1.7 if boss else 1.1)
		if off.length() < room:
			pos = v.fp.eye2 + (off.normalized() if off.length() > 0.01 else Vector2.RIGHT) * room
		var up := 0.75 + sin(t * 4.0 + id) * 0.12 if type == 5 else 0.0
		m.root.position = Vector3(pos.x, up, pos.y)
		m.root.rotation.y = -float(v.fdir.get(-id, 0.0))
		m.root.scale = Vector3.ONE * sc
		_walk(m, type, id)
		var raw := int(en[k + 6])
		var flag := raw % 5
		_tint(m.root, [Color(0, 0, 0, 0), Color(1, 1, 1, 0.55), Color(1.0, 0.45, 0.05, 0.35), Color(0.35, 0.75, 1.0, 0.40), Color(0, 0, 0, 0)][flag], m)
		var elite := raw / 10
		if elite > 0 or raw % 10 >= 5:
			var ac: Color = Defs.ELITE_COL[elite] if elite > 0 else Color(1.0, 0.75, 0.25)
			var r: float = (0.7 + Defs.ENEMIES[type].r) * (1.0 + 0.08 * sin(t * 6.0 + id))
			ring(pos, r, Color(ac.r, ac.g, ac.b, 0.9))
			glow(Vector3(pos.x, 0.15, pos.y), r * 1.1, Color(ac.r, ac.g, ac.b, 0.35))
	for id in mobs.keys():
		if not seen.has(id):
			mobs[id].root.queue_free()
			mobs.erase(id)


## Походка — та же, что у моделей в виде сверху
func _walk(m: Dictionary, type: int, id: int) -> void:
	var far := type - Rigs.CELLS.size()
	var k: float = Beasts.STEP[far] if far >= 0 else [16.0, 6.0, 9.0, 13.0, 9.0, 18.0, 5.0, 6.0, 9.0, 12.0, 6.0, 15.0, 4.5, 8.0, 5.0, 4.0, 4.5, 6.0, 3.0, 9.0, 3.6, 4.0][type]
	var ph := t * k + id
	if not m.has("y0"):
		m["y0"] = m.body.position.y
	m.body.position.y = m.y0 + absf(sin(ph * 0.5)) * (Beasts.BOB[far] if far >= 0 else 0.05)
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


# ------------------------------------------------------------------ вещи

func _near(p: Vector2) -> bool:
	return p.distance_to(v.fp.eye2) < 46.0


func _things(s: Dictionary) -> void:
	var it: PackedFloat32Array = s.it
	for k in range(0, it.size(), 4):
		var pos := Vector2(it[k + 1], it[k + 2])
		if int(it[k + 3]) != v.zone or not _near(pos):
			continue
		var kind := int(it[k])
		var big := kind == 15 or kind == 16 or kind == 14 or kind == Defs.CORE
		var n := _dyn("it%d_%.1f_%.1f" % [kind, pos.x, pos.y], func(): return find_model(kind))
		# вещи лежат на земле, каждая повёрнута по-своему
		n.position = Vector3(pos.x, 0.0, pos.y)
		n.rotation.y = pos.x * 7.0 + pos.y * 3.0
		n.scale = Vector3.ONE * (1.25 if big else 1.0)
		var col: Color = Defs.ITEM_COL[kind]
		glow(Vector3(pos.x, 0.10, pos.y), 0.55 if big else 0.34, Color(col.r, col.g, col.b, 0.22))
		glow(Vector3(pos.x, 0.62 + 0.05 * sin(t * 2.6 + pos.x), pos.y), 0.10, Color(col.r, col.g, col.b, 0.8))
	var st: PackedFloat32Array = s.st
	for k in range(0, st.size(), 7):
		if int(st[k + 3]) != v.zone:
			continue
		var pos := Vector2(st[k + 1], st[k + 2])
		var n := _prop("st%.1f_%.1f" % [pos.x, pos.y], ["barricade", "turret", "camp"][int(st[k])], pos)
		if int(st[k]) == 1:
			n.rotation.y = PI * 0.5 - st[k + 5]
		elif int(st[k]) == 2:
			_flame(Vector3(pos.x, 0.25, pos.y), 0.55, int(pos.x))
		if int(st[k]) != 2 and st[k + 4] < 0.99:
			smoke(Vector3(pos.x, 1.0 + fmod(t, 1.0) * 0.6, pos.y), 0.3, Color(0.2, 0.2, 0.2, 0.5 * (1.0 - st[k + 4])))
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	for k in range(0, ev.size(), 6):
		if int(ev[k + 3]) != v.zone:
			continue
		var kd := int(ev[k])
		var stt := ev[k + 4]
		var pn: String = View.SPOT[kd][0]
		if kd == Happen.TELE and stt >= 1.0:
			pn = "tele_on"
		elif kd == Happen.ALTAR and stt >= 1.0:
			pn = "altar_out"
		elif kd == Happen.SIREN and stt > 0.0 and stt < 1.0:
			pn = "siren_on" if int(t * 3.0) % 2 == 0 else "siren"
		var w: Vector2 = v._spot_pos(ev, k)
		if _near(w):
			_prop("ev%d" % int(ev[k + 5]) + str(kd), pn, w)
	if v.zone > 0:
		var gl := Gear.objs(v.game.bunkers[v.zone - 1])
		var gs := Gear.states(s, v.zone)
		for i in gl.size():
			var land := Ship.landed(gl[i], v.ship_state())
			var at := Gear.mid(gl[i])
			if land < 0.0 or not _near(at):
				continue
			var kind := Gear.model(gl[i], int(gs.get(i, 0)))
			var n := _dyn("g%d%s" % [i, kind], func():
				var q := Node3D.new()
				GearModels.build(q, kind)
				Rigs.bake(q)
				return q)
			n.position = Vector3(at.x, 4.0 * pow(1.0 - clampf(land, 0.0, 1.0), 2.0), at.y)
		if not v.forge().is_empty():
			_forge(s)
	for q in v.glow_tiles:
		if v.game.maps[v.zone].at(q.x, q.y) == Defs.T.FIRE:
			_flame(Vector3(q.x + 0.5, 0.1, q.y + 0.5), 0.6, q.x * 7 + q.y)


## Находка на земле: оружие лежит на боку, остальное — модели p_it*
func find_model(kind: int) -> Node3D:
	for w in Defs.WEAPONS.size():
		if Defs.WEAPONS[w].name == Defs.ITEM_NAMES[kind]:
			var r := Node3D.new()
			var g := gun(w, 0)
			g.rotation.x = PI * 0.5
			g.position = Vector3(-0.15, 0.08, 0)
			r.add_child(g)
			return r
	var m := "it%d" % (27 if kind > 27 and kind < Defs.CORE else kind)
	return _mesh("p_" + m) if FpTiles.has_prop(m) else FpTiles.kid(v.rigs.items_vp, kind).duplicate()


## Кабины лифтов: уезжают вниз и вверх вместе с пассажиром
func _cabins() -> void:
	for e in v.fp.tiles.entries():
		var c: Vector2i = e[0]
		if not FpTiles.is_lift(e[1]) or not _near(Vector2(c)):
			continue
		var n := _dyn("cab%d" % e[1], func(): return _mesh("lift"))
		n.position = Vector3(c.x + 0.5, 0.01 - v.fp.drop_of(v.lift_sh.get(Vector3i(c.x, c.y, v.zone), 0.0)), c.y + 0.2)


func _flame(at: Vector3, r: float, seed_: int) -> void:
	for i in 5:
		var a := fmod(t * 1.5 + i * 0.2 + seed_ * 0.37, 1.0)
		glow(at + Vector3(sin(i * 2.4 + t * 3.0) * 0.18 * r, a * 1.5 * r, cos(i * 1.7 + t * 2.0) * 0.18 * r), r * (0.75 - 0.55 * a), Color(1.0, 0.75 - 0.5 * a, 0.18, 0.75 * (1.0 - a)))


func _forge(s: Dictionary) -> void:
	var b: Dictionary = v.forge()
	var f := Forge.row(s, v.zone)
	var st := int(f[1]) if not f.is_empty() else 0
	var on := int(f[13]) if not f.is_empty() else 0
	for k in ForgeView.MODEL:
		var w := Forge.mid(b[k])
		if k != "at":
			_prop("fg" + k, ForgeView.MODEL[k], w)
			continue
		var kind := "forge_on" if st >= Forge.WORK else "forge"
		var n := _dyn("fg" + kind, func(): return FpTiles.kid(v.rigs.big_vp, Rigs.BIGS.find(kind)).duplicate())
		n.position = Vector3(w.x + (sin(t * 47.0) * 0.02 if st == Forge.WORK else 0.0), 0, w.y)
		if st == Forge.LOADED or st == Forge.WORK:
			var gn := _dyn("fgun%d" % int(f[2]), func(): return gun(int(f[2]), 0))
			gn.position = Vector3(w.x - 0.25, 1.05, w.y + 0.75)
		if st == Forge.WORK:
			_flame(Vector3(w.x, 0.6, w.y + 0.5), 0.6, 3)
	# желоба по полу к горну
	for q in [["cool", 2, Color(0.16, 0.50, 0.95)], ["lava", 1, Color(1.0, 0.36, 0.06)]]:
		var p := ForgeView._path(b, q[0])
		var fk := ForgeView._flow(v, q[1], on & (1 << q[1]) != 0)
		for i in p.size() - 1:
			var c := (p[i] + p[i + 1]) * 0.5
			var d := (p[i + 1] - p[i]).abs() + Vector2(0.45, 0.45)
			put("box", Vector3(c.x, 0.02, c.y), Vector3(d.x, 0.05, d.y), Color(0.10, 0.10, 0.11))
		var got := ForgeView._along(p, fk)
		for i in got.size() - 1:
			var c := (got[i] + got[i + 1]) * 0.5
			var d := (got[i + 1] - got[i]).abs() + Vector2(0.28, 0.28)
			put("box", Vector3(c.x, 0.035, c.y), Vector3(d.x, 0.05, d.y), q[2])
	var from := Forge.mid(b.wire) + Vector2(0.2, 0.2)
	if on & 1:
		_cable(from, Forge.mid(b.at) + Vector2(-1.2, 0.3), 0.6)
	elif st == Forge.WORK and int(f[11]) != 0:
		for p in s.pl:
			if int(p[Defs.P_ID]) == int(f[11]) and int(p[Defs.P_Z]) == v.zone:
				_cable(from, Vector2(p[Defs.P_X], p[Defs.P_Y]), 0.9)


func _cable(a: Vector2, b: Vector2, h: float) -> void:
	var was := Vector3(a.x, 0.8, a.y)
	for i in range(1, 13):
		var k := i / 12.0
		var q := a.lerp(b, k)
		var c := Vector3(q.x, lerpf(0.8, h, k) - sin(PI * k) * 0.55, q.y)
		rod(was, c, 0.03, Color(1.0, 0.62, 0.12))
		was = c


# ------------------------------------------------------------------ снаряды и эффекты

func _bullets(s: Dictionary) -> void:
	var bu: PackedFloat32Array = s.bu
	var age := 0.0
	if v.game.sim == null:
		age = minf(0.1, Time.get_ticks_msec() / 1000.0 - v.game.snap_time)
	for k in range(0, bu.size(), 6):
		if int(bu[k + 3]) != v.zone:
			continue
		var kind := int(bu[k])
		var vel := Vector2(bu[k + 4], bu[k + 5])
		var pos := Vector2(bu[k + 1], bu[k + 2]) + vel * age
		var at := Vector3(pos.x, GUN_Y, pos.y)
		var col: Color = v._bullet_col(kind)
		var dir := Vector3(vel.x, 0, vel.y).normalized()
		match kind:
			3, 10:
				glow(at, 0.32 + 0.15 * randf(), Color(1.0, 0.3 + 0.5 * randf(), 0.05, 0.7) if kind == 3 else Color(col.r, col.g, col.b, 0.7))
			15:
				ring(pos, 0.42, Color(0.75, 0.97, 1.0, 1.0), GUN_Y)
				glow(at, 0.55, Color(0.45, 0.90, 1.0, 0.35))
			17:
				var open := vel == Vector2.ZERO
				var r := 0.9 if open else 0.3
				put("ball", at, Vector3.ONE * r * 0.6, Color(0.02, 0.0, 0.05))
				for i in 3:
					put("ring", at, Vector3(r * (1.0 + i * 0.3), 1.0, r * (1.0 + i * 0.3)), Color(0.78, 0.45 + i * 0.1, 1.0, 0.8 - i * 0.2), Basis(Vector3(1, 0, i * 0.4).normalized(), 0.3 + t * (1.5 - i * 0.4)))
			20:
				var lies := vel == Vector2.ZERO
				var y := 0.08 if lies else 0.5
				put("box", Vector3(pos.x, y, pos.y), Vector3(0.42, 0.14, 0.42), Color(0.30, 0.33, 0.34))
				if not lies or fmod(t, 0.8) < 0.25:
					glow(Vector3(pos.x, y + 0.12, pos.y), 0.35, Color(1.0, 0.3, 0.15, 0.9))
			16:
				rod(at - dir * 0.9, at, 0.035, col)
				put("ball", at, Vector3.ONE * 0.07, col)
			_:
				var fat := 0.14 if kind in [4, 7, 8, 9, 11, 13, 14, 18, 19] else 0.055
				put("ball", at, Vector3.ONE * fat, col.lightened(0.3))
				glow(at, fat * 3.2, Color(col.r, col.g, col.b, 0.6))
				if vel.length() > 1.0:
					rod(at - dir * minf(1.1, vel.length() * 0.035), at, fat * 0.6, Color(col.r, col.g, col.b, 0.55))


func _fx() -> void:
	for e in v.game.fx:
		if int(e.get("z", -1)) != v.zone:
			continue
		var a: float = e.age
		var pos := Vector2(e.get("x", 0.0), e.get("y", 0.0))
		var at := Vector3(pos.x, GUN_Y, pos.y)
		match e.type:
			"flash":
				if a < 0.05 and pos.distance_to(v.fp.eye2) > 1.3:
					glow(at, 0.45, Color(1.0, 0.85, 0.45, 0.9))
			"hit", "spark":
				if a < 0.12:
					for i in 4:
						glow(at + Vector3(sin(i * 2.1 + e.x), cos(i * 1.7), sin(i * 3.3)) * a * 3.0, 0.10, Color(1.0, 0.9, 0.6, 1.0 - a / 0.12))
			"beam":
				var life := 0.08 if int(e.k) == 4 else (0.22 if int(e.k) == 11 else 0.35)
				if a < life:
					var c := Color(1.0, 0.25, 0.2) if int(e.k) == 4 else (Color(1.0, 0.92, 0.65) if int(e.k) == 11 else Color(0.5, 0.95, 1.0))
					c.a = 1.0 - a / life
					var from := at
					if pos.distance_to(v.fp.eye2) < 1.3:
						from = v.fp.muzzle()
					var to := Vector3(e.x1, GUN_Y, e.y1)
					rod(from, to, 0.02, Color(1, 1, 1, c.a))
					rod(from, to, 0.06, Color(c.r, c.g, c.b, c.a * 0.6))
					glow(to, 0.35, c)
			"boom":
				if a < 0.6:
					var r: float = e.r * minf(1.0, 0.35 + a / 0.35)
					var k := 1.0 - a / 0.6
					glow(Vector3(pos.x, 0.8, pos.y), r * 1.4, Color(1.0, 0.55 + 0.3 * k, 0.2, k))
					for i in 10:
						var d := Vector3(cos(i * 2.4), 0.35 + 0.5 * absf(sin(i * 1.3)), sin(i * 2.4)) * r * 0.75
						glow(Vector3(pos.x, 0.3, pos.y) + d, r * 0.35 * k + 0.1, Color(1.0, 0.4 + 0.3 * k, 0.1, k))
						smoke(Vector3(pos.x, 0.5 + a * 1.5, pos.y) + d * 0.9, r * 0.45, Color(0.16, 0.14, 0.13, 0.55 * k))
					ring(pos, e.r * a / 0.6, Color(1.0, 0.8, 0.5, k))
			"die":
				if a < 0.6:
					var c: Color = Defs.ENEMIES[int(e.t)].c
					for i in 12:
						var ang: float = i * 2.4 + e.x
						var up := 0.7 + (1.0 + 0.6 * sin(i * 1.9)) * a * 3.0 - 6.0 * a * a
						if up > 0.0:
							put("ball", Vector3(pos.x + cos(ang) * a * 2.6, up, pos.y + sin(ang) * a * 2.6), Vector3.ONE * 0.09 * (1.0 - a), c)
			"dust", "dash", "chip":
				var life := 0.4
				if a < life:
					var c := Color(0.7, 0.6, 0.45) if e.type != "dash" else Color(0.8, 0.9, 1.0)
					for i in 6:
						var ang := TAU * i / 6.0
						smoke(Vector3(pos.x + cos(ang) * (0.3 + a * 2.5), 0.3 + a, pos.y + sin(ang) * (0.3 + a * 2.5)), 0.28 + a * 0.5, Color(c.r, c.g, c.b, 0.45 * (1.0 - a / life)))
			"fell":
				if a < 0.9:
					var lc: Color = Color(0.45, 0.47, 0.48) if int(e.get("k", 0)) == 1 else View.FELL_COL[v._pl()]
					for i in 16:
						var ang := i * 2.4
						var up := 1.6 + 1.2 * sin(i * 1.3) + a * 1.5 - 5.0 * a * a
						if up > 0.05:
							put("box", Vector3(pos.x + cos(ang) * (0.4 + a * 1.6), up, pos.y + sin(ang) * (0.4 + a * 1.6)), Vector3.ONE * 0.16, lc.darkened(0.03 * (i % 6)), Basis(Vector3(1, 1, 0).normalized(), a * 9.0 + i))
			"acid":
				if a < e.l:
					var k := clampf((e.l - a) * 1.4, 0.0, 1.0)
					disc(pos, e.r * minf(1.0, a * 6.0), Color(0.34, 0.62, 0.06, 0.75 * k))
					for i in 5:
						var b := fmod(t * 0.9 + i * 0.21, 1.0)
						put("ball", Vector3(pos.x + cos(i * 2.4) * e.r * 0.6, b * 0.12, pos.y + sin(i * 2.4) * e.r * 0.6), Vector3.ONE * 0.09 * b, Color(0.75, 1.0, 0.30))
			"mark":
				if a < 1.7:
					var k := 1.0 - a / 1.7
					ring(pos, e.r, Color(1.0, 0.25, 0.12, 0.9))
					disc(pos, e.r * a / 1.7, Color(1.0, 0.30, 0.10, 0.25))
					var mp := Vector3(pos.x + k * 14.0, 0.4 + k * 34.0, pos.y - k * 6.0)
					glow(mp, 1.1, Color(1.0, 0.75, 0.35, 1.0))
					rod(mp, mp + Vector3(2.0, 4.8, -0.9), 0.22, Color(1.0, 0.5, 0.2, 0.6))
			"star":
				if a < e.l and a > e.l - 1.2:
					var sk: float = (e.l - a) / 1.2
					var mp := Vector3(pos.x + sk * 16.0, 0.4 + sk * 38.0, pos.y)
					ring(pos, 0.7, Color(0.55, 1.0, 0.95, 0.8))
					glow(mp, 1.0, Color(0.55, 1.0, 0.95, 1.0))
					rod(mp, mp + Vector3(2.6, 6.0, 0), 0.16, Color(0.55, 1.0, 0.95, 0.5))
			"warn":
				if a < e.l:
					ring(pos, e.r, Color(1.0, 0.25, 0.12, 0.65 + 0.35 * sin(a * 24.0)))
					disc(pos, e.r * a / e.l, Color(1.0, 0.22, 0.12, 0.25))
			"zap":
				if a < 0.16:
					var pp: PackedFloat32Array = e.p
					for i in range(0, pp.size() - 3, 2):
						var z0 := Vector3(pp[i], GUN_Y, pp[i + 1])
						var z1 := Vector3(pp[i + 2], GUN_Y, pp[i + 3])
						if i == 0 and Vector2(pp[0], pp[1]).distance_to(v.fp.eye2) < 1.3:
							z0 = v.fp.muzzle()
						var nn := maxi(3, int(z0.distance_to(z1) / 0.7))
						var was := z0
						for m in range(1, nn + 1):
							var q := z0.lerp(z1, float(m) / nn)
							if m < nn:
								q += Vector3(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25), randf_range(-0.25, 0.25))
							rod(was, q, 0.035, Color(0.75, 0.82, 1.0, 1.0 - a / 0.2))
							was = q
			"rope":
				if a < 0.35:
					rod(at, Vector3(e.x1, GUN_Y, e.y1), 0.03, Color(0.95, 0.80, 0.50, 1.0 - a / 0.35))
			"shout", "slash":
				var life := 0.34 if e.type == "shout" else 0.16
				if a < life:
					var k: float = a / life
					var c := Color(0.60, 0.88, 1.0) if e.type == "shout" else Color(0.45, 1.0, 0.75)
					var r: float = e.r * (clampf(k * 1.25, 0.1, 1.0) if e.type == "shout" else 0.85)
					var was := Vector3.ZERO
					for i in 13:
						var ang: float = e.a + (i / 12.0 - 0.5) * (1.1 if e.type == "shout" else 1.9)
						var q := Vector3(pos.x + cos(ang) * r, 1.1, pos.y + sin(ang) * r)
						if i > 0:
							rod(was, q, 0.05, Color(c.r, c.g, c.b, 1.0 - k))
						was = q
			"wave":
				if a < 0.35:
					ring(pos, 0.5 + a * 10.0, Color(0.4, 0.9, 1.0, 1.0 - a / 0.35), 0.5)
			"note":
				if a < 0.9:
					var nc: Color = View.SHROOM_COL[int(e.k)]
					glow(Vector3(pos.x, 1.4 + a * 1.6, pos.y), 0.35, Color(nc.r, nc.g, nc.b, 1.0 - a / 0.9))
					ring(pos, 0.6 + a * 2.6, Color(nc.r, nc.g, nc.b, 0.7 * (1.0 - a / 0.9)))


# ------------------------------------------------------------------ задания и ракета

func _quest(s: Dictionary) -> void:
	if v.zone != 0 or not v.game.world.has("quest") or v.game.world.quest.is_empty():
		return
	var q: Dictionary = s.cp.get("q", {})
	var qw: Dictionary = v.game.world.quest
	var ob: PackedFloat32Array = q.get("ob", PackedFloat32Array())
	var pl := v._pl()
	for i in range(0, ob.size(), 4):
		var pos := Vector2(ob[i + 1], ob[i + 2])
		if not _near(pos):
			continue
		var held := ob[i + 3] >= 1.0
		var key := "ob%d" % i
		match int(ob[i]):
			Quest.O_JELLY:
				_prop(key, "jelly", pos, 0.4 + sin(t * 1.8) * 0.2)
				ring(pos, 7.0, Color(0.45, 1.0, 0.95, 0.5))
			Quest.O_ROD: _prop(key, "pearl" if pl == 5 else "rod", pos, 1.0 if held else 0.0)
			Quest.O_ICE: _prop(key, "heart_ice", pos, 0.2 + sin(t * 3.0) * 0.1)
			Quest.O_FIRE: _prop(key, "spark" if pl == 4 else "heart_fire", pos, 1.0 if held else 0.6 + sin(t * 3.0) * 0.1)
			Quest.O_SPROUT:
				_prop(key, "sprout", pos, absf(sin(t * 7.0)) * 0.15)
				ring(pos, 5.0, Color(0.80, 0.55, 1.0, 0.5))
			Quest.O_CHARGE: ring(pos, 11.0, Color(0.45, 1.0, 0.65, 0.6))
	var mi: PackedByteArray = q.get("mi", PackedByteArray())
	for i in qw.get("mirrors", []).size():
		var c: Vector2i = qw.mirrors[i]
		if _near(Vector2(c)):
			_prop("mi%d" % i, "mirror1" if i < mi.size() and mi[i] == 1 else "mirror0", Vector2(c) + Vector2(0.5, 0.5))
	for i in qw.get("shrooms", []).size():
		var c := Vector2(qw.shrooms[i]) + Vector2(0.5, 0.5)
		if not _near(c):
			continue
		_prop("sh%d" % i, "shroom", c)
		var lit := false
		for k in range(0, ob.size(), 4):
			lit = lit or (int(ob[k]) == Quest.O_LIT and int(ob[k + 3]) == i)
		var sc: Color = View.SHROOM_COL[mini(i, 3)]
		glow(Vector3(c.x, 1.2, c.y), 1.3 if lit else 0.7, Color(sc.r, sc.g, sc.b, 0.8 if lit else 0.35))
	if pl == 2 and q.has("mi") and int(q.s) == 0 and not q.d:
		# луч храма идёт от зеркала к зеркалу
		var pts := Quest.trace(v.game.maps[0], qw.temple, qw.mirrors, q.mi)
		for i in pts.size() - 1:
			var a := Vector3(pts[i].x + 0.5, 0.95, pts[i].y + 0.5)
			var b := Vector3(pts[i + 1].x + 0.5, 0.95, pts[i + 1].y + 0.5)
			rod(a, b, 0.03, Color(1.0, 0.96, 0.80, 1.0))
			rod(a, b, 0.10 + 0.02 * sin(t * 21.0), Color(1.0, 0.55, 0.20, 0.5))


## Ракета одна на оба вида: берём её узлы к себе и отдаём обратно
func _rocket(s: Dictionary) -> void:
	var pad := Vector2(v.game.world.pad) + Vector2(0.5, 0.5)
	var c: Dictionary = s.cp
	if pad.distance_to(v.fp.eye2) > 60.0:
		return
	var livery := 0
	for q in s.pl:
		if int(q[Defs.P_ID]) == 1:
			livery = Defs.look_of(int(q[Defs.P_LOOK]), "rocket")
	var liv: int = v.rigs.rocket_liv
	v.rigs.rocket_tex(c.pr, int(c.st), livery)
	v.rigs.rocket_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if liv != livery or not rocket_here:
		rocket_here = true
		for k in ["root", "tower"]:
			v.rigs.rocket[k].reparent(self, false)
	var up := 0.0
	if int(c.st) == 4:
		var k := clampf(6.0 - float(c.cd), 0.0, 6.0)
		up = k * k * 1.6
	elif int(c.st) == 3:
		up = randf() * 0.05
	for k in ["root", "tower"]:
		v.rigs.rocket[k].scale = Vector3.ONE * 1.5
		v.rigs.rocket[k].position = Vector3(pad.x, up if k == "root" else 0.0, pad.y)
	if int(c.st) >= 3:
		for i in 60:
			var k := fmod(t * (0.35 + 0.006 * (i % 40)) + i * 0.137, 1.0)
			var d := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (1.0 + 8.0 * k)
			var hot := clampf(0.5 - k * 1.6, 0.0, 0.5) * 2.0
			smoke(Vector3(pad.x, 0.5 + k * 1.8, pad.y) + d, 1.0 + 1.8 * k, Color(0.62, 0.62, 0.65, 0.6 * (1.0 - k)).lerp(Color(1.0, 0.6, 0.25, 0.8), hot))
		glow(Vector3(pad.x, up + 0.6, pad.y), 3.5, Color(1.0, 0.65, 0.3, 0.9))


func give_rocket_back() -> void:
	if not rocket_here:
		return
	rocket_here = false
	for k in ["root", "tower"]:
		var n: Node3D = v.rigs.rocket[k]
		n.reparent(v.rigs.rocket_vp, false)
		n.scale = Vector3.ONE
		n.position = Vector3.ZERO
