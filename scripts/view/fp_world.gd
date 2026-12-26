class_name FpWorld
extends Node3D
## Вид от первого лица (проба): обычная 3D-картинка без символов. Правила игры те же, меняется только то,
## как мир нарисован и как прицел и ходьба зависят от взгляда. Включается в настройках.

const EYE := 1.62
const LIGHTS := 18
const FOV := 74.0
# небо днём: зенит, горизонт, цвет соседней планеты
const SKY := [[Color(0.10, 0.26, 0.42), Color(0.52, 0.68, 0.70), Color(0.95, 0.72, 0.50)], [Color(0.22, 0.38, 0.62), Color(0.74, 0.84, 0.94), Color(0.55, 0.80, 1.0)],
	[Color(0.16, 0.06, 0.06), Color(0.55, 0.24, 0.14), Color(1.0, 0.45, 0.20)], [Color(0.16, 0.10, 0.30), Color(0.52, 0.38, 0.62), Color(0.55, 1.0, 0.80)],
	[Color(0.05, 0.07, 0.18), Color(0.28, 0.34, 0.54), Color(0.50, 0.75, 1.0)], [Color(0.01, 0.10, 0.18), Color(0.05, 0.30, 0.36), Color(0.35, 0.95, 0.90)],
	[Color(0.22, 0.04, 0.07), Color(0.60, 0.24, 0.22), Color(1.0, 0.55, 0.45)]]
const SUN := Vector3(-0.50, 0.62, 0.42)

var v: View
var on := false
var yaw := 0.0
var pitch := -0.06
var eye2 := Vector2.ZERO      # где стоят глаза на карте
var eye_id := -1              # чьими глазами смотрим
var outside := false          # камера снаружи: пуск ракеты
var tiles: FpTiles
var act: FpActors
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var torch: SpotLight3D
var bulbs: Array = []
var spots: Array = []
var sky: MeshInstance3D
var sky_m: ShaderMaterial
var air: CPUParticles3D
var hands: Node3D             # руки с оружием перед камерой
var hold: Node3D
var hands_key := ""
var tip: Sprite3D
var kick := 0.0
var walk := 0.0
var bob := 0.0
var h_now := EYE
var shaft3: Node3D
var ribs: MultiMeshInstance3D
var cab: Node3D
var ladder: Node3D
var shaft_kind := -1
var ladder_near := false       # ближний вход — лестница, а не лифт
var grade: ColorRect          # зерно, тёмные края, цвет: последний слой 3D-картинки
var grade_m: ShaderMaterial
var ao: MeshInstance3D
var dust: CPUParticles3D       # пылинки в луче фонаря


var warm_vp: SubViewport      # крошечный кадр: видеокарта заранее знакомится с моделями и шейдерами
var warm_cam: Camera3D
var warm := -1                # шаг подготовки: -1 — готово
var queue: PackedStringArray = []
var held: Array = []          # модели держим в памяти, чтобы первая встреча с монстром не подвешивала игру

const WARM := 17


func _init(view: View) -> void:
	v = view


func _ready() -> void:
	tiles = FpTiles.new(v)
	act = FpActors.new(v)
	add_child(tiles)
	add_child(act)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.04
	cam.far = 130.0
	cam.environment = env
	add_child(cam)
	sun = DirectionalLight3D.new()
	sun.look_at_from_position(SUN * 10.0, Vector3.ZERO)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(4, 5, -6), Vector3.ZERO)
	add_child(fill)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.visible = false
		l.omni_attenuation = 1.1
		l.light_specular = 0.25
		add_child(l)
		bulbs.append(l)
	torch = SpotLight3D.new()
	torch.spot_angle = 34.0
	torch.spot_range = 30.0
	torch.spot_attenuation = 0.55
	torch.spot_angle_attenuation = 1.4
	torch.light_color = Color(1.0, 0.95, 0.82)
	torch.position = Vector3(0.30, -0.26, 0.05)
	torch.light_specular = 0.6
	torch.light_cull_mask = 1              # руки на втором слое: фонарь и свет скафандра их не слепят
	cam.add_child(torch)
	for i in 3:
		var l: SpotLight3D = torch.duplicate()
		add_child(l)
		spots.append(l)
	torch.shadow_enabled = true           # тени от фонаря: предметы отбрасывают их на стены
	torch.shadow_bias = 0.45
	torch.shadow_normal_bias = 5.0
	torch.shadow_blur = 1.6
	sky = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 110.0
	sm.height = 220.0
	sm.radial_segments = 32
	sm.rings = 16
	sky.mesh = sm
	sky_m = ShaderMaterial.new()
	sky_m.shader = load("res://shaders/fp_sky.gdshader")
	sky.material_override = sky_m
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	hands = Node3D.new()
	# руки втрое меньше и втрое ближе: на экране то же самое, но не протыкают стены
	hands.scale = Vector3.ONE * 0.34
	cam.add_child(hands)
	_make_air()
	_make_shaft()
	_make_dust()
	ao = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	ao.mesh = q
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/fp_ao.gdshader")
	am.render_priority = -120               # раньше дыма, огня и прочего прозрачного
	ao.material_override = am
	ao.extra_cull_margin = 16384.0
	ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ao.position = Vector3(0, 0, -1)
	cam.add_child(ao)
	grade = ColorRect.new()
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.show_behind_parent = true
	grade_m = ShaderMaterial.new()
	grade_m.shader = load("res://shaders/fp_grade.gdshader")
	grade.material = grade_m
	v.add_child(grade)
	v.move_child(grade, 0)


# ------------------------------------------------------------------ включение

func set_on(yes: bool) -> void:
	if on == yes:
		return
	on = yes
	visible = yes
	grade.visible = yes
	var root := get_viewport()
	if yes:
		# тень от фонаря одна — отдаём ей целую четверть карты с полной точностью, иначе дальние стены рябят
		root.positional_shadow_atlas_size = 4096
		root.positional_shadow_atlas_16_bits = false
		root.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	root.msaa_3d = Viewport.MSAA_2X if yes else Viewport.MSAA_DISABLED
	if not yes:
		root.scaling_3d_scale = 1.0
	# карта теней 4096 вдвое роняла скорость на слабой видеокарте; виду сверху возвращаем как было
	RenderingServer.directional_shadow_atlas_set_size(2048 if yes else 4096, true)
	cam.current = yes
	if yes:
		if not v.me.is_empty():
			yaw = (v.game.local_aim - Vector2(v.me[Defs.P_X], v.me[Defs.P_Y])).angle()
		if tiles.zone != v.zone:
			tiles.set_zone(v.zone)
		tiles.tick(v.cam, true)
	else:
		act.clear()
		warm = -1


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if on and get_viewport():
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().scaling_3d_scale = 1.0
		RenderingServer.directional_shadow_atlas_set_size(4096, true)


func look(rel: Vector2) -> void:
	var k := 0.0022 * float(Settings.data.look)
	yaw = wrapf(yaw + rel.x * k, -PI, PI)
	pitch = clampf(pitch - rel.y * k, -1.35, 1.35)


## Ходьба относительно взгляда: W — туда, куда смотришь
func steer(mv: Vector2) -> Vector2:
	return Vector2(-mv.y, mv.x).rotated(yaw)


## Точка на земле, в которую смотрит перекрестие: туда летят пули, туда встаёт стена
func aim_point() -> Vector2:
	var far := 14.0
	if pitch < -0.02:
		far = clampf(EYE / tan(-pitch), 1.0, 14.0)
	var p := eye2
	if not v.me.is_empty():
		p = Vector2(v.me[Defs.P_X], v.me[Defs.P_Y])
	return p + Vector2.from_angle(yaw) * far


## Точка мира на высоте h -> место на экране. То, что за спиной, уезжает далеко за край в свою сторону
func project(w: Vector2, h: float) -> Vector2:
	var q := cam.global_transform.affine_inverse() * Vector3(w.x, h, w.y)
	var s := v.size
	if q.z > -0.12:
		return s * 0.5 + Vector2(signf(q.x) if absf(q.x) > 0.01 else 1.0, 0.12).normalized() * 6000.0
	var f := 1.0 / tan(deg_to_rad(cam.fov) * 0.5)
	return s * 0.5 + Vector2(q.x * f * s.y / s.x, -q.y * f) / -q.z * s * 0.5


## Дуло в мире: оттуда выходят лучи
func muzzle() -> Vector3:
	return cam.global_transform * Vector3(0.10, -0.10, -0.55)


## Насколько платформа лифта ушла вниз под пассажиром
func lift_drop(p: Array) -> float:
	return drop_of(v._shift_of(float(p[Defs.P_LIFT])))


## Сдвиг из вида сверху -> метры: наверху кабина тонет в колодце, внизу уходит в потолок
static func drop_of(sh: float) -> float:
	return sh / 56.0 * 4.2 if sh > 0.0 else sh / 128.0 * 6.0


## Во время поездки глаза не вылезают за стенки колодца
func _in_well(who: Array) -> void:
	var l := float(who[Defs.P_LIFT])
	if l == 0.0:
		return
	var best := Rect2()
	var idx := -1
	for e in tiles.entries():
		var h := FpTiles.hole_of(e[0], e[1])
		if idx < 0 or h.get_center().distance_to(eye2) < best.get_center().distance_to(eye2):
			best = h
			idx = e[1]
	if idx < 0:
		return
	ladder_near = not FpTiles.is_lift(idx)
	var in_ := best.grow(-0.42)
	var to := Vector2(clampf(eye2.x, in_.position.x, in_.end.x), clampf(eye2.y, in_.position.y, in_.end.y))
	var k := 1.0 - absf(l) / Sim.LIFT_T
	eye2 = eye2.lerp(to, smoothstep(0.0, 0.07, k) * (1.0 - smoothstep(0.93, 1.0, k)))


# ------------------------------------------------------------------ кадр

## Первый кадр игры: строим мир вокруг игрока, даже если смотрим сверху
func prepare() -> void:
	visible = false
	grade.visible = false
	tiles.set_zone(v.zone)
	tiles.tick(v.cam, true)
	warm = 0


## Вид сверху: 3D спит, только догружает модели и заканчивает подготовку
func idle() -> void:
	_load_more()
	if warm < 0:
		return
	if tiles.zone != v.zone or v.shaft.on:
		warm = -1
		visible = false
		act.clear()
		return
	visible = true                # камера 3D выключена, на экране ничего не появится
	eye2 = v.cam
	_warm_step(v.game.snap)
	if warm < 0:
		visible = false
		act.clear()


## Модели грузятся в фоне по одной
func _load_more() -> void:
	if queue.is_empty():
		return
	var st := ResourceLoader.load_threaded_get_status(queue[0])
	if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(queue[0])
	elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		held.append(ResourceLoader.load_threaded_get(queue[0]))
		queue.remove_at(0)


## Один шаг подготовки за кадр: сначала куски мира, потом жильцы, потом маленькие снимки во все стороны
func _warm_step(s: Dictionary) -> void:
	if warm < 0 or tiles.tick(eye2, false, 4000) > 0:
		return
	if warm == 0:
		act.tick(0.0)
	else:
		_light(s)
		if warm % 2 == 1:
			warm_cam.environment = env.duplicate()
			warm_cam.position = Vector3(eye2.x, EYE, eye2.y)
			warm_cam.rotation = Vector3(-0.1, (warm / 2) * PI / 4.0, 0)
			warm_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	warm += 1
	if warm >= WARM:
		warm = -1


func tick(dt: float) -> void:
	var s: Dictionary = v.game.snap
	if s.is_empty():
		return
	if tiles.zone != v.zone:
		var t0 := Time.get_ticks_usec()
		act.clear()
		tiles.set_zone(v.zone)
		if v.shaft.on:
			warm = 0              # едем: мир внизу строится по кусочку, пока вокруг стенки шахты
		else:
			tiles.tick(v.cam, true)
		if Net.debug.has("trace"):
			print("  зона ", Time.get_ticks_usec() - t0)
	grade.size = v.size
	get_viewport().scaling_3d_scale = clampf(float(Settings.data.res3d), 0.4, 1.0)
	v._update_lifts(s)
	_load_more()
	_camera(s, dt)
	if v.shaft.on:
		_warm_step(s)
	else:
		warm = -1
	_shaft(dt)
	sky.visible = v.zone == 0 and not v.shaft.on
	air.emitting = sky.visible and v._pl() > 0
	air.visible = air.emitting
	if v.shaft.on:
		return
	var t0 := Time.get_ticks_usec()
	tiles.tick(eye2)
	var t1 := Time.get_ticks_usec()
	act.tick(dt)
	var t2 := Time.get_ticks_usec()
	_light(s)
	_hands(dt)
	if Net.debug.has("trace") and Time.get_ticks_usec() - t0 > 9000:
		print("  3D: куски %d жильцы %d свет %d" % [t1 - t0, t2 - t1, Time.get_ticks_usec() - t2])


func _camera(s: Dictionary, dt: float) -> void:
	var who: Array = v.me
	if who.is_empty() or int(who[Defs.P_ST]) == 2:
		for p in s.pl:
			if int(p[Defs.P_ST]) != 2:
				who = p
				break
	if who.is_empty():
		return
	eye_id = int(who[Defs.P_ID])
	eye2 = Vector2(who[Defs.P_X], who[Defs.P_Y])
	_in_well(who)
	if v.game.bot or eye_id != v.game.my_id:
		# бот и чужие глаза: смотрим, куда целится он
		var a := Vector2(who[Defs.P_AX], who[Defs.P_AY]) - eye2
		yaw = Rigs._turn(yaw, a.angle(), minf(1.0, dt * 8.0))
	if Net.debug.has("yaw"):
		yaw = deg_to_rad(float(Net.debug.yaw))
	if Net.debug.has("pitch"):
		pitch = deg_to_rad(float(Net.debug.pitch))
	var mv: Vector2 = v.moving.get(eye_id, Vector2.ZERO)
	var spd := clampf(mv.length() / 5.6, 0.0, 1.3)
	walk += dt * 10.5 * spd
	bob = lerpf(bob, minf(spd, 1.0), minf(1.0, dt * 9.0))
	var down := int(who[Defs.P_ST]) == 1
	h_now = lerpf(h_now, 0.45 if down else EYE, minf(1.0, dt * 6.0))
	var lk: float = who[Defs.P_LEAP]
	var y := h_now + (sin(PI * lk) * 1.6 if lk > 0.0 else 0.0) + absf(sin(walk)) * 0.055 * bob - lift_drop(who)
	outside = int(s.cp.get("st", 0)) == 4 and v.zone == 0
	if outside:
		# ракету провожаем взглядом со стороны
		var pad := Vector2(v.game.world.pad) + Vector2(0.5, 0.5)
		var k := clampf(6.0 - float(s.cp.cd), 0.0, 6.0)
		eye2 = pad + Vector2(9.0, 13.0)
		cam.position = Vector3(eye2.x, 2.2, eye2.y)
		cam.look_at(Vector3(pad.x, 4.0 + k * k * 1.6, pad.y))
	else:
		cam.position = Vector3(eye2.x, y, eye2.y)
		cam.rotation = Vector3(pitch, -yaw - PI * 0.5, sin(walk) * 0.004 * bob + (0.5 if down else 0.0))
	if v.shake > 0.05 and Settings.data.shake:
		cam.h_offset = randf_range(-1, 1) * minf(v.shake, 6.0) * 0.012
		cam.v_offset = randf_range(-1, 1) * minf(v.shake, 6.0) * 0.012
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	cam.fov = lerpf(cam.fov, FOV + (9.0 if int(who[Defs.P_FL]) & 2 else 0.0), minf(1.0, dt * 10.0))
	sky.position = cam.position


## Свет: цвет и сила — те же, что у вида сверху, только лампы настоящие
func _light(s: Dictionary) -> void:
	var a: Color = v.amb
	var lum := maxf(a.r, maxf(a.g, a.b))
	var hue := a / maxf(0.01, lum)
	var day := smoothstep(0.55, 1.05, lum)
	var pl := v._pl()
	if v.zone == 0:
		var q: Array = SKY[pl]
		var storm := clampf(float(s.cp.we), 0.0, 1.0)
		var top: Color = (q[0] as Color) * lerpf(0.12, 1.0, day)
		var low: Color = (q[1] as Color) * lerpf(0.16, 1.0, day)
		low = low.lerp(Color(hue.r, hue.g, hue.b) * lum * 0.7, 0.35)
		sky_m.set_shader_parameter("top", Vector3(top.r, top.g, top.b))
		sky_m.set_shader_parameter("low", Vector3(low.r, low.g, low.b))
		sky_m.set_shader_parameter("orb", Vector3(q[2].r, q[2].g, q[2].b) * lerpf(0.5, 0.9, day))
		sky_m.set_shader_parameter("sun_dir", SUN.normalized())
		sky_m.set_shader_parameter("sun", day * (1.0 - storm) * (0.0 if pl == 5 else 1.0))
		sky_m.set_shader_parameter("stars", (1.0 - day) * (0.0 if pl == 5 else 1.0))
		env.background_color = low
		# туман плотнее и темнее: ночью виден только круг фонаря
		var fg := low * lerpf(0.30, 0.62, day) + top * lerpf(0.20, 0.30, day)
		env.fog_light_color = fg.linear_to_srgb()
		tiles.floor_m.set_shader_parameter("sky_col", Vector3(low.r, low.g, low.b))
		tiles.floor_m.set_shader_parameter("tint", Vector3.ONE)
		env.fog_light_energy = 1.0
		env.fog_depth_begin = lerpf(lerpf(3.0, 7.0, day), 2.0, storm)
		env.fog_depth_end = lerpf(lerpf(34.0, 46.0, day), 20.0, storm)
		env.ambient_light_color = Color(hue.r, hue.g, hue.b).lerp(low.linear_to_srgb(), 0.3)
		env.ambient_light_energy = lerpf(0.13, 0.50, day) + 0.10 * float(Settings.data.night) * (1.0 - day)
		sun.visible = true
		sun.shadow_enabled = day > 0.15      # ночью тени даёт фонарь
		sun.light_color = Color(1.0, 0.93, 0.80).lerp(Color(hue.r, hue.g, hue.b), 0.55)
		sun.light_energy = lerpf(0.10, 1.15 if pl == 1 else 1.7, day) * (1.0 - 0.6 * storm)
		fill.visible = true
		fill.light_color = Color(0.55, 0.75, 1.0)
		fill.light_energy = lerpf(0.02, 0.20, day)
	else:
		env.background_color = Color(0.004, 0.005, 0.008)
		env.fog_light_color = Color(0.035, 0.04, 0.045).lerp(Color(0.10, 0.11, 0.115), smoothstep(0.35, 0.65, lum))
		tiles.floor_m.set_shader_parameter("sky_col", Vector3(0.02, 0.022, 0.026))
		env.fog_light_energy = 1.0
		env.fog_depth_begin = 2.0
		env.fog_depth_end = 30.0
		env.ambient_light_color = Color(hue.r, hue.g, hue.b)
		env.ambient_light_energy = (0.30 if v.game.is_ship() else 0.03) + 0.44 * lum * lum + 0.05 * float(Settings.data.night)
		sun.visible = false
		fill.visible = true
		fill.light_color = Color(0.7, 0.8, 1.0)
		fill.light_energy = 0.05 * lum
	torch.visible = false
	for l in spots:
		l.visible = false
	var list: Array = []
	var ns := 0
	for i in v.lights.size():
		var L: Array = v.lights[i]
		var d: float = (L[0] as Vector2).distance_to(eye2)
		if L[4] > 0.0:
			# фонарик: свой — от глаз, чужой — от его груди
			if d < 0.3:
				torch.visible = true
				torch.light_energy = 8.0 if v.zone > 0 else 11.0
			elif ns < spots.size():
				spots[ns].visible = true
				spots[ns].light_energy = 4.0
				spots[ns].look_at_from_position(Vector3(L[0].x, 1.35, L[0].y), Vector3(L[0].x + L[3].x, 1.30, L[0].y + L[3].y))
				ns += 1
			continue
		if d - L[1] < 26.0:
			list.append([d - L[1] * 1.5, L])
	list.sort_custom(func(p, q): return p[0] < q[0])
	for i in LIGHTS:
		var b: OmniLight3D = bulbs[i]
		b.visible = i < list.size()
		if not b.visible:
			continue
		var L: Array = list[i][1]
		var c: Color = L[2]
		var m := maxf(0.01, maxf(c.r, maxf(c.g, c.b)))
		b.light_color = Color(c.r / m, c.g / m, c.b / m)
		b.light_energy = m * (2.4 if d_of(L) > 0.3 else 0.35)      # свет самого скафандра — еле-еле
		b.omni_range = L[1] * 1.25
		b.light_cull_mask = 1 if (L[0] as Vector2).distance_to(eye2) < 0.3 else 3
		b.position = Vector3(L[0].x, 1.5 if L[1] < 6.0 else 2.1, L[0].y)


	grade_m.set_shader_parameter("night", 1.0 - day if v.zone == 0 else 0.7)
	grade_m.set_shader_parameter("grain", float(Settings.data.grain) * 1.6)
	var hp := 1.0
	if not v.me.is_empty():
		hp = clampf(float(v.me[Defs.P_HP]) / float(v.me[Defs.P_MHP]), 0.0, 1.0)
	grade_m.set_shader_parameter("hurt", smoothstep(0.45, 0.05, hp) * (0.75 + 0.25 * sin(v.t * 5.0)))
	dust.visible = torch.visible
	if Net.debug.has("off"):            # замер: что сколько стоит
		var o: String = Net.debug.off
		if o.contains("f"):
			torch.shadow_enabled = false
		if o.contains("b"):
			torch.shadow_bias = 1.2
			torch.shadow_normal_bias = 8.0
		if o.contains("s"):
			sun.shadow_enabled = false
		ao.visible = not o.contains("a")
		grade.visible = not o.contains("g")
		if o.contains("l"):
			for b in bulbs:
				b.visible = false
		if o.contains("w"):
			env.glow_enabled = false
		if o.contains("t"):
			tiles.visible = false
		if o.contains("m"):
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED


func d_of(L: Array) -> float:
	return (L[0] as Vector2).distance_to(eye2)


func _make_dust() -> void:
	dust = CPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 7.0
	dust.preprocess = 7.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.0, 1.6, 3.5)
	dust.position = Vector3(0, 0, -5.0)
	dust.gravity = Vector3.ZERO
	dust.spread = 180.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.14
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.012
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.97, 0.9, 0.28)
	m.albedo_texture = act.spark
	q.material = m
	dust.mesh = q
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(dust)


# ------------------------------------------------------------------ руки и оружие

func _hands(dt: float) -> void:
	var me: Array = v.me
	hands.visible = not me.is_empty() and int(me[Defs.P_ST]) == 0 and eye_id == v.game.my_id and not outside
	if hands.visible and float(me[Defs.P_LIFT]) != 0.0 and ladder_near:
		hands.visible = false          # на лестнице руки заняты
	if not hands.visible:
		return
	var w := int(me[Defs.P_W])
	var skin := Defs.look_of(int(me[Defs.P_LOOK]), "gun")
	var key := "%d|%d|%d|%d" % [w, skin, int(me[Defs.P_COL]), int(me[Defs.P_LOOK]) & 0xFFFF]
	if key != hands_key:
		hands_key = key
		if hold:
			hold.queue_free()
		hold = Node3D.new()
		hold.rotation.y = PI * 0.5          # модели смотрят по +X, камера — по −Z
		hands.add_child(hold)
		var h: Node3D = (load("res://models/hands.glb") as PackedScene).instantiate()
		FpActors._paint(h, FpActors.suit_paint(me))
		FpSkin.dress(h, false, 1.4)
		hold.add_child(h)
		var g := FpActors.gun(w, skin)
		hold.add_child(g)
		for q in hold.find_children("*", "GeometryInstance3D", true, false):
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.layers = 2
		if tip == null:
			tip = Sprite3D.new()
			tip.texture = act.spark
			tip.pixel_size = 0.0045
			tip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tip.modulate = Color(1.0, 0.85, 0.5)
			cam.add_child(tip)
		kick = -1.0                          # новое оружие поднимается снизу
	var fired: bool = v.fired.get(v.game.my_id, false)
	if fired:
		kick = 1.0
	kick = lerpf(kick, 0.0, minf(1.0, dt * (13.0 if kick > 0.0 else 7.0)))
	tip.visible = fired
	tip.position = Vector3(0.095, -0.075, -0.42)
	tip.rotation.z = randf() * TAU
	var back := maxf(0.0, kick)
	var low := maxf(0.0, -kick)
	var sx := sin(walk) * 0.012 * bob
	var sy := -absf(cos(walk)) * 0.012 * bob + sin(v.t * 1.8) * 0.0015
	hands.position = Vector3(0.115 + sx, -0.118 + sy - low * 0.16, -0.155 + back * 0.030)
	hands.rotation = Vector3(back * 0.07 - low * 0.9, 0.035, 0.0)


# ------------------------------------------------------------------ воздух: снег, пепел, споры, пузыри

func _make_air() -> void:
	air = CPUParticles3D.new()
	var pl := v._pl()
	air.amount = [1, 260, 150, 130, 70, 150, 130][pl]
	air.lifetime = 5.0
	air.preprocess = 4.0
	air.local_coords = false
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.emission_box_extents = Vector3(13, 5, 13)
	air.direction = [Vector3.DOWN, Vector3(-0.4, -1, 0.2), Vector3(0.3, 1, 0), Vector3(0.2, 0.4, 0.3), Vector3(1, 0.2, 0), Vector3(0.1, 1, 0), Vector3(1, 0.2, 0.4)][pl]
	air.spread = 35.0
	air.gravity = Vector3.ZERO
	air.initial_velocity_min = 0.3
	air.initial_velocity_max = [0.0, 1.6, 0.9, 0.4, 2.0, 0.8, 0.5][pl]
	var q := QuadMesh.new()
	q.size = Vector2.ONE * [0.03, 0.045, 0.035, 0.05, 0.03, 0.05, 0.05][pl]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = [Color.WHITE, Color(0.92, 0.96, 1.0, 0.85), Color(1.0, 0.50, 0.15, 0.9), Color(0.50, 1.0, 0.78, 0.8), Color(0.65, 0.92, 1.0, 0.9), Color(0.65, 1.0, 0.98, 0.45), Color(0.95, 0.30, 0.28, 0.6)][pl]
	q.material = m
	air.mesh = q
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(air)


# ------------------------------------------------------------------ поездка вниз и вверх

func _make_shaft() -> void:
	warm_vp = SubViewport.new()
	warm_vp.size = Vector2i(128, 72)
	warm_vp.msaa_3d = Viewport.MSAA_2X
	warm_vp.positional_shadow_atlas_size = 512
	warm_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(warm_vp)
	warm_cam = Camera3D.new()
	warm_cam.fov = 100.0
	warm_cam.far = 60.0
	warm_vp.add_child(warm_cam)
	for f in ResourceLoader.list_directory("res://models"):
		if f.ends_with(".glb"):
			queue.append("res://models/" + f)
	shaft3 = Node3D.new()
	shaft3.position = Vector3(0, 400, 0)
	shaft3.visible = false
	add_child(shaft3)
	# кольца тюбинга бегут мимо кабины
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = FpTiles.mesh_of("wall")
	mm.instance_count = 4 * 5 * 9
	var n := 0
	for r in 9:
		for sd in 4:
			for k in 5:
				var b := Basis(Vector3.UP, sd * PI * 0.5)
				# кусок стены смотрит внутрь шахты
				mm.set_instance_transform(n, Transform3D(b, b * Vector3((k - 2) * 1.0, (r - 4) * 2.7, -2.5)))
				mm.set_instance_color(n, Color.WHITE)
				n += 1
	ribs = MultiMeshInstance3D.new()
	ribs.multimesh = mm
	ribs.material_override = tiles.paint
	shaft3.add_child(ribs)
	cab = MeshInstance3D.new()
	(cab as MeshInstance3D).mesh = FpTiles.mesh_of("lift")
	(cab as MeshInstance3D).material_override = tiles.paint
	shaft3.add_child(cab)
	ladder = Node3D.new()
	shaft3.add_child(ladder)
	var yellow := Rigs.mat(Color(0.90, 0.66, 0.16), 0.0, 0.7)
	for x in [-0.28, 0.28]:
		Rigs.box(ladder, Vector3(x, 0, -0.62), Vector3(0.07, 26, 0.07), yellow)
	for i in 80:
		Rigs.box(ladder, Vector3(0, -12.0 + i * 0.3, -0.62), Vector3(0.56, 0.045, 0.045), Rigs.mat(Color(0.42, 0.46, 0.50), 0.0, 0.5, 0.4))
	FpSkin.dress(ladder)
	var lamp := OmniLight3D.new()
	lamp.name = "lamp"
	lamp.position = Vector3(0, 2.3, 0)
	lamp.omni_range = 7.0
	lamp.light_energy = 1.5
	lamp.light_color = Color(1.0, 0.86, 0.62)
	shaft3.add_child(lamp)
	for i in 2:
		var q := OmniLight3D.new()
		q.name = "pass%d" % i
		q.omni_range = 6.0
		q.light_energy = 2.2
		q.light_color = Color(0.55, 0.85, 1.0)
		shaft3.add_child(q)


func _shaft(_dt: float) -> void:
	shaft3.visible = v.shaft.on
	if not v.shaft.on:
		return
	hands.visible = false
	# мир остаётся на месте: шахта на 400 м выше, его оттуда не видно
	sun.visible = false
	env.background_color = Color.BLACK
	env.fog_light_color = Color.BLACK
	env.fog_depth_begin = 3.0
	env.fog_depth_end = 13.0
	env.ambient_light_energy = 0.25
	var deep: float = v.shaft.depth / 26.0
	ribs.position.y = fposmod(deep, 2.7)
	# по лестнице спускаемся в узком лазе, на лифте — в широкой шахте
	var wide := 1.0 if v.shaft.kind == 0 or v.shaft.kind == 4 else 0.42
	ribs.scale = Vector3(wide, 1.0, wide)
	var lift: bool = v.shaft.kind == 0 or v.shaft.kind == 4
	cab.visible = lift
	ladder.visible = not lift
	ladder.position.y = fposmod(deep, 0.3)
	for i in 2:
		(shaft3.get_node("pass%d" % i) as OmniLight3D).position = Vector3((1.6 if i else -1.6) * (0.5 if ladder.visible else 1.0), fposmod(deep + i * 8.1, 16.2) - 8.1, 0.0)
	var jolt: float = sin(v.t * 41.0) * v.shaft.speed * 0.008
	cam.position = shaft3.position + Vector3(0, EYE + jolt, 0.35 if lift else 0.1)
	cam.rotation = Vector3(pitch, -yaw - PI * 0.5, 0)


# ------------------------------------------------------------------ подписи поверх картинки

func overlay() -> void:
	var s: Dictionary = v.game.snap
	if s.is_empty() or v.shaft.on:
		return
	if v.zone == 0:
		_bunker_names()
	v._draw_spots(s)
	var it: PackedFloat32Array = s.it
	for k in range(0, it.size(), 4):
		var pos := Vector2(it[k + 1], it[k + 2])
		var kind := int(it[k])
		if int(it[k + 3]) == v.zone and pos.distance_to(eye2) < 5.0:
			var sp := project(pos, 0.85)
			v._text_c(sp.x, sp.y, Defs.ITEM_NAMES[kind], (Defs.ITEM_COL[kind] as Color).lightened(0.3), 13)
	v._draw_enemies(s)
	for e in v.game.fx:
		if e.type == "txt" and int(e.get("z", -1)) == v.zone and e.age < 1.3:
			var sp := project(Vector2(e.x, e.y), 1.75 + e.age * 0.6)
			var col := Color(e.c)
			col.a = clampf(1.3 - e.age, 0.0, 1.0)
			v._text_c(sp.x, sp.y, e.text, col, CanvasUI.HUD_FS)
	_mark()
	if v.zone > 0 and not v.forge().is_empty():
		ForgeView.over(v, s)
	for p in s.pl:
		if int(p[Defs.P_Z]) != v.zone or int(p[Defs.P_ST]) == 2 or int(p[Defs.P_FL]) & 32 or int(p[Defs.P_ID]) == eye_id or float(p[Defs.P_LIFT]) != 0.0:
			continue
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		if int(p[Defs.P_ST]) == 1:
			var sp := project(pos, 1.0)
			v._text_c(sp.x, sp.y, "РАНЕН %dс" % int(p[Defs.P_DT]), Color(1.0, 0.5, 0.4), 14)
			if float(p[Defs.P_REV]) > 0.0:
				v._text_c(sp.x, sp.y + 20, "[" + v._bar(10, float(p[Defs.P_REV]) / 3.0) + "]", Color(0.6, 1.0, 0.5), 13)
			continue
		var sp := project(pos, 2.2)
		var k := clampf(float(p[Defs.P_HP]) / float(p[Defs.P_MHP]), 0.0, 1.0)
		v._text_c(sp.x, sp.y - 4, str(p[Defs.P_NAME]), Defs.suit(int(p[Defs.P_COL])).lightened(0.3), 13)
		v.draw_rect(Rect2(sp.x - 23, sp.y + 1, 46, 6), Color(0, 0, 0, 0.85))
		v.draw_rect(Rect2(sp.x - 22, sp.y + 2, 44.0 * k, 4), Color(0.92, 0.26, 0.22).lerp(Color(0.42, 0.90, 0.46), smoothstep(0.15, 0.75, k)))
	v._draw_arrows(s)
	v._draw_pings(s)


func _bunker_names() -> void:
	for i in v.game.world.hatches.size():
		var h := Vector2(v.game.world.hatches[i])
		var d := h.distance_to(eye2)
		if d > 45.0 or d < 9.0 or i == Quest.SEA:
			continue
		var sp := project(Vector2(h.x - WorldGen.lift_dx(i) + 0.5, h.y), 5.6)
		var cl: Array = v.game.crates_left(i + 1)
		var th := BunkerGen.theme_of(i)
		v._text_c(sp.x, sp.y, BunkerGen.title(th, v._pl()) + (" · ящиков %d" % cl[0] if cl[0] > 0 else " · пусто"), Color(View.THEME_COL[th], clampf((45.0 - d) / 12.0, 0.0, 0.9)), 14)


## Клетка под прицелом: сюда встанет стена
func _mark() -> void:
	var m: Dictionary = v.game.mark
	if m.is_empty() or not (m.hot or m.own):
		return
	var col := Color(0.55, 1.0, 0.65) if m.ok else Color(1.0, 0.40, 0.32)
	if m.own:
		col = Color(1.0, 0.78, 0.35, 0.9)
	var c := Vector2(m.cell)
	var q := [c, c + Vector2(1, 0), c + Vector2.ONE, c + Vector2(0, 1)]
	for h in [0.03, 1.1]:
		for i in 4:
			var a := project(q[i], h)
			var b := project(q[(i + 1) % 4], h)
			if a.length() < 5000.0 and b.length() < 5000.0:
				v.draw_line(a, b, col, 2.0)
	var sp := project(c + Vector2(0.5, 0.5), 1.35)
	if m.own and m.hold > 0.0:
		v.draw_arc(sp, 22.0, -PI / 2, -PI / 2 + TAU * m.hold, 28, Color(1.0, 0.45, 0.30), 4.0)
	elif m.own:
		v._text_c(sp.x, sp.y, "держи ПКМ: снести", col, 13)
	if m.get("fix", false) and m.hold <= 0.0:
		v._text_c(sp.x, sp.y + 18, "%s: починить" % Settings.label(KEY_R), Color(0.60, 1.0, 0.70), 13)
