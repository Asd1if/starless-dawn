class_name View
extends CanvasUI
## ASCII-рендер. Земля рисуется шейдером (плотные символы, ветер, вода, тени, свет),
## поверх — ASCII-спрайты космонавтов, монстров, предметов, эффекты, HUD и оверлеи.

const HUTS := preload("res://art/huts.png")
const HUT_DOORS := preload("res://art/hut_doors.png")
const APT := 15            # арт-пикселей на тайл
const MAX_LIGHTS := 48
# символы по яркости: 8 уровней по 6 вариантов
const RAMP := [" .` ,'", ".,'`:;", ";:|!'/", "|/\\)(;", ")(i/l!", "vxcz*+", "%&XZ#a", "@#8&%W"]

# тайлы бункера, которые рисуются 3D-моделями
const PROP_OF := {
	Defs.T.CRATE: "crate", Defs.T.CRATE_GUN: "crate_gun", Defs.T.CRATE_MED: "crate_med", Defs.T.CRATE_ENG: "crate_eng", Defs.T.CRATE_OPEN: "crate_open", Defs.T.GEN_OFF: "gen_off", Defs.T.GEN_ON: "gen_on",
	Defs.T.DOOR: "door", Defs.T.DOOR_OPEN: "door_open", Defs.T.TERM: "term", Defs.T.TERM_DONE: "term_done",
	Defs.T.MED: "med", Defs.T.MED_USED: "med_used", Defs.T.BARREL: "barrel", Defs.T.EGG: "egg",
	Defs.T.SHELF: "shelf", Defs.T.BED: "bed", Defs.T.TABLE: "table", Defs.T.SERVER: "server",
	Defs.T.VALVE_OFF: "valve_off", Defs.T.VALVE_ON: "valve_on", Defs.T.POD: "pod", Defs.T.POD_OPEN: "pod_open", Defs.T.EMITTER: "emitter", Defs.T.LOCK: "lock", Defs.T.LOCK_ON: "lock_on", Defs.T.ALTAR: "altar",
}
const BIG_OF := {Defs.T.TOWER_OFF: "tower_off", Defs.T.TOWER_ON: "tower_on", Defs.T.DRILL: "drill", Defs.T.MOTHER: "mother"}
const SHROOM_COL := [Color(1.0, 0.45, 0.45), Color(1.0, 0.85, 0.35), Color(0.45, 1.0, 0.60), Color(0.50, 0.70, 1.0)]
# что лежит на земле под предметами заданий: по этому шейдер красит пол
const GROUND_AS := {Defs.T.TOWER_OFF: Defs.T.PAD, Defs.T.TOWER_ON: Defs.T.PAD, Defs.T.DRILL: Defs.T.ICE, Defs.T.MIRROR: Defs.T.RUIN_FLOOR, Defs.T.EMITTER: Defs.T.RUIN_WALL,
	Defs.T.LOCK: Defs.T.RUIN_WALL, Defs.T.LOCK_ON: Defs.T.RUIN_WALL, Defs.T.ALTAR: Defs.T.RUIN_FLOOR, Defs.T.SHROOM: Defs.T.MOSS, Defs.T.MOTHER: Defs.T.MOSS, Defs.T.FORGE: Defs.T.FLOOR}
# крона срубленного дерева по планетам
const FELL_COL := [Color(0.24, 0.48, 0.20), Color(0.62, 0.74, 0.82), Color(0.30, 0.18, 0.14), Color(0.52, 0.28, 0.60), Color(0.42, 0.50, 0.72), Color(0.86, 0.42, 0.46), Color(0.66, 0.16, 0.20)]
const THEME_COL := [Color(1.0, 0.80, 0.35), Color(0.45, 0.90, 1.0), Color(0.62, 0.95, 0.45), Color(1.0, 0.38, 0.45), Color(0.35, 0.85, 1.0), Color(0.55, 0.85, 1.0)]
# свет от приборов: [цвет, радиус]
const GLOW_OF := {
	Defs.T.GEN_OFF: [Color(0.7, 0.15, 0.08), 2.6], Defs.T.GEN_ON: [Color(0.5, 0.9, 0.7), 5.0], Defs.T.TERM: [Color(0.2, 0.8, 0.4), 3.0],
	Defs.T.TERM_DONE: [Color(0.2, 0.5, 0.8), 3.0], Defs.T.MED: [Color(0.5, 0.7, 0.75), 3.2], Defs.T.EGG: [Color(0.8, 0.25, 0.12), 2.2],
	Defs.T.STATION_ON: [Color(0.4, 0.85, 0.6), 8.0], Defs.T.STATION_OFF: [Color(0.5, 0.12, 0.08), 2.4],
	Defs.T.CRYSTAL: [Color(0.15, 0.55, 0.65), 3.2],
	Defs.T.SERVER: [Color(0.1, 0.35, 0.4), 2.2], Defs.T.DOOR: [Color(0.6, 0.15, 0.08), 2.0],
	Defs.T.TOWER_OFF: [Color(0.7, 0.15, 0.08), 3.5], Defs.T.TOWER_ON: [Color(0.4, 0.95, 0.65), 9.0], Defs.T.VALVE_OFF: [Color(0.8, 0.3, 0.1), 2.6], Defs.T.VALVE_ON: [Color(0.2, 0.7, 0.9), 3.0],
	Defs.T.POD: [Color(0.4, 0.95, 1.0), 6.0], Defs.T.EMITTER: [Color(1.0, 0.6, 0.2), 4.5], Defs.T.LOCK: [Color(0.7, 0.2, 0.1), 2.6], Defs.T.LOCK_ON: [Color(1.0, 0.75, 0.3), 5.0],
	Defs.T.ALTAR: [Color(1.0, 0.45, 0.15), 5.0], Defs.T.SHROOM: [Color(0.5, 0.35, 0.7), 3.4], Defs.T.MOTHER: [Color(0.6, 0.35, 0.9), 4.0],
}

var trails: Array = []
var trail_t := {}
var asm_k := 0.0     # камера отъехала к стройке корабля
var asm_at := Vector2.ZERO
var px := 1.6       # размер арт-пикселя на экране
var cw := 24.0      # размер тайла в пикселях
var ch := 24.0
var t := 0.0
var cam := Vector2.ZERO
var ofs := Vector2.ZERO
var zone := 0
var me: Array = []
var map_img: Array = []     # цветные картинки зон (для большой карты)
var map_tex: Array = []
var tile_img: Array = []    # индекс тайла в R8 (для шейдера)
var tile_tex: Array = []
var dirty := {}
var hud_cw := 8.0
var ground: ColorRect
var mat: ShaderMaterial
var scene_vp: SubViewport
var actors: Control
var post: ColorRect
var post_mat: ShaderMaterial
var ofs_px := Vector2.ZERO
var grove := FastNoiseLite.new()   # где растут красно-оранжевые рощи
var atlas_vp: SubViewport
var atlas_frames := 0
var lights: Array = []
var amb := Color(1, 1, 1)
var last_pos := {}
var prof_actors := 0.0
var prof_ui := 0.0
var shake := 0.0
var forge_flow := {}          # насколько залиты желоба
var clip_y := 9999.0         # нижняя граница рисования спрайта (край шахты)
var lift_sh := {}            # клетка лифта -> сдвиг платформы в арт-пикселях: >0 вниз, <0 вверх
var lift_open := {}          # клетка лифта -> насколько открыты двери
var flood := 1.0             # сколько воды на полу подводной базы
var post_vp: SubViewport = null   # только на телефоне
var post_out: TextureRect
var shaft: Shaft             # сцена спуска
var near_house := -1         # ближайшее здание, для шейдера и света
var house_a := {}            # номер здания -> непрозрачность
var phys := 2.0             # точек монитора на арт-пиксель
var ui_f := 1.0
var glow_tiles: Array = []   # светящиеся тайлы в кадре, обновляются раз в 6 кадров
var light_frame := 0
var tl_zone := -1
var moving := {}             # id -> сглаженная скорость (Vector2, тайлов/с)
var rigs: Rigs
var hud: CanvasUI
var cursor: Control
var fired := {}              # id -> стреляет в этом кадре
var fp: FpWorld             # вид от первого лица; пока его не включали — null
var poses := {}              # id -> текстура космонавта на этот кадр
var fdir := {}               # id врага -> угол
var bots := {}               # номер робота -> где нарисован

# находки: [модель, цвет подписи]
const SPOT := [["cargo", Color.WHITE], ["cargo", Color.WHITE], ["cargo", Color(1.0, 0.70, 0.30)], ["tele_off", Color(0.45, 0.95, 1.0)], ["robot", Color(1.0, 0.90, 0.45)],
	["altar_on", Color(0.85, 0.55, 1.0)], ["siren", Color(1.0, 0.45, 0.35)], ["dig", Color(0.95, 0.70, 0.45)], ["slot", Color(1.0, 0.45, 0.60)], ["lair", Color(1.0, 0.40, 0.70)], ["robot_on", Color(0.60, 1.0, 0.60)]]


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font = Defs.font
	hud_cw = font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FS).x
	_build_atlas()
	for g in game.maps:
		var img := WorldGen.image_of(g)
		map_img.append(img)
		map_tex.append(ImageTexture.create_from_image(img))
		var ti := Image.create_from_data(g.w, g.h, false, Image.FORMAT_R8, g.t)
		if g == game.maps[0]:
			for i in g.t.size():
				if GROUND_AS.has(g.t[i]):
					ti.set_pixel(i % g.w, i / g.w, Color(GROUND_AS[g.t[i]] / 255.0, 0, 0))
			for i in game.world.hatches.size():
				if WorldGen.entry_kind(i) > 0:
					# под ямой и колпаком — та же земля, что вокруг
					for dy in range(-3, 1):
						for dx in range(-2, 3):
							ti.set_pixel(game.world.hatches[i].x + dx, game.world.hatches[i].y + dy, Color(Defs.T.PEBBLES / 255.0, 0, 0))
		tile_img.append(ti)
		tile_tex.append(ImageTexture.create_from_image(ti))
	Art.build(int(game.cfg.get("planet", 0)))
	Rigs.planet = int(game.cfg.get("planet", 0))
	rigs = Rigs.new()
	add_child(rigs)
	if not game.get("demo"):
		rigs.prebuild(int(game.cfg.get("planet", 0)))
		_apply_zoom()
		Settings.changed.connect(_apply_zoom)
	grove.seed = int(game.cfg.seed)
	grove.frequency = 0.035
	# сцена в низком разрешении: земля + спрайты
	scene_vp = SubViewport.new()
	scene_vp.size = Vector2i(430, 242)
	scene_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(scene_vp)
	ground = ColorRect.new()
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	ground.material = mat
	scene_vp.add_child(ground)
	actors = Control.new()
	actors.draw.connect(func():
		var t0 := Time.get_ticks_usec()
		_draw_actors()
		prof_actors = lerpf(prof_actors, (Time.get_ticks_usec() - t0) / 1000.0, 0.1))
	shaft = Shaft.new(self, scene_vp)
	scene_vp.add_child(actors)
	# ASCII-фильтр на весь экран
	post = ColorRect.new()
	post.show_behind_parent = true
	post.mouse_filter = MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/ascii.gdshader")
	post_mat.set_shader_parameter("atlas", atlas_vp.get_texture())
	post_mat.set_shader_parameter("scene", scene_vp.get_texture())
	post.material = post_mat
	if Settings.touch:
		# телефону полный экран не по силам: символы рисуются по 2 точки на арт-пиксель, потом растягиваются
		post_vp = SubViewport.new()
		post_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(post_vp)
		post_vp.add_child(post)
		post_out = TextureRect.new()
		post_out.show_behind_parent = true
		post_out.mouse_filter = MOUSE_FILTER_IGNORE
		post_out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		post_out.texture = post_vp.get_texture()
		add_child(post_out)
	else:
		add_child(post)
	if not game.get("demo"):
		hud = load("res://scripts/ui/hud.gd").new()
		hud.game = game
		hud.font = font
		hud.v = self
		add_child(hud)
		cursor = Control.new()
		cursor.mouse_filter = MOUSE_FILTER_IGNORE
		cursor.draw.connect(_draw_cursor)
		add_child(cursor)


func _build_atlas() -> void:
	atlas_vp = SubViewport.new()
	atlas_vp.size = Vector2i(6 * 24, 8 * 36)
	atlas_vp.transparent_bg = true
	atlas_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var painter := Control.new()
	painter.size = Vector2(atlas_vp.size)
	painter.draw.connect(paint_atlas.bind(painter, font))
	atlas_vp.add_child(painter)
	add_child(atlas_vp)


## Лист символов: строка — яркость, столбец — вариант
static func paint_atlas(to: Control, f: Font) -> void:
	var fsz := 34
	var a := f.get_ascent(fsz)
	var d := f.get_descent(fsz)
	for lv in RAMP.size():
		for v in 6:
			var c: String = RAMP[lv][v]
			var gwid := f.get_char_size(c.unicode_at(0), fsz).x
			to.draw_char(f, Vector2(v * 24 + (24.0 - gwid) * 0.5, lv * 36 + (36.0 - (a + d)) * 0.5 + a), c, fsz, Color.WHITE)


## Обзор задаётся в тайлах по высоте экрана. Арт-пиксель занимает целое число точек монитора
## (или полтора на маленьком окне): иначе символы ложатся мимо пикселей и картинка рябит на ходу.
func _apply_zoom() -> void:
	ui_f = get_window().content_scale_factor
	var want := get_viewport_rect().size.y * ui_f / (float(Settings.data.view) * APT)
	var best := 1.0
	for q in [1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0]:
		if absf(q - want) < absf(best - want):
			best = q
	if game.get("demo"):
		best = maxf(1.0, roundf(3.0 * ui_f))
	phys = best
	px = best / ui_f
	cw = px * APT
	ch = cw
	gw.clear()


func zoom(d: int) -> void:
	Settings.put("view", clampf(float(Settings.data.view) - signi(d) * 6.0, 22.0, 46.0))


func tile_changed(z: int, x: int, y: int, tt: int) -> void:
	map_img[z].set_pixel(x, y, WorldGen.tile_color(tt))
	tile_img[z].set_pixel(x, y, Color(GROUND_AS.get(tt, tt) / 255.0, 0, 0))
	dirty[z] = true
	if fp:
		fp.tiles.tile_changed(z, x, y, tt)


func screen_to_world(sp: Vector2) -> Vector2:
	if fp_on():
		return fp.aim_point()
	return ofs + Vector2(sp.x / cw, sp.y / ch)


func fp_on() -> bool:
	return fp != null and fp.on


## Переключение на вид от первого лица и обратно, прямо по ходу игры
func _sync_fp() -> void:
	var want: bool = hud != null and not Settings.touch and (bool(Settings.data.fp) or Net.debug.has("fp")) and not game.snap.is_empty()
	if Net.debug.get("fp", "") == "flip":
		want = want and int(t / 2.0) % 2 == 1     # проверка переключения туда и обратно
	if fp == null and hud != null and not Settings.touch and not game.snap.is_empty():
		# 3D готовим сразу, пока игра загружается: тогда смена вида проходит без ожидания
		fp = FpWorld.new(self)
		add_child(fp)
		fp.prepare()
	if want == fp_on():
		if fp and not want:
			fp.idle()
		return
	fp.set_on(want)
	post.visible = not want
	scene_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if want else SubViewport.UPDATE_ALWAYS


## Точка на высоте h над клеткой
func w2s_up(w: Vector2, h: float) -> Vector2:
	return fp.project(w, minf(h, 2.5)) if fp_on() else w2s(w - Vector2(0, h))


func w2s(w: Vector2) -> Vector2:
	if fp_on():
		return fp.project(w, 1.0)
	return (w - ofs) * Vector2(cw, ch)


func _process(dt: float) -> void:
	t += dt
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
		_apply_zoom()
	elif not is_equal_approx(ui_f, get_window().content_scale_factor):
		_apply_zoom()
	if hud:
		var mr: Array = game.me_arr()
		var was := shaft.on
		shaft.update(float(mr[Defs.P_LIFT]) if not mr.is_empty() else 0.0)
		if was or shaft.on:
			_apply_zoom()
		if shaft.on and not fp_on():
			# спуск показываем вдвое ближе
			phys *= 2.0
			px *= 2.0
	post.position = Vector2.ZERO
	post.size = size
	if post_vp:
		var ps := Vector2i(ceili(size.x / px), ceili(size.y / px)) * 2
		if post_vp.size != ps:
			post_vp.size = ps
		post.size = Vector2(ps)
		post_out.position = Vector2.ZERO
		post_out.size = Vector2(ps) * 0.5 * px
	var ss := Vector2i(ceili(size.x / px) + 2, ceili(size.y / px) + 2)
	if scene_vp.size != ss:
		scene_vp.size = ss
	ground.size = Vector2(ss)
	actors.size = Vector2(ss)
	var t0 := Time.get_ticks_usec()
	_prepare()
	var t1 := Time.get_ticks_usec()
	_sync_fp()
	if fp_on():
		fp.tick(dt)
	if Net.debug.has("trace") and Time.get_ticks_usec() - t0 > 14000:
		print("  вид: подготовка %d 3D %d" % [t1 - t0, Time.get_ticks_usec() - t1])
	ground.visible = not shaft.on
	if shaft.on and not fp_on():
		shaft.scene(Vector2(ss))
		_shaft_light()
	if not fp_on():
		actors.queue_redraw()
	if cursor:
		cursor.queue_redraw()
	atlas_frames += 1
	if atlas_frames == 10:
		atlas_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# готовые уменьшенные копии символов: мелкие буквы не мерцают
		var ai := atlas_vp.get_texture().get_image()
		if ai:
			ai.generate_mipmaps()
			post_mat.set_shader_parameter("atlas", ImageTexture.create_from_image(ai))
	for z in dirty:
		map_tex[z].update(map_img[z])
		tile_tex[z].update(tile_img[z])
	dirty.clear()
	queue_redraw()


# ------------------------------------------------------------------ примитивы

func _sf() -> int:
	return maxi(9, int(cw * 0.46))


func _glyph(wpos: Vector2, c: String, col: Color, outline := true, sz := -1) -> void:
	_ch_at(w2s(wpos), c, col, _sf() + 2 if sz < 0 else sz, outline)


## Освещённость точки мира (как в шейдере) — для подсветки спрайтов
func _light_at(w: Vector2) -> Color:
	var r := amb.r
	var g := amb.g
	var b := amb.b
	for L in lights:
		var d: Vector2 = w - L[0]
		var dist := d.length()
		var rad: float = L[1]
		if dist >= rad:
			continue
		var f := 1.0 - dist / rad
		f *= f
		var cone: float = L[4]
		if cone > 0.0 and dist > 1.0:
			var dot := d.dot(L[3]) / dist
			f *= clampf((dot - (cone - 0.12)) / 0.12, 0.0, 1.0)
		var c: Color = L[2]
		r += c.r * f
		g += c.g * f
		b += c.b * f
	return Color(minf(r, 1.2), minf(g, 1.2), minf(b, 1.2))


func _ent_light(w: Vector2, floor_v := 0.35) -> Color:
	var l := _light_at(w)
	return Color(maxf(l.r, floor_v), maxf(l.g, floor_v), maxf(l.b, floor_v * 1.1))


func _bar(n: int, frac: float) -> String:
	var k := clampi(int(round(frac * n)), 0, n)
	return "█".repeat(k) + "░".repeat(n - k)


# ------------------------------------------------------------------ отрисовка

## Камера, свет и параметры шейдеров — до отрисовки сцены и интерфейса
func _prepare() -> void:
	var s: Dictionary = game.snap
	if s.is_empty():
		return
	me = game.me_arr()
	var focus := me
	if me.is_empty() or int(me[Defs.P_ST]) == 2:
		for p in s.pl:
			if int(p[Defs.P_ST]) != 2:
				focus = p
				break
	if focus.is_empty():
		if s.pl.is_empty():
			return
		focus = s.pl[0]
	var nz := int(focus[Defs.P_Z])
	var target := Vector2(focus[Defs.P_X], focus[Defs.P_Y])
	if nz == 0 and int(s.cp.get("st", 0)) == 4:
		# камера провожает ракету
		var fk := clampf(6.0 - float(s.cp.cd), 0.0, 6.0)
		target.y -= minf(9.0, fk * fk * 26.0 / APT * 0.5)
	var sh := ship_state()
	var asm := sh.size() == Ship.S_SIZE and sh[Ship.S_BI] >= 0.0
	asm_k = move_toward(asm_k, 1.0 if asm else 0.0, get_process_delta_time() * 1.1)
	if asm:
		# камера смотрит, как собирается отсек
		asm_at = _asm_front(sh)
	if asm_k > 0.0:
		target = target.lerp(target + (asm_at - target).limit_length(32.0) * 0.9, smoothstep(0.0, 1.0, asm_k))
	if nz != zone or (cam.distance_to(target) > 20.0 and asm_k <= 0.0):
		cam = target
		zone = nz
	zone = nz
	if game.get("demo"):
		# космонавт справа от меню
		target -= Vector2(size.x * 0.24, size.y * 0.13) / cw - Vector2(0, 0)
	cam = cam.lerp(target, 0.3)
	# привязка к арт-пикселю, чтобы символы не дрожали
	# на половинном масштабе камера шагает по два арт-пикселя, чтобы сетка не съезжала
	var stp := 2.0 if phys < 1.9 and phys > 1.1 else 1.0
	ofs_px = ((cam * APT - size / px * 0.5) / stp).floor() * stp
	if shake > 0.05 and Settings.data.shake:
		ofs_px += Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	shake *= 0.88
	ofs = ofs_px / APT
	var g: Grid = game.maps[zone]
	_track_motion(s)
	_compute_light(s, g)
	_update_shader(g)


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_all()
	prof_ui = lerpf(prof_ui, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)


func _draw_all() -> void:
	var s: Dictionary = game.snap
	if s.is_empty():
		_text_c(size.x * 0.5, size.y * 0.5, "Генерация мира...", Color.WHITE, 22)
		return
	if me.is_empty() and s.pl.is_empty():
		return
	if shaft.on:
		return
	if fp_on():
		fp.overlay()
		return
	var g: Grid = game.maps[zone]
	_draw_beacons()
	_draw_spots(s)
	_draw_items(s)
	_draw_enemies(s)
	_draw_bullets(s)
	_draw_fx()
	_draw_ambience(s)
	if game.get("demo"):
		_draw_room_names(s)
		return
	_draw_leap_mark()
	_draw_build_mark()
	if zone > 0 and not forge().is_empty():
		ForgeView.over(self, s)
	_draw_players(s)
	_draw_arrows(s)
	_draw_pings(s)


## Луч света над каждым бункером: вход видно издалека
func _draw_beacons() -> void:
	if zone != 0:
		return
	var k := 0.10 if amb.r > 0.8 else 0.22
	for i in game.world.hatches.size():
		var p := w2s(Vector2(game.world.hatches[i].x - WorldGen.lift_dx(i) + 0.5, game.world.hatches[i].y - 8.5))
		if p.x < -80 or p.x > size.x + 80 or p.y < -40 or p.y > size.y + 420:
			continue
		if i == Quest.SEA:
			if hud.sea_seen(i):
				_text_c(w2s(Vector2(game.world.hatches[i].x + 0.5, 0)).x, w2s(Vector2(0, game.world.hatches[i].y - 4.6)).y, "Подводная база", THEME_COL[4], 15)
			continue
		if house_a.get(i, 1.0) < 0.05:
			continue
		var c: Color = THEME_COL[BunkerGen.theme_of(i)]
		var a: float = k * (0.75 + 0.25 * sin(t * 1.7 + i)) * house_a.get(i, 1.0)
		var top := p - Vector2(0, 330)
		draw_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(5, 0), top + Vector2(34, 0), top + Vector2(-34, 0)]), PackedColorArray([Color(c.r, c.g, c.b, a * 2.0), Color(c.r, c.g, c.b, a * 2.0), Color(c.r, c.g, c.b, 0), Color(c.r, c.g, c.b, 0)]))
		var name_s: String = BunkerGen.title(BunkerGen.theme_of(i), _pl())
		if not game.get("demo"):
			var cl: Array = game.crates_left(i + 1)
			name_s += " · ящиков %d" % cl[0] if cl[0] > 0 else " · пусто"
			if i < game.bunkers.size() and not game.bunkers[i].get("forge", {}).is_empty():
				name_s += " · горн"
		_text_c(p.x, p.y - 26, name_s, Color(c.r, c.g, c.b, 0.95 * house_a.get(i, 1.0)), 15)


## Снег, пепел с искрами или светящиеся споры
func _draw_planet_air(s: Dictionary, planet: int) -> void:
	var area := size + Vector2(80, 80)
	var storm: float = s.cp.we
	var n: int = [0, 110, 60, 70, 40, 64, 70][planet] + int(storm * 90.0)
	for i in n:
		var h := Defs.hash2(i, 91)
		var base := Vector2(float(h & 1023) / 1023.0, float((h >> 10) & 1023) / 1023.0) * area * 3.0
		var sz := 2.0 + (h >> 20) % 3
		var mv := Vector2.ZERO
		var col := Color.WHITE
		match planet:
			1:
				mv = Vector2((-30.0 - storm * 520.0) * t + sin(t + i) * 14.0, (50.0 + sz * 12.0 + storm * 90.0) * t)
				col = Color(0.90, 0.96, 1.0, 0.75)
			2:
				var spark: bool = i % 3 == 0
				mv = Vector2(sin(t * 0.8 + i) * 30.0 + 18.0 * t, (-38.0 if spark else 26.0) * t)
				col = Color(1.0, 0.55, 0.15, 0.5 + 0.5 * sin(t * 5.0 + i)) if spark else Color(0.45, 0.40, 0.38, 0.5)
			3:
				mv = Vector2(sin(t * 0.5 + i) * 40.0 - 12.0 * t, cos(t * 0.4 + i * 2.0) * 30.0 - 6.0 * t)
				col = Color(0.55, 1.0, 0.80, 0.25 + 0.45 * maxf(0.0, sin(t * 1.2 + i * 1.9)))
			4:
				# искры скачут рывками
				mv = Vector2(floorf(t * 3.0 + i) * 37.0, floorf(t * 3.0 + i * 1.7) * 23.0)
				col = Color(0.65, 0.92, 1.0, maxf(0.0, sin(t * 9.0 + i * 2.1)))
			5:
				# пузыри всплывают, между ними морской снег
				if i % 3 == 0:
					var pb := (base + Vector2(sin(t * 1.6 + i) * 12.0, -(34.0 + sz * 12.0) * t) - ofs * cw).posmodv(area) - Vector2(40, 40)
					draw_arc(pb, sz + 1.5, 0, TAU, 12, Color(0.65, 1.0, 0.98, 0.5), 1.2)
					continue
				mv = Vector2(sin(t * 0.3 + i) * 26.0 + storm * 260.0 * t, 9.0 * t)
				col = Color(0.70, 0.95, 0.90, 0.35)
			6:
				# кровяные тельца плывут, будто мы внутри сосуда
				mv = Vector2(16.0 * t + sin(t * 0.7 + i) * 30.0, cos(t * 0.5 + i * 2.0) * 26.0 - 8.0 * t)
				var pc := (base + mv - ofs * cw).posmodv(area) - Vector2(40, 40)
				draw_circle(pc, sz + 1.0, Color(0.95, 0.25, 0.25, 0.30))
				draw_circle(pc, sz * 0.45, Color(0.45, 0.05, 0.08, 0.35))
				continue
		var p := (base + mv - ofs * cw).posmodv(area) - Vector2(40, 40)
		draw_rect(Rect2(p, Vector2(sz * (1.0 + storm * 3.0) if planet == 1 else sz, sz)), col)


## Светлячки ночью, падающие листья в рощах, пыль в бункерах
func _draw_ambience(s: Dictionary) -> void:
	var planet := int(game.cfg.get("planet", 0))
	if zone == 0 and planet > 0:
		_draw_planet_air(s, planet)
		return
	var night := zone == 0 and amb.r < 0.85
	var area := size + Vector2(80, 80)
	for i in 46:
		var h := Defs.hash2(i, 77)
		var hx := float(h & 1023) / 1023.0
		var hy := float((h >> 10) & 1023) / 1023.0
		var base := Vector2(hx, hy) * area * 3.0
		var drift := Vector2(sin(t * 0.7 + i) * 26.0, cos(t * 0.5 + i * 1.7) * 18.0)
		if night:
			var p := (base + drift - ofs * cw).posmodv(area) - Vector2(40, 40)
			var a := maxf(0.0, sin(t * 1.6 + i * 2.3))
			draw_texture_rect_region(Art.shadow.atlas, Rect2(p - Vector2(9, 9), Vector2(20, 20)), Art.glow.region, Color(0.75, 1.0, 0.35, 0.35 * a))
			draw_rect(Rect2(p, Vector2(3, 3)), Color(0.88, 1.0, 0.45, a))
		elif zone == 0:
			if i % 2 == 0:
				var p := (base + Vector2(t * 22.0 + sin(t * 1.4 + i) * 20.0, t * 30.0) - ofs * cw).posmodv(area) - Vector2(40, 40)
				var w := screen_to_world(p)
				if grove.get_noise_2d(w.x, w.y) > 0.02:
					var fl := absf(sin(t * 4.0 + i))
					draw_rect(Rect2(p, Vector2(2 + 3 * fl, 3)), Color(0.90, 0.42 + hx * 0.3, 0.16, 0.9))
		else:
			var p := (base + drift + Vector2(0, t * 5.0) - ofs * cw).posmodv(area) - Vector2(40, 40)
			var l := _light_at(screen_to_world(p))
			draw_rect(Rect2(p, Vector2(2, 2)), Color(l.r, l.g, l.b, 0.35 * clampf(l.r - 0.35, 0.0, 1.0)))


func _near_hatch(pos: Vector2) -> int:
	var b := 0
	for i in game.world.hatches.size():
		if Vector2(game.world.hatches[i]).distance_to(pos) < Vector2(game.world.hatches[b]).distance_to(pos):
			b = i
	return b


func _track_motion(s: Dictionary) -> void:
	var dt := maxf(get_process_delta_time(), 0.001)
	poses.clear()
	fired.clear()
	for p in s.pl:
		var id := int(p[Defs.P_ID])
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		var lp: Vector2 = last_pos.get(id, pos)
		var v: Vector2 = (pos - lp) / dt
		if v.length() > 40.0:
			v = Vector2.ZERO
		moving[id] = moving.get(id, Vector2.ZERO).lerp(v, minf(1.0, dt * 14.0))
		last_pos[id] = pos
		if int(p[Defs.P_Z]) != zone or int(p[Defs.P_ST]) == 2:
			continue
		var aim := Vector2(p[Defs.P_AX], p[Defs.P_AY])
		if id == game.my_id:
			aim = game.local_aim
		var climb := float(p[Defs.P_LIFT]) != 0.0 and BunkerGen.theme_of(maxi(0, zone - 1)) != 4 and WorldGen.entry_kind(zone - 1 if zone > 0 else _near_hatch(pos)) > 0
		if climb:
			# на лестнице — лицом к стене, руки и ноги перебирают
			aim = pos + Vector2(0.0, -3.0)
			moving[id] = Vector2(0.0, -2.6)
		var shot := false
		for e in game.fx:
			if e.type == "flash" and e.age < 0.05 and Vector2(e.x, e.y).distance_to(pos) < 1.2:
				shot = true
		fired[id] = shot
		if fp_on() and id != game.my_id:
			continue        # в 3D от старых моделей нужен только портрет на панели
		poses[id] = rigs.pose(id, int(p[Defs.P_COL]), int(p[Defs.P_HELM]), int(p[Defs.P_LOOK]), int(p[Defs.P_W]), aim - pos, moving[id], dt, int(p[Defs.P_FL]) & 2 != 0, shot)
	if not me.is_empty():
		rigs.set_gun_skin(Defs.look_of(int(me[Defs.P_LOOK]), "gun"))
	for i in range(0, s.en.size(), 8):
		var eid := -int(s.en[i + 7])
		var ep := Vector2(s.en[i + 1], s.en[i + 2])
		var op: Vector2 = last_pos.get(eid, ep)
		var d := ep - op
		if d.length() > 0.004:
			fdir[eid] = lerp_angle(fdir.get(eid, d.angle()), d.angle(), 0.18)
		last_pos[eid] = ep


func _update_shader(g: Grid) -> void:
	mat.set_shader_parameter("tiles", tile_tex[zone])
	mat.set_shader_parameter("map_size", Vector2(g.w, g.h))
	mat.set_shader_parameter("ofs_px", ofs_px)
	mat.set_shader_parameter("screen", Vector2(scene_vp.size))
	mat.set_shader_parameter("time", t)
	mat.set_shader_parameter("planet", int(game.cfg.get("planet", 0)) if zone == 0 else 0)
	mat.set_shader_parameter("bplanet", int(game.cfg.get("planet", 0)) if zone == 0 or game.bunkers[zone - 1].has("planet") else 0)
	var hr := Vector4(-99, -99, -99, -99)
	near_house = -1
	if zone > 0:
		mat.set_shader_parameter("btheme", int(game.bunkers[zone - 1].theme))
		if game.bunkers[zone - 1].theme == 5:
			var oc: Color = Defs.PLANETS[_pl()].col
			mat.set_shader_parameter("orb", Vector3(oc.r, oc.g, oc.b))
			for q in game.snap.pl:
				if int(q[Defs.P_ID]) == 1:
					var pt: Dictionary = Defs.LOOK.ship[Defs.look_of(int(q[Defs.P_LOOK]), "ship")]
					mat.set_shader_parameter("trim_a", Vector3(pt.a.r, pt.a.g, pt.a.b))
					mat.set_shader_parameter("trim_b", Vector3(pt.b.r, pt.b.g, pt.b.b))
	else:
		for i in mini(Quest.SEA, game.world.hatches.size()):
			if WorldGen.entry_kind(i) > 0:
				continue
			var q := Vector2(WorldGen.house_rect(game.world.hatches[i], i).get_center())
			if q.distance_to(cam) < 40.0 and (near_house < 0 or q.distance_to(cam) < Vector2(WorldGen.house_rect(game.world.hatches[near_house], near_house).get_center()).distance_to(cam)):
				near_house = i
		if near_house >= 0:
			var r := WorldGen.house_rect(game.world.hatches[near_house], near_house)
			hr = Vector4(r.position.x - 1, r.position.y - 1, r.end.x + 1, r.end.y + 1)
			mat.set_shader_parameter("btheme", BunkerGen.theme_of(near_house))
	if zone == Quest.SEA + 1:
		flood = lerpf(flood, Quest.valves_shut(game.bunkers[zone - 1], g) / 3.0, get_process_delta_time() * 0.8)
	mat.set_shader_parameter("flood", flood if zone == Quest.SEA + 1 else 0.0)
	mat.set_shader_parameter("hrect", hr)
	mat.set_shader_parameter("pad", Vector2(game.world.pad) + Vector2(0.5, 0.5))
	mat.set_shader_parameter("simtime", float(game.snap.tm[4]))
	mat.set_shader_parameter("void_tile", Defs.T.ROCK if zone == 0 else Defs.T.WALL)
	var la := PackedVector4Array()
	var lc := PackedVector4Array()
	la.resize(MAX_LIGHTS)
	lc.resize(MAX_LIGHTS)
	var n := mini(MAX_LIGHTS if post_vp == null else 24, lights.size())
	for i in n:
		var L: Array = lights[i]
		var p: Vector2 = L[0]
		var c: Color = L[2]
		var d: Vector2 = L[3]
		la[i] = Vector4(p.x, p.y, L[1], L[4])
		lc[i] = Vector4(c.r, c.g, c.b, d.angle())
	post_mat.set_shader_parameter("la", la)
	post_mat.set_shader_parameter("lc", lc)
	post_mat.set_shader_parameter("nl", n)
	post_mat.set_shader_parameter("scene_size", Vector2(scene_vp.size))
	post_mat.set_shader_parameter("screen", size if post_vp == null else Vector2(post_vp.size))
	post_mat.set_shader_parameter("ofs_px", ofs_px)
	post_mat.set_shader_parameter("px", float(px) if post_vp == null else 2.0)
	post_mat.set_shader_parameter("time", t)
	post_mat.set_shader_parameter("glyph_lod", maxf(0.0, log(24.0 / (2.0 * (phys if post_vp == null else 2.0))) / log(2.0) - 0.6) if atlas_frames > 10 else 0.0)
	post_mat.set_shader_parameter("grain", float(Settings.data.grain))
	post_mat.set_shader_parameter("outdoor", 1.0 if zone == 0 else 0.0)
	post_mat.set_shader_parameter("planet", int(game.cfg.get("planet", 0)))
	post_mat.set_shader_parameter("storm", float(game.snap.cp.we))
	post_mat.set_shader_parameter("eye", cam)
	post_mat.set_shader_parameter("ambient", Vector3(amb.r, amb.g, amb.b))


## Во время спуска символы и свет привязаны к шахте, а не к миру
func _shaft_light() -> void:
	var la := PackedVector4Array()
	var lc := PackedVector4Array()
	la.resize(MAX_LIGHTS)
	lc.resize(MAX_LIGHTS)
	var L := shaft.lights()
	for i in mini(L.size(), 24):
		la[i] = Vector4(L[i][0].x, L[i][0].y, L[i][1], 0.0)
		lc[i] = Vector4(L[i][2].r, L[i][2].g, L[i][2].b, 0.0)
	post_mat.set_shader_parameter("la", la)
	post_mat.set_shader_parameter("lc", lc)
	post_mat.set_shader_parameter("nl", mini(L.size(), 24))
	post_mat.set_shader_parameter("ofs_px", Vector2(0, shaft.depth))
	post_mat.set_shader_parameter("outdoor", 0.0)
	var a := shaft.ambient()
	post_mat.set_shader_parameter("ambient", a)


# ------------------------------------------------------------------ спрайты сцены

func _put(tex: AtlasTexture, w: Vector2, up := 0.0, flip := false, tint := Color.WHITE, shadow_k := 0.8) -> void:
	var sz := tex.get_size()
	var p := (w * APT - ofs_px).round()
	if shadow_k > 0.0:
		var sw := sz.x * shadow_k
		actors.draw_texture_rect_region(Art.shadow.atlas, Rect2(p - Vector2(sw * 0.5, sw * 0.17), Vector2(sw, sw * 0.36)), Art.shadow.region)
	var r := Rect2(p - Vector2(floorf(sz.x * 0.5), sz.y + up), sz)
	if flip:
		r.size.x = -r.size.x
	actors.draw_texture_rect_region(tex.atlas, r, tex.region, tint)


## Всё, что стоит на земле, рисуется по порядку сверху вниз: дальние объекты прячутся за ближними
func _draw_actors() -> void:
	var s: Dictionary = game.snap
	if s.is_empty():
		return
	if shaft.on:
		shaft.draw(actors)
		return
	var g: Grid = game.maps[zone]
	var list: Array = []
	var vr := Rect2(ofs - Vector2(4, 2), size / cw + Vector2(8, 8))
	for p in s.pl:
		if int(p[Defs.P_Z]) == zone and int(p[Defs.P_ST]) != 2 and not int(p[Defs.P_FL]) & 32:
			list.append([p[Defs.P_Y], 0, p])
	var en: PackedFloat32Array = s.en
	for k in range(0, en.size(), 8):
		if int(en[k + 3]) == zone and int(en[k + 5]) == 0 and vr.has_point(Vector2(en[k + 1], en[k + 2])):
			list.append([en[k + 2], 1, k])
	var st: PackedFloat32Array = s.st
	for k in range(0, st.size(), 7):
		if int(st[k + 3]) == zone:
			list.append([st[k + 2], 2, k])
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	for k in range(0, ev.size(), 6):
		if int(ev[k + 3]) == zone:
			var w := _spot_pos(ev, k)
			if vr.has_point(w):
				list.append([w.y, 6, [w, k]])
	_update_lifts(s)
	if zone > 0 and not forge().is_empty():
		ForgeView.floor_(self, s)
		for k in ForgeView.MODEL:
			list.append([forge()[k].y + 0.6, 7, k])
	if zone > 0:
		var gl := Gear.objs(game.bunkers[zone - 1])
		if not gl.is_empty():
			var gs := Gear.states(s, zone)
			for i in gl.size():
				if vr.has_point(Vector2(gl[i].c)) and Ship.landed(gl[i], ship_state()) >= 0.0:
					list.append([gl[i].c.y + 0.6, 8, [gl[i], int(gs.get(i, 0))]])
	if zone == 0:
		for i in mini(Quest.SEA, game.world.hatches.size()):
			var hc := Vector2(game.world.hatches[i])
			if WorldGen.entry_kind(i) > 0:
				if vr.grow(6.0).has_point(hc):
					list.append([hc.y - 0.3, 9, i])
			elif house_a.get(i, 1.0) > 0.02 and vr.grow(14.0).has_point(hc):
				list.append([hc.y + 9.0, 4, i])
	if zone == 0 and vr.grow(9.0).has_point(Vector2(game.world.pad)):
		list.append([game.world.pad.y + 1.6, 3, 0])
	if zone == 0:
		var ob: PackedFloat32Array = s.cp.get("q", {}).get("ob", PackedFloat32Array())
		for i in range(0, ob.size(), 4):
			if (int(ob[i]) <= Quest.O_SPROUT or int(ob[i]) == Quest.O_JELLY) and vr.has_point(Vector2(ob[i + 1], ob[i + 2])):
				list.append([ob[i + 2] + 0.02, 5, [int(ob[i]), Vector2(ob[i + 1], ob[i + 2]), ob[i + 3]]])
	_draw_asm()
	_draw_acid()
	_draw_trails(s)
	list.sort_custom(func(a, b): return a[0] < b[0])
	var idx := 0
	var x0 := maxi(0, floori(vr.position.x))
	var x1 := mini(g.w - 1, ceili(vr.end.x))
	for y in range(maxi(0, floori(vr.position.y)), mini(g.h - 1, ceili(vr.end.y)) + 1):
		while idx < list.size() and list[idx][0] < y + 0.75:
			_draw_actor(s, list[idx])
			idx += 1
		if zone == 0 and y >= g.h:
			break
		if zone > 0:
			for x in range(x0, x1 + 1):
				var bt := g.t[y * g.w + x]
				if bt == Defs.T.LADDER:
					var ek := WorldGen.entry_kind(zone - 1)
					if ek > 0:
						Shaft.landing(actors, ek, (Vector2(x, y) * APT - ofs_px).round(), t)
					else:
						_cabin_front(x, y)
				elif bt == Defs.T.BASE and g.at(x, y + 2) == Defs.T.LADDER:
					_cabin_back(x, y + 2)
				if PROP_OF.has(bt):
					_prop(PROP_OF[bt], Vector2(x + 0.5, y + 0.8), Color.WHITE, 0.0 if bt == Defs.T.DOOR or bt == Defs.T.DOOR_OPEN else 34.0)
			continue
		for x in range(x0, x1 + 1):
			var tt := g.t[y * g.w + x]
			if tt == Defs.T.HATCH:
				if WorldGen.entry_kind(game.world.hatches.find(Vector2i(x, y))) == 0:
					_cabin_front(x, y)
				continue
			if tt == Defs.T.BASE and g.at(x, y + 2) == Defs.T.HATCH and WorldGen.entry_kind(game.world.hatches.find(Vector2i(x, y + 2))) == 0:
				_cabin_back(x, y + 2)
				continue
			if PROP_OF.has(tt):
				_prop(PROP_OF[tt], Vector2(x + 0.5, y + 0.8), Color.WHITE, 34.0)
				continue
			if tt >= Defs.T.TOWER_OFF:
				_quest_tile(s, g, tt, x, y)
				continue
			if tt == Defs.T.STATION_OFF or tt == Defs.T.STATION_ON:
				_prop("station_on" if tt == Defs.T.STATION_ON else "station_off", Vector2(x + 0.5, y + 0.85), Color.WHITE, 46.0)
				continue
			if tt != Defs.T.TREE and tt != Defs.T.PINE and tt != Defs.T.BUSH and tt != Defs.T.BOULDER and tt != Defs.T.CRYSTAL:
				continue
			var h := Defs.hash2(x, y)
			var pos := Vector2(x + 0.5 + ((h >> 5) % 5 - 2) * 0.08, y + 0.95 - ((h >> 9) % 3) * 0.08)
			var set_: Array = Art.bush
			if tt == Defs.T.CRYSTAL:
				set_ = Art.crystal
			elif tt == Defs.T.BOULDER:
				set_ = Art.boulder
			elif tt != Defs.T.BUSH:
				if tt == Defs.T.PINE:
					set_ = Art.pine
				else:
					set_ = Art.autumn if grove.get_noise_2d(x, y) > 0.12 else Art.tree
			elif grove.get_noise_2d(x, y) > 0.12:
				set_ = Art.red_bush
			var tint := Color.WHITE
			if set_ == Art.tree or set_ == Art.pine or set_ == Art.autumn:
				# крона не должна прятать игрока
				var d := cam - pos
				if absf(d.x) < 2.0 and d.y < 0.2 and d.y > -4.6:
					tint.a = 0.35
			_put(set_[(h >> 12) % set_.size()], pos, 0.0, (h & 16) != 0, tint, 0.7)
	while idx < list.size():
		_draw_actor(s, list[idx])
		idx += 1


## Кадр 3D-модели с тёмной обводкой. foot_y — где в кадре земля.
func _blit(tex: Texture2D, src: Rect2, w: Vector2, foot_y: float, up: float, tint: Color, shadow_w: float) -> void:
	var p := (w * APT - ofs_px).round()
	if clip_y < 9000.0:
		# платформа уходит в шахту: всё, что ниже края ямы, не видно
		var rc := Rect2(p - Vector2(src.size.x * 0.5, foot_y + up).round(), src.size)
		var h := minf(rc.size.y, clip_y - rc.position.y)
		if h > 0.0:
			var sc := Rect2(src.position, Vector2(src.size.x, h))
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
				actors.draw_texture_rect_region(tex, Rect2(rc.position + o, sc.size), sc, Color(0, 0, 0, 0.75 * tint.a))
			actors.draw_texture_rect_region(tex, Rect2(rc.position, sc.size), sc, tint)
		return
	if shadow_w > 0.0:
		actors.draw_texture_rect_region(Art.shadow.atlas, Rect2(p - Vector2(shadow_w * 0.42, shadow_w * 0.18), Vector2(shadow_w, shadow_w * 0.42)), Art.shadow.region)
	var r := Rect2(p - Vector2(src.size.x * 0.5, foot_y + up).round(), src.size)
	var dark := Color(0.0, 0.0, 0.0, 0.75 * tint.a)
	for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		actors.draw_texture_rect_region(tex, Rect2(r.position + o, r.size), src, dark)
	actors.draw_texture_rect_region(tex, r, src, tint)


func _prop(kind: String, w: Vector2, tint := Color.WHITE, shadow_w := 30.0) -> void:
	rigs.props_seen = rigs.t
	_blit(rigs.props_vp.get_texture(), rigs.prop_region(kind), w, Rigs.prop_foot(), 0.0, tint, shadow_w)


func ship_state() -> PackedFloat32Array:
	return game.snap.cp.get("sh", PackedFloat32Array())


## Где сейчас встают плиты: туда смотрит камера, там же искрит сварка
func _asm_front(sh: PackedFloat32Array) -> Vector2:
	var i := int(sh[Ship.S_BI])
	if sh[Ship.S_BT] > 0.66:
		return Vector2(Ship.bay(i)) if i > 0 else Vector2(59, Ship.MID)
	var sum := Vector2.ZERO
	var n := 0
	for q in Ship.cells(i):
		if absf(q[1] - sh[Ship.S_BT]) < 0.06:
			sum += Vector2(q[0])
			n += 1
	return sum / n + Vector2(0.5, 0.5) if n > 0 else asm_at


## Лужи кислоты: общая клякса из квадратиков по три арт-пикселя, края рваные, внутри пузыри
func _draw_acid() -> void:
	var blob := {}
	for e in game.fx:
		if e.type != "acid" or int(e.get("z", -1)) != zone or e.age >= e.l:
			continue
		var at := Vector2(e.x, e.y)
		if not _seen(at):
			continue
		var r: float = e.r * APT / 3.0 * minf(1.0, e.age * 6.0)
		var o := (at * APT / 3.0).floor()
		var fade := clampf((e.l - e.age) * 1.4, 0.0, 1.0)
		for y in range(-ceili(r * 0.78), ceili(r * 0.78) + 1):
			for x in range(-ceili(r), ceili(r) + 1):
				var c := Vector2i(o) + Vector2i(x, y)
				var n := float(Defs.hash2(c.x / 2, c.y / 2) % 100) * 0.0032
				var k := 1.0 - Vector2(x / r, y / (r * 0.78)).length() - n
				if k > 0.0:
					blob[c] = maxf(blob.get(c, 0.0), minf(k * 2.0, fade))
	for c in blob:
		var k: float = blob[c]
		var p := Vector2(c) * 3.0 - ofs_px
		var h := Defs.hash2(c.x, c.y)
		var col := Color(0.16, 0.30, 0.03) if k < 0.22 else (Color(0.34, 0.60, 0.06) if k < 0.60 else Color(0.52, 0.86, 0.12))
		var pop := fmod(t * 0.9 + float(h % 97) / 97.0, 1.0)
		if h % 13 == 0 and k > 0.3 and pop > 0.55:
			col = Color(0.88, 1.0, 0.50) if pop < 0.92 else Color(0.20, 0.36, 0.04)
		col.a = minf(0.92, k * 5.0)
		actors.draw_rect(Rect2(p.round(), Vector2(3, 3)), col)


## След из-под ног: частицы, выбранные во внешности
func _draw_trails(s: Dictionary) -> void:
	var dt := get_process_delta_time()
	var show: bool = game.get("demo") and game.get("show_tab") == "trail"
	for p in s.pl:
		var k := Defs.look_of(int(p[Defs.P_LOOK]), "trail")
		var id := int(p[Defs.P_ID])
		if k == 0 or int(p[Defs.P_Z]) != zone or int(p[Defs.P_ST]) != 0 or int(p[Defs.P_FL]) & 32 or (moving.get(id, Vector2.ZERO).length() < 1.5 and not (show and id == int(s.pl[0][Defs.P_ID]))):
			continue
		trail_t[id] = trail_t.get(id, 0.0) - dt
		if trail_t[id] > 0.0 or trails.size() > 160:
			continue
		trail_t[id] = 0.055
		var at := Vector2(p[Defs.P_X], p[Defs.P_Y]) + Vector2(randf_range(-0.25, 0.25), randf_range(-0.05, 0.15))
		if show:
			at.x += randf_range(-1.2, 1.2)
		trails.append({"p": at, "k": k, "t": 0.0, "v": Vector2(randf_range(-0.4, 0.4), randf_range(-0.9, -0.2)), "r": randf(), "z": zone})
	for q in trails:
		q.t += dt
		if q.z != zone:
			continue
		q.p += q.v * dt * [0.0, 0.4, 0.2, 0.5, 0.3, 1.3, 0.8, 0.3, 1.2, 0.9][q.k]
		var a := clampf(1.0 - q.t / 0.95, 0.0, 1.0)
		var c: Color = Defs.LOOK.trail[q.k].col
		c.a = minf(1.0, a * 1.5)
		var o: Vector2 = (q.p * APT - ofs_px).round()
		match int(q.k):
			1:
				actors.draw_rect(Rect2(o - Vector2.ONE * floorf(1.0 + q.t * 4.0), Vector2.ONE * (2.0 + 2.0 * floorf(1.0 + q.t * 4.0))), Color(c.r, c.g, c.b, a * 0.35))
			2, 4:
				# крестик: звезда мигает, снежинка кружится
				var l := 2.0 if fmod(q.t * 6.0 + q.r, 1.0) < 0.6 else 1.0
				if q.k == 4:
					o.x += roundf(sin(q.t * 5.0 + q.r * 6.0) * 3.0)
				actors.draw_rect(Rect2(o - Vector2(l, 0), Vector2(l * 2.0 + 1.0, 1)), c)
				actors.draw_rect(Rect2(o - Vector2(0, l), Vector2(1, l * 2.0 + 1.0)), c)
			3:
				var flip := absf(sin(q.t * 7.0 + q.r * 6.0))
				actors.draw_rect(Rect2(o + Vector2(sin(q.t * 4.0 + q.r * 6.0) * 3.0, 0).round(), Vector2(1.0 + roundf(3.0 * flip), 2)), c.lerp(Color(0.8, 0.75, 0.2, c.a), q.r * 0.5))
			5, 7:
				if q.k == 7:
					o += (Vector2(randf_range(-2, 2), randf_range(-2, 2))).round()
					actors.draw_line(o, o + Vector2(randf_range(-6, 6), randf_range(-5, 5)).round(), c, 1.0)
				actors.draw_rect(Rect2(o, Vector2(2, 2)), c.lerp(Color(1, 1, 0.8, c.a), maxf(0.0, 1.0 - q.t * 3.0)))
			6:
				actors.draw_circle(o, 1.5 + q.r * 1.5, Color(c.r, c.g, c.b, a * 0.75))
				actors.draw_rect(Rect2(o, Vector2(1, 1)), Color(1, 1, 1, a))
			8:
				actors.draw_arc(o, 2.0 + q.r * 2.0, 0, TAU, 10, c, 1.0)
			9:
				for r in [Rect2(-2, -1, 2, 2), Rect2(1, -1, 2, 2), Rect2(-1, 0, 3, 2), Rect2(0, 2, 1, 1)]:
					actors.draw_rect(Rect2(o + r.position, r.size), c)
	trails = trails.filter(func(q): return q.t < 0.95)


## Плиты летят из космоса и встают на место одна за другой
func _draw_asm() -> void:
	var sh := ship_state()
	if sh.size() != Ship.S_SIZE or sh[Ship.S_BI] < 0.0:
		return
	var k := sh[Ship.S_BT]
	for q in Ship.cells(int(sh[Ship.S_BI])):
		var left: float = (q[1] - k) / Ship.FLY
		if left <= -0.35 or left >= 1.0:
			continue
		var c: Vector2i = q[0]
		var o := (Vector2(c) * APT - ofs_px).round() + Vector2(APT, APT) * 0.5
		if left <= 0.0:
			# шов ещё горячий
			var hot := 1.0 + left / 0.35
			actors.draw_rect(Rect2(o - Vector2(APT, APT) * 0.5, Vector2(APT, APT)), Color(1.0, 0.75, 0.35, hot), false, 1.0)
			if hot > 0.5:
				for j in 3:
					var a := randf() * TAU
					actors.draw_rect(Rect2(o + Vector2.from_angle(a) * randf_range(3.0, 13.0), Vector2(1, 1)), Color(1.0, 0.85, 0.5))
			continue
		var h := Defs.hash2(c.x, c.y)
		var e := left * left
		var from := Vector2.from_angle(float(h % 628) * 0.01) * (70.0 + h % 60)
		var sz := APT * (1.0 + 1.1 * e)
		actors.draw_set_transform((o + from * e).round(), e * (3.0 if h & 1 else -3.0))
		var al := clampf((1.0 - left) * 4.0, 0.0, 1.0)
		actors.draw_rect(Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0.03, 0.04, 0.05, al))
		actors.draw_rect(Rect2(-Vector2(sz, sz) * 0.5 + Vector2(1, 1), Vector2(sz - 2.0, sz - 2.0)), Color(0.46, 0.50, 0.56, al))
		actors.draw_rect(Rect2(-Vector2(sz, sz) * 0.5 + Vector2(1, 1), Vector2(sz - 2.0, 2.0)), Color(0.78, 0.84, 0.90, al))
		actors.draw_rect(Rect2(Vector2(-sz * 0.2, -1), Vector2(sz * 0.4, 2)), Color(0.95, 0.55, 0.18, al))
	actors.draw_set_transform(Vector2.ZERO)


func _draw_gear(o: Dictionary, st: int) -> void:
	var m := Gear.model(o, st)
	var tex := rigs.gear_tex(m)
	var big: bool = GearModels.SHIP.has(m)
	# при сборке корабля прибор опускается сверху
	var up := 110.0 * pow(1.0 - clampf(Ship.landed(o, ship_state()), 0.0, 1.0), 2.0)
	_blit(tex, Rigs.gear_region(m), Gear.mid(o) + Vector2(0, 0.32), Rigs.gear_foot(), up, Color.WHITE, 62.0 if big else 34.0)


## Здание снаружи: исчезает, когда игрок внутри, и просвечивает, если он за ним
func _draw_house(i: int) -> void:
	var r := WorldGen.house_rect(game.world.hatches[i], i)
	var a: float = house_a.get(i, 1.0)
	var foot_p := Vector2(r.position.x + r.size.x * 0.5, r.end.y)
	var th := BunkerGen.theme_of(i)
	var tint := Color(1, 1, 1, a)
	# рисунок зданий собирает tools/huts.js: четыре вида на четыре планеты
	_blit(HUTS, Rect2(th * 285, int(game.snap.cp.get("pl", 0)) * 310, 285, 310), foot_p, 292.0, 0.0, tint, 0.0)
	_blit(HUT_DOORS, Rect2(th * 84, 0, 84, 74), foot_p + Vector2(WorldGen.door_dx(i), 0), 65.0, 0.0, tint, 0.0)


func _cab(k: int, x: int, y: int, up := 0.0, tint := Color.WHITE) -> void:
	_blit(rigs.cab_vp.get_texture(), Rect2(k * Rigs.CAB_W, 0, Rigs.CAB_W, Rigs.CAB_H), Vector2(x + 0.5, y + 1.0), Rigs.cab_foot(), up, tint, 0.0)


## Насколько платформа ушла с места в этот момент поездки. На поверхности она тонет в шахте, внизу — уходит под потолок
func _shift_of(l: float) -> float:
	if l == 0.0:
		return 0.0
	var k := 1.0 - absf(l) / Sim.LIFT_T
	var out := smoothstep(0.05, 0.30, k) if k < 0.5 else 1.0 - smoothstep(0.73, 0.95, k)
	return out * (56.0 if zone == 0 else -128.0)


func _cabin_back(x: int, y: int) -> void:
	var sh: float = lift_sh.get(Vector3i(x, y, zone), 0.0)
	var o := (Vector2(x - 1, y - 1) * APT - ofs_px).round()
	var pit := Rect2(o + Vector2(-1, 0), Vector2(APT * 3 + 2, APT * 2))
	if sh != 0.0:
		# открытая шахта: тёмный колодец, рёбра крепи бегут вверх, снизу свет
		actors.draw_rect(pit, Color(0.012, 0.016, 0.018))
		if sh > 0.0:
			for i in 7:
				var ry := fposmod(i * 11.0 - sh * 1.4, 77.0)
				if ry < pit.size.y - 2.0:
					var br := 0.34 * (1.0 - ry / pit.size.y) + 0.05
					actors.draw_rect(Rect2(pit.position + Vector2(2, ry), Vector2(pit.size.x - 4, 2)), Color(br, br * 1.08, br * 1.1))
			for i in 6:
				actors.draw_rect(Rect2(pit.position + Vector2(3 + i * 8.4, 0), Vector2(1, pit.size.y)), Color(0.12, 0.14, 0.15, 0.7))
			actors.draw_rect(Rect2(pit.position, Vector2(3, pit.size.y)), Color(0.16, 0.18, 0.18))
			actors.draw_rect(Rect2(pit.end - Vector2(3, pit.size.y), Vector2(3, pit.size.y)), Color(0.10, 0.11, 0.12))
		else:
			# внизу под поднятой платформой видна приёмная яма с буферами
			for i in 2:
				actors.draw_rect(Rect2(pit.position + Vector2(9 + i * 20, 10), Vector2(8, 8)), Color(0.35, 0.27, 0.10))
				actors.draw_rect(Rect2(pit.position + Vector2(11 + i * 20, 12), Vector2(4, 4)), Color(0.10, 0.10, 0.10))
	_cab(0, x, y)
	if sh > 0.0:
		clip_y = o.y + APT * 2.0
	var a := clampf(2.0 - absf(sh) / 64.0, 0.0, 1.0) if sh < 0.0 else 1.0
	_cab(1, x, y, -sh, Color(1, 1, 1, a))
	clip_y = 9999.0
	# тросы от барабана к платформе
	var top := o.y - 40.0
	for dx in [6.0, APT * 3.0 - 7.0]:
		var bot := minf(o.y + 9.0 + sh, o.y + APT * 2.0)
		if bot > top:
			actors.draw_line(Vector2(o.x + dx, top), Vector2(o.x + dx, bot), Color(0.05, 0.05, 0.05), 2.0)
			actors.draw_line(Vector2(o.x + dx, top), Vector2(o.x + dx, bot), Color(0.55, 0.58, 0.58), 1.0)


func _cabin_front(x: int, y: int) -> void:
	_cab(2 + roundi(4.0 * smoothstep(0.0, 1.0, lift_open.get(Vector3i(x, y, zone), 0.0))), x, y)


## Двери открываются, когда кто-то подходит, и закрываются на время поездки. Заодно прозрачность зданий.
func _update_lifts(s: Dictionary) -> void:
	var dt := get_process_delta_time()
	var cells: Array = []
	if zone > 0:
		cells.append(game.bunkers[zone - 1].ladder)
	else:
		for h in game.world.hatches:
			if Vector2(h).distance_to(cam) < 40.0:
				cells.append(h)
	for c in cells:
		var want := 0.0
		var sh := 0.0
		for p in s.pl:
			if int(p[Defs.P_Z]) != zone:
				continue
			var d := Vector2(p[Defs.P_X], p[Defs.P_Y]).distance_to(Vector2(c) + Vector2(0.5, 0.8))
			var l := absf(float(p[Defs.P_LIFT]))
			if d < 1.8 and l > 0.0:
				# в начале поездки ворота закрываются, в конце открываются
				want = -1.0 if l > Sim.LIFT_T * 0.08 else 1.0
				sh = _shift_of(float(p[Defs.P_LIFT]))
				break
			if d < 3.6:
				want = 1.0
		var key := Vector3i(c.x, c.y, zone)
		lift_sh[key] = sh
		lift_open[key] = move_toward(lift_open.get(key, 0.0), maxf(0.0, want), dt * 3.2)
	if zone == 0:
		for i in game.world.hatches.size():
			var hr := Rect2(WorldGen.house_rect(game.world.hatches[i], i))
			var want := 1.0
			if game.get("demo") == null and hr.grow(0.2).has_point(cam):
				want = 0.0
			elif cam.x > hr.position.x - 1.0 and cam.x < hr.end.x + 1.0 and cam.y > hr.position.y - 8.0 and cam.y <= hr.position.y:
				want = 0.35
			house_a[i] = move_toward(house_a.get(i, want), want, dt * 4.0)


## Клубы дыма от двигателей расходятся по площадке
func _rocket_smoke(st: int, cd: float) -> void:
	var base := ((Vector2(game.world.pad) + Vector2(0.5, 1.6)) * APT - ofs_px)
	var power := 1.0 if st == 4 else clampf(1.0 - cd / Campaign.LAUNCH_T, 0.45, 0.85)
	for i in 60:
		var h := Defs.hash2(i, 41)
		var a := TAU * float(h & 255) / 255.0
		var k := fmod(t * (0.35 + float((h >> 8) & 63) / 160.0) + float((h >> 14) & 255) / 255.0, 1.0)
		var d := (14.0 + 95.0 * k) * (0.5 + power)
		var p := base + Vector2(cos(a) * d, sin(a) * d * 0.55 - k * 16.0)
		var sz := (26.0 + 62.0 * k) * (0.7 + 0.5 * power)
		var hot := clampf(0.5 - k * 1.6, 0.0, 0.5) * 2.0
		var col := Color(0.55, 0.55, 0.58).lerp(Color(1.0, 0.55, 0.20), hot)
		col.a = minf(1.0, (1.0 - k) * 1.6) * (0.70 + 0.30 * power)
		var rr := sz * 0.46 * (1.0 - k * 0.3)
		col = Color(minf(1.0, col.r * 1.5), minf(1.0, col.g * 1.5), minf(1.0, col.b * 1.5), col.a)
		actors.draw_texture_rect_region(Art.shadow.atlas, Rect2(p - Vector2(rr, rr) * 0.5, Vector2(rr, rr)), Art.puff.region, col)


## Ракета на площадке; после пуска поднимается
func _draw_rocket(s: Dictionary) -> void:
	var c: Dictionary = s.cp
	# ливрею выбирает хост
	var livery := 0
	for q in s.pl:
		if int(q[Defs.P_ID]) == 1:
			livery = Defs.look_of(int(q[Defs.P_LOOK]), "rocket")
	var tex := rigs.rocket_tex(c.pr, int(c.st), livery)
	if int(c.st) >= 3:
		_rocket_smoke(int(c.st), float(c.cd))
	var up := 0.0
	if int(c.st) == 4:
		var k := clampf(6.0 - float(c.cd), 0.0, 6.0)
		up = k * k * 26.0
	elif int(c.st) == 3:
		up = randf() * 1.5
	_blit(tex, Rect2(0, 0, Rigs.ROCKET_W, Rigs.ROCKET_H), Vector2(game.world.pad) + Vector2(0.5, 1.0), Rigs.rocket_foot(), up, Color.WHITE, 110.0 if up < 40.0 else 0.0)


func _draw_actor(s: Dictionary, a: Array) -> void:
	if a[1] == 3:
		_draw_rocket(s)
		return
	if a[1] == 4:
		_draw_house(a[2])
		return
	if a[1] == 9:
		var hc: Vector2i = game.world.hatches[a[2]]
		Shaft.mouth(actors, WorldGen.entry_kind(a[2]), (Vector2(hc) * APT - ofs_px).round(), _pl(), THEME_COL[BunkerGen.theme_of(a[2])], t, lift_open.get(Vector3i(hc.x, hc.y, 0), 0.0))
		return
	if a[1] == 8:
		_draw_gear(a[2][0], a[2][1])
		return
	if a[1] == 7:
		ForgeView.station(self, s, a[2])
		return
	if a[1] == 5:
		_quest_thing(a[2])
		return
	if a[1] == 6:
		var ev: PackedFloat32Array = s.ev
		var kd := int(ev[a[2][1]])
		var stt: float = ev[a[2][1] + 4]
		var pn: String = SPOT[kd][0]
		if kd == Happen.TELE and stt >= 1.0:
			pn = "tele_on"
		elif kd == Happen.ALTAR and stt >= 1.0:
			pn = "altar_out"
		elif kd == Happen.SIREN and stt > 0.0 and stt < 1.0:
			pn = "siren_on" if int(t * 3.0) % 2 == 0 else "siren"
		_prop(pn, a[2][0] + Vector2(0, 0.35), Color.WHITE, 0.0 if kd == Happen.LAIR or kd == Happen.DIG else 38.0)
		return
	if a[1] == 0:
		_draw_astronaut(a[2])
	elif a[1] == 1:
		var en: PackedFloat32Array = s.en
		var k: int = a[2]
		var type := int(en[k])
		var pos := Vector2(en[k + 1], en[k + 2])
		var id := int(en[k + 7])
		var tint := Color.WHITE
		var boss: bool = Defs.ENEMIES[type].has("boss")
		var raw := int(en[k + 6])
		var elite := raw / 10
		var hasted := raw % 10 >= 5
		var flag := raw % 5
		if flag == 1:
			tint = Color(1.7, 1.5, 1.5) if boss else Color(4, 4, 4)
		elif flag == 2:
			tint = Color(1.6, 1.0, 0.4)
		elif flag == 3:
			tint = Color(0.60, 1.0, 1.7)
		elif type == 3:
			tint = Color.WHITE * (1.1 + 0.4 * sin(t * 10.0 + id))
			tint.a = 1.0
		var up := 14.0 + sin(t * 4.0 + id) * 3.0 if type == 5 else 0.0
		var foot := pos + Vector2(0, 0.8 if boss else 0.25)
		var cell := Rigs.cell(type)
		if elite > 0 or hasted:
			# аура под ногами: цвет говорит, чем усилен
			var ac: Color = Defs.ELITE_COL[elite] if elite > 0 else Color(1.0, 0.75, 0.25)
			var ap := (foot * APT - ofs_px).round()
			var aw := cell * (0.55 + 0.05 * sin(t * 6.0 + id))
			actors.draw_texture_rect_region(Art.shadow.atlas, Rect2(ap - Vector2(aw * 0.5, aw * 0.25), Vector2(aw, aw * 0.5)), Art.glow.region, Color(ac.r, ac.g, ac.b, 0.95 if elite > 0 else 0.45))
		var di := posmod(roundi(fdir.get(-id, 0.0) / TAU * Rigs.DIRS), Rigs.DIRS)
		_blit(rigs.sheet(type), Rect2(di * cell, 0, cell, cell), foot, rigs.monster_foot(type), up, tint, cell * (0.62 if boss else 0.50))
	else:
		var st: PackedFloat32Array = s.st
		var k: int = a[2]
		var hpf: float = st[k + 4]
		var pos := Vector2(st[k + 1], st[k + 2])
		var tint := Color(1, 1, 1).lerp(Color(0.8, 0.3, 0.25), 1.0 - hpf)
		if int(st[k]) == 2:
			_prop("camp", pos + Vector2(0, 0.3), Color.WHITE, 30.0)
		elif int(st[k]) == 0:
			_prop("barricade", pos + Vector2(0, 0.3), tint, 24.0)
		else:
			_prop("turret", pos + Vector2(0, 0.25), tint, 28.0)
			var g0 := ((pos + Vector2(0, 0.25)) * APT - ofs_px).round() - Vector2(0, 0.66 * cos(Rigs.PITCH) * Rigs.PPA)
			var gd := Vector2(cos(st[k + 5]), sin(st[k + 5]) * 0.7)
			actors.draw_line(g0, g0 + gd * 13.0, Color(0.02, 0.03, 0.03), 4.0)
			actors.draw_line(g0, g0 + gd * 12.0, Color(0.66, 0.74, 0.74), 2.0)


func _draw_astronaut(p: Array) -> void:
	var id := int(p[Defs.P_ID])
	if not poses.has(id):
		return
	var tex: Texture2D = poses[id]
	var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
	var foot_p := pos + Vector2(0, 0.2)
	var full := Rect2(0, 0, Rigs.PLAYER_PX, Rigs.PLAYER_PX)
	if int(p[Defs.P_ST]) == 1:
		# ранен: лежит на боку
		var sp := (foot_p * APT - ofs_px).round()
		actors.draw_texture_rect_region(Art.shadow.atlas, Rect2(sp - Vector2(28, 8), Vector2(56, 18)), Art.shadow.region)
		actors.draw_set_transform(sp, PI * 0.5)
		actors.draw_texture_rect_region(tex, Rect2(-Rigs.PLAYER_PX * 0.5 - 6, -Rigs.PLAYER_PX * 0.5, Rigs.PLAYER_PX, Rigs.PLAYER_PX), full, Color(1.0, 0.6, 0.6))
		actors.draw_set_transform(Vector2.ZERO)
		return
	# прыжок через воду идёт дугой, тень остаётся внизу
	var lk: float = p[Defs.P_LEAP]
	var leap_up := sin(PI * lk) * 26.0 if lk > 0.0 else 0.0
	var sh := _shift_of(float(p[Defs.P_LIFT]))
	if float(p[Defs.P_LIFT]) != 0.0:
		# едет на платформе вместе с ней
		var lc := Vector2i(9999, 9999)
		for c in ([game.bunkers[zone - 1].ladder] if zone > 0 else game.world.hatches):
			if Vector2(c).distance_to(pos) < Vector2(lc).distance_to(pos):
				lc = c
		var ek := WorldGen.entry_kind(zone - 1 if zone > 0 else game.world.hatches.find(lc))
		if sh > 0.0:
			clip_y = roundf((lc.y + 1) * APT - ofs_px.y)
			if ek > 0:
				# перелезает через край и уходит вниз, край его закрывает
				var o := sh / 56.0
				clip_y = roundf(lc.y * APT - ofs_px.y) + (-14.0 if ek == 2 else 1.0)
				sh = 58.0 * maxf(0.0, o - 0.25) / 0.75 - (30.0 if ek == 2 else 16.0) * minf(1.0, o * 4.0)
				if o < 0.25:
					clip_y = 9999.0
		_blit(tex, full, foot_p, Rigs.PLAYER_PX * 0.5 + Rigs.foot(0.95, Rigs.PPA), -sh, Color(1, 1, 1, clampf(2.0 - absf(sh) / 64.0, 0.0, 1.0) if sh < 0.0 else 1.0), 0.0 if sh != 0.0 else 30.0)
		clip_y = 9999.0
		return
	var tint := Color(2.2, 0.5, 0.5) if float(p[Defs.P_HURT]) > 0.0 else Color.WHITE
	var fx: PackedByteArray = p[Defs.P_FX]
	if fx.size() > 3 and tint == Color.WHITE:
		if fx[0] > 0:
			tint = Color(0.55, 0.85, 1.35)
		elif fx[2] > 0:
			tint = Color(1.5, 0.80 + 0.2 * sin(t * 20.0), 0.45)
		elif fx[3] > 0:
			tint = Color(0.75, 1.25, 0.60)
	_blit(tex, full, foot_p, Rigs.PLAYER_PX * 0.5 + Rigs.foot(0.95, Rigs.PPA), leap_up, tint, 30.0)
	if int(p[Defs.P_FL]) & 8:
		_put(Art.drone, Vector2(p[Defs.P_DX], p[Defs.P_DY]) + Vector2(0, 0.4), 24.0 + sin(t * 5.0) * 2.0)


func _ambient(s: Dictionary) -> Color:
	var c := _sky_light(s)
	return c.lerp(Color(0.30, 0.24, 0.40), 0.9 * clampf(float(s.get("dk", 0.0)), 0.0, 1.0)) if zone == 0 and int(s.tm[1]) == 0 else c


func _sky_light(s: Dictionary) -> Color:
	if zone > 0:
		var gc: Vector2i = game.bunkers[zone - 1].gen
		return Color(0.62, 0.64, 0.70) if game.maps[zone].at(gc.x, gc.y) == Defs.T.GEN_ON else Color(0.20, 0.22, 0.30)
	var day_c := Color(1.12, 1.14, 1.08)
	var dusk_c := Color(0.90, 0.58, 0.48)
	var night_c := Color(0.36, 0.44, 0.64)
	var dawn_c := Color(0.80, 0.62, 0.72)
	match int(game.cfg.get("planet", 0)):
		1:
			day_c = Color(0.98, 1.04, 1.14)
			night_c = Color(0.30, 0.40, 0.66)
		2:
			day_c = Color(1.30, 1.02, 0.88)
			night_c = Color(0.52, 0.34, 0.34)
		3:
			day_c = Color(0.86, 0.80, 1.02)
			night_c = Color(0.36, 0.32, 0.58)
		4:
			day_c = Color(1.10, 1.14, 1.34)
			night_c = Color(0.32, 0.38, 0.68)
		5:
			day_c = Color(0.70, 0.98, 1.0)
			night_c = Color(0.20, 0.42, 0.56)
		6:
			day_c = Color(1.14, 0.86, 0.82)
			night_c = Color(0.52, 0.26, 0.32)
	var ph: float = s.tm[2]
	if int(s.tm[1]) == 0:
		var dl := Defs.DAY_LEN
		if ph > dl - 20.0:
			var k := (ph - (dl - 20.0)) / 20.0
			return day_c.lerp(dusk_c, k * 2.0) if k < 0.5 else dusk_c.lerp(night_c, (k - 0.5) * 2.0)
		if ph < 10.0 and int(s.tm[0]) > 1:
			return dawn_c.lerp(day_c, ph / 10.0)
		return day_c
	night_c = night_c.lerp(Color(0.85, 0.90, 1.0), float(Settings.data.night) * 0.35)
	var nl := Defs.NIGHT_LEN
	if ph > nl - 10.0:
		return night_c.lerp(dawn_c, (ph - (nl - 10.0)) / 10.0)
	return night_c


func _compute_light(s: Dictionary, g: Grid) -> void:
	amb = _ambient(s)
	lights.clear()
	var dark := amb.r < 0.8
	var view_r := Rect2(ofs - Vector2(8, 8), size / Vector2(cw, ch) + Vector2(16, 16))
	var L := lights
	# свои источники — в начало, чтобы не потерялись при лимите 32
	for p in s.pl:
		if int(p[Defs.P_Z]) != zone or int(p[Defs.P_ST]) == 2 or int(p[Defs.P_FL]) & 32:
			continue
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		L.append([pos, 3.5, Color(0.58, 0.60, 0.66), Vector2.RIGHT, 0.0])
		var fl := int(p[Defs.P_FL])
		if fl & 4 and dark and float(p[Defs.P_BAT]) > 0.0 and int(p[Defs.P_ST]) == 0:
			var aim := Vector2(p[Defs.P_AX], p[Defs.P_AY])
			if int(p[Defs.P_ID]) == game.my_id:
				aim = game.local_aim
			var d := (aim - pos).normalized()
			L.append([pos, 15.0, Color(1.25, 1.18, 0.95), d, 0.86])
		if fl & 1:
			L.append([pos, 4.0, Color(0.2, 0.7, 1.0), Vector2.RIGHT, 0.0])
		if fl & 8:
			L.append([Vector2(p[Defs.P_DX], p[Defs.P_DY]), 2.5, Color(0.6, 0.3, 0.9), Vector2.RIGHT, 0.0])
	for e in game.fx:
		if int(e.get("z", -1)) != zone:
			continue
		match e.type:
			"flash":
				if e.age < 0.07:
					L.append([Vector2(e.x, e.y), 4.5, Color(1.0, 0.85, 0.5) * (1.0 - e.age / 0.07), Vector2.RIGHT, 0.0])
			"boom":
				if e.age < 0.5:
					L.append([Vector2(e.x, e.y), e.r * 3.0, Color(1.0, 0.6, 0.2) * 1.5 * (1.0 - e.age / 0.5), Vector2.RIGHT, 0.0])
			"beam":
				if e.age < 0.15:
					L.append([Vector2(e.x1, e.y1), 3.0, (Color(1, 0.2, 0.2) if int(e.k) == 4 else Color(0.3, 0.9, 1.0)), Vector2.RIGHT, 0.0])
	var stl: PackedFloat32Array = s.st
	for k in range(0, stl.size(), 7):
		if int(stl[k]) == 2 and int(stl[k + 3]) == zone:
			L.append([Vector2(stl[k + 1], stl[k + 2]), 7.5, Color(1.0, 0.55, 0.20) * (0.85 + 0.15 * sin(t * 13.0 + k)), Vector2.RIGHT, 0.0])
	if zone == 0 and int(s.cp.st) >= 3:
		L.append([Vector2(game.world.pad) + Vector2(0.5, 1.5), 14.0, Color(1.2, 0.7, 0.35) * (0.8 + 0.3 * randf()), Vector2.RIGHT, 0.0])
	if zone == 0 and view_r.has_point(game.world.crash):
		var fl2 := 0.8 + 0.2 * sin(t * 13.0) * sin(t * 7.3)
		L.append([game.world.crash, 7.0, Color(1.0, 0.5, 0.15) * fl2, Vector2.RIGHT, 0.0])
	var en: PackedFloat32Array = s.en
	for k in range(0, en.size(), 8):
		if int(en[k + 3]) == zone and Defs.ENEMIES[int(en[k])].has("boss"):
			L.append([Vector2(en[k + 1], en[k + 2]), 6.0, Color(1.0, 0.2, 0.6).lerp(Defs.ENEMIES[int(en[k])].c, 0.6) * 0.8, Vector2.RIGHT, 0.0])
	var evl: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	for k in range(0, evl.size(), 6):
		var lp := Vector2(evl[k + 1], evl[k + 2])
		if int(evl[k + 3]) == zone and int(evl[k]) != Happen.DIG and int(evl[k]) != Happen.LAIR and view_r.has_point(lp):
			var lc: Color = SPOT[int(evl[k])][1]
			L.append([lp, 3.2 if int(evl[k]) == Happen.BOT else 4.8, lc * 0.75, Vector2.RIGHT, 0.0])
	if zone > 0 and not forge().is_empty():
		ForgeView.lights(self, s, L)
	if asm_k > 0.0 and ship_state().size() == Ship.S_SIZE and ship_state()[Ship.S_BI] >= 0.0:
		L.append([asm_at, 9.0, Color(1.0, 0.80, 0.55) * randf_range(0.7, 1.2), Vector2.RIGHT, 0.0])
	if zone > 0:
		var gl := Gear.objs(game.bunkers[zone - 1])
		var gs := Gear.states(s, zone)
		for i in gl.size():
			var o: Dictionary = gl[i]
			var gp := Gear.mid(o)
			if L.size() > 40 or not view_r.has_point(gp) or Ship.landed(o, ship_state()) < 0.5:
				continue
			var on: int = gs.get(i, 0)
			if o.k == Gear.DECOR:
				L.append([gp, 2.4, Gear.DECOR_GLOW[clampi(int(o.get("v", 0)), 0, 6)] * 0.55, Vector2.RIGHT, 0.0])
			elif Gear.GLOW.has(o.k):
				var gc: Array = Gear.GLOW[o.k]
				var c0: Color = gc[0] if o.k != Gear.SENTRY else [Color(0.4, 0.4, 0.4), Color(1.0, 0.25, 0.18), Color(0.35, 1.0, 0.5)][clampi(on, 0, 2)]
				var dim := 1.0 if on == 0 or o.k == Gear.SENTRY or o.k == Gear.MODULE else 0.3
				L.append([gp + Vector2(0, 0.3), gc[1], c0 * dim * (0.85 + 0.15 * sin(t * 2.6 + i)), Vector2.RIGHT, 0.0])
	if zone == 0 and near_house >= 0 and house_a.get(near_house, 1.0) < 0.9:
		# потолочные лампы в здании: холл и комнаты
		var hc := WorldGen.house_rect(game.world.hatches[near_house], near_house)
		var hk: float = 1.0 - house_a.get(near_house, 1.0)
		for q in [Vector2(4.5, 8.8), Vector2(12.5, 8.8), Vector2(3.5, 3.5), Vector2(13.5, 3.5)]:
			L.append([Vector2(hc.position) + q, 7.0, Color(0.72, 0.64, 0.48) * hk * (0.96 + 0.04 * sin(t * 23.0 + q.x)), Vector2.RIGHT, 0.0])
	# светящиеся тайлы в кадре
	var x0 := maxi(0, floori(view_r.position.x))
	var y0 := maxi(0, floori(view_r.position.y))
	var x1 := mini(g.w - 1, ceili(view_r.end.x))
	var y1 := mini(g.h - 1, ceili(view_r.end.y))
	light_frame += 1
	if light_frame % 6 == 0 or tl_zone != zone:
		tl_zone = zone
		glow_tiles.clear()
		for y in range(maxi(0, y0 - 1), mini(g.h - 1, y1 + 1) + 1):
			for x in range(x0, x1 + 1):
				var tq := g.t[y * g.w + x]
				if tq == Defs.T.FIRE or tq == Defs.T.LAMP or tq == Defs.T.HATCH or tq == Defs.T.LADDER or GLOW_OF.has(tq):
					glow_tiles.append(Vector2i(x, y))
	for gt in glow_tiles:
			var x: int = gt.x
			var y: int = gt.y
			var tt := g.t[y * g.w + x]
			if tt == Defs.T.FIRE:
				if L.size() < 40:
					L.append([Vector2(x + 0.5, y + 0.5), 3.5, Color(1.0, 0.45, 0.1) * (0.8 + 0.3 * sin(t * 17.0 + x)), Vector2.RIGHT, 0.0])
			elif tt == Defs.T.LAMP:
				L.append([Vector2(x + 0.5, y + 1.8), 7.0, Color(0.80, 0.72, 0.52) * (0.95 + 0.05 * sin(t * 30.0 + x)), Vector2.RIGHT, 0.0])
			elif GLOW_OF.has(tt):
				if L.size() < 44:
					var gl2: Array = GLOW_OF[tt]
					L.append([Vector2(x + 0.5, y + 0.9), gl2[1], gl2[0] * (0.85 + 0.15 * sin(t * 3.0 + x)), Vector2.RIGHT, 0.0])
			elif tt == Defs.T.HATCH or tt == Defs.T.LADDER:
				L.append([Vector2(x + 0.5, y + 0.9), 6.5, Color(1.0, 0.78, 0.30) * (0.75 + 0.12 * sin(t * 3.0)), Vector2.RIGHT, 0.0])
	if dark:
		var bu: PackedFloat32Array = s.bu
		for k in range(0, bu.size(), 6):
			if L.size() >= MAX_LIGHTS:
				break
			if int(bu[k + 3]) == zone:
				L.append([Vector2(bu[k + 1], bu[k + 2]), 1.8, _bullet_col(int(bu[k])) * 0.7, Vector2.RIGHT, 0.0])


# ------------------------------------------------------------------ сущности

func _pl() -> int:
	return clampi(int(game.cfg.get("planet", 0)), 0, 6)


## Точка на экране (с запасом)?
func _seen(w: Vector2) -> bool:
	var p := w2s(w)
	return p.x > -60.0 and p.y > -60.0 and p.x < size.x + 60.0 and p.y < size.y + 60.0


## Комната апгрейдов в этом бункере
func forge() -> Dictionary:
	return game.bunkers[zone - 1].get("forge", {}) if zone > 0 and zone <= game.bunkers.size() else {}


func _spot_pos(ev: PackedFloat32Array, k: int) -> Vector2:
	var w := Vector2(ev[k + 1], ev[k + 2])
	if int(ev[k]) != Happen.BOT:
		return w
	return bots.get(int(ev[k + 5]), w)


## Подписи и шкалы у находок
func _draw_spots(s: Dictionary) -> void:
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	var dt := get_process_delta_time()
	for k in range(0, ev.size(), 6):
		var kd := int(ev[k])
		if kd == Happen.BOT:
			var id := int(ev[k + 5])
			var w := Vector2(ev[k + 1], ev[k + 2])
			var b: Vector2 = bots.get(id, w)
			bots[id] = w if b.distance_to(w) > 5.0 else b.lerp(w, minf(1.0, dt * 12.0))
			continue
		var pos := Vector2(ev[k + 1], ev[k + 2])
		if int(ev[k + 3]) != zone or not _seen(pos) or pos.distance_to(cam) > 5.5:
			continue
		var sp := w2s(pos)
		var stt := ev[k + 4]
		var col: Color = SPOT[kd][1]
		var tx: String = Happen.NAMES[kd]
		if (kd == Happen.ALTAR or kd == Happen.SIREN) and stt >= 1.0:
			tx = ""
		_text_c(sp.x, sp.y + 34.0, tx, col.lightened(0.25), 13)
		if stt > 0.0 and stt < 1.0:
			draw_rect(Rect2(sp.x - 34, sp.y + 40, 68, 7), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(sp.x - 33, sp.y + 41, 66.0 * stt, 5), col)


## Метки напарников: цвет — чей скафандр, за краем экрана стрелка и расстояние
func _draw_pings(s: Dictionary) -> void:
	var edge := Rect2(Vector2(60, 100), size - Vector2(120, 250))
	for q in game.pings:
		if q.z != zone:
			continue
		var a := clampf(8.0 - q.age, 0.0, 1.0)
		var col := ping_col(s, q.by)
		col.a = a
		var sp := w2s(q.pos)
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - q.age * 4.0)
		if not edge.has_point(sp):
			var c := edge.get_center()
			var dir := (sp - c).normalized()
			sp = c + dir * minf(edge.size.x * 0.5 / maxf(0.001, absf(dir.x)), edge.size.y * 0.5 / maxf(0.001, absf(dir.y)))
			draw_colored_polygon(PackedVector2Array([sp + dir * 30, sp + dir * 19 + dir.orthogonal() * 7, sp + dir * 19 - dir.orthogonal() * 7]), col)
			_text_c(sp.x, sp.y + 30, "%d м" % int(q.pos.distance_to(cam)), col, 12)
		else:
			var k := fmod(q.age, 1.2) / 1.2
			draw_arc(sp, cw * (0.4 + k), 0, TAU, 28, Color(col.r, col.g, col.b, a * (1.0 - k)), 2.5)
			sp.y -= 30.0 + 5.0 * sin(q.age * 5.0)
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-7, 9), sp + Vector2(7, 9), sp + Vector2(0, 22)]), col)
		ping_icon(self, sp, 11.0 * pop, col)


func ping_col(s: Dictionary, by: int) -> Color:
	for p in s.pl:
		if int(p[Defs.P_ID]) == by:
			return Defs.suit(int(p[Defs.P_COL])).lightened(0.2)
	return Color.WHITE


static func ping_icon(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(p, r, Color(0.02, 0.05, 0.05, 0.85 * col.a))
	ci.draw_arc(p, r, 0, TAU, 28, col, 2.0)
	ci.draw_circle(p, r * 0.4, col)


func _draw_items(s: Dictionary) -> void:
	var it: PackedFloat32Array = s.it
	for k in range(0, it.size(), 4):
		if int(it[k + 3]) != zone:
			continue
		var kind := int(it[k])
		var pos := Vector2(it[k + 1], it[k + 2])
		if not _seen(pos):
			continue
		# предмет как он есть: маленькая модель, цветное свечение под ней, вблизи — подпись
		var col: Color = Defs.ITEM_COL[kind]
		var l := _ent_light(pos, 0.60)
		var sp := w2s(pos).round()
		var bob := sin(t * 2.6 + pos.x * 2.0) * 3.0
		var big := kind == 15 or kind == 16 or kind == 14 or kind == Defs.CORE
		var gs := cw * (1.7 if big else 1.25)
		draw_texture_rect_region(Art.shadow.atlas, Rect2(sp - Vector2(gs, gs * 0.6) * 0.5, Vector2(gs, gs * 0.6)), Art.glow.region, Color(col.r, col.g, col.b, 0.55 + 0.15 * sin(t * 3.0 + pos.y)))
		var isz: float = Rigs.ITEM_W * px * (1.0 if big else 0.82)
		var src := Rect2(kind * Rigs.ITEM_W, 0, Rigs.ITEM_W, Rigs.ITEM_W)
		var dst := Rect2(sp - Vector2(isz * 0.5, isz * 0.66 + 4.0 + bob), Vector2(isz, isz))
		var tex := rigs.items_vp.get_texture()
		for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_texture_rect_region(tex, Rect2(dst.position + o * maxf(1.0, px * 0.7), dst.size), src, Color(0, 0, 0, 0.85))
		draw_texture_rect_region(tex, dst, src, Color(minf(1.0, l.r + 0.15), minf(1.0, l.g + 0.15), minf(1.0, l.b + 0.15)))
		if big or pos.distance_to(cam) < 5.0:
			_text_c(sp.x, sp.y + 17.0, Defs.ITEM_NAMES[kind], col.lightened(0.3), 12)


func _draw_enemies(s: Dictionary) -> void:
	var en: PackedFloat32Array = s.en
	var boss_hp := -1.0
	var boss_t := 6
	var near := 1e9
	for k in range(0, en.size(), 8):
		if int(en[k + 3]) != zone:
			continue
		var pos := Vector2(en[k + 1], en[k + 2])
		if Defs.ENEMIES[int(en[k])].has("boss") and pos.distance_to(cam) < minf(near, 40.0) and (en[k + 4] < 1.0 or pos.distance_to(cam) < 14.0 or not Defs.LAIR_BOSS.has(int(en[k]))):
			near = pos.distance_to(cam)
			boss_hp = en[k + 4]
			boss_t = int(en[k])
		if int(en[k + 5]) == 1 and pos.distance_to(cam) < 14.0:
			var id := int(en[k + 7])
			_glyph(pos, "°" if int(t * 4.0 + id) % 2 == 0 else ".", Color(0.75, 0.6, 0.45), true, 20)
	if boss_hp >= 0.0:
		var bw := 460.0
		var bp := Vector2((size.x - bw) * 0.5, 92)
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(bw + 6, 16)), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(bp, Vector2(bw * boss_hp, 10)), Defs.ENEMIES[boss_t].c.lerp(Color(0.92, 0.12, 0.30), 0.55))
		var pn := int(game.snap.cp.get("pl", 0))
		var guard: bool = pn == 1 and boss_t == 6
		_text_c(size.x * 0.5, 104, "ЛЕДЯНОЙ СТРАЖ" if guard else Defs.ENEMIES[boss_t].name.to_upper(), Color.WHITE, 13)


func _draw_bullets(s: Dictionary) -> void:
	var bu: PackedFloat32Array = s.bu
	var age := 0.0
	if game.sim == null:
		age = minf(0.1, Time.get_ticks_msec() / 1000.0 - game.snap_time)
	for k in range(0, bu.size(), 6):
		if int(bu[k + 3]) != zone:
			continue
		var kind := int(bu[k])
		var pos := Vector2(bu[k + 1], bu[k + 2]) + Vector2(bu[k + 4], bu[k + 5]) * age
		if not _seen(pos):
			continue
		var col := _bullet_col(kind)
		var gl := "•"
		match kind:
			1: gl = "·"
			2: gl = "∙"
			3:
				var ph := int(t * 20.0 + pos.x * 7.0) % 4
				gl = ["*", "+", "^", "°"][ph]
				col = Color(1.0, 0.3 + 0.5 * randf(), 0.05)
			4: gl = "o"
			6: gl = "·"
			7: gl = "●"
			8: gl = "◆"
			9: gl = "●"
			10: gl = ["*", "·", "°", "+"][int(t * 20.0 + pos.x * 7.0) % 4]
			11: gl = "◆"
			13: gl = "●"
			14: gl = "o"
			15:
				_disc(w2s(pos))
				continue
			16:
				var hv := Vector2(bu[k + 4], bu[k + 5]).normalized()
				draw_line(w2s(pos) - hv * cw * 0.9, w2s(pos), Color(0.1, 0.08, 0.05), 6.0)
				draw_line(w2s(pos) - hv * cw * 0.9, w2s(pos), col, 3.0)
				gl = "◆"
			17:
				_well(w2s(pos), Vector2(bu[k + 4], bu[k + 5]) == Vector2.ZERO)
				continue
			18: gl = "●"
			19: gl = "◆"
			20:
				_mine(w2s(pos), Vector2(bu[k + 4], bu[k + 5]) == Vector2.ZERO)
				continue
		_glyph(pos, gl, col, kind == 7 or kind == 4 or kind == 9 or kind == 11 or kind >= 13)


func _disc(p: Vector2) -> void:
	for i in 3:
		var a := t * 22.0 + TAU * i / 3.0
		draw_arc(p, cw * 0.42, a, a + 1.5, 7, Color(0.05, 0.08, 0.10), 8.0)
		draw_arc(p, cw * 0.42, a, a + 1.5, 7, Color(0.75, 0.97, 1.0), 4.0)
	draw_arc(p, cw * 0.62, 0, TAU, 16, Color(0.45, 0.90, 1.0, 0.30), 2.0)


func _well(p: Vector2, open: bool) -> void:
	var r := cw * (1.5 if open else 0.5)
	draw_circle(p, r * 0.62, Color(0.02, 0.0, 0.05, 0.92))
	for i in 4:
		var a := t * (7.0 - i) + i * 1.7
		draw_arc(p, r * (0.62 + i * 0.16), a, a + 2.6, 14, Color(0.78, 0.45 + i * 0.1, 1.0, 0.95 - i * 0.2), 3.0)
	if open:
		for i in 14:
			var f := fmod(t * 1.5 + i * 0.137, 1.0)
			var q := p + Vector2.from_angle(i * 2.4 + f * 2.0) * cw * 5.0 * (1.0 - f)
			_ch_at(q, "·", Color(0.85, 0.65, 1.0, f), _sf(), false)


func _mine(p: Vector2, lies: bool) -> void:
	draw_rect(Rect2(p - Vector2(cw, cw) * 0.34, Vector2(cw, cw) * 0.68), Color(0.06, 0.06, 0.07))
	draw_rect(Rect2(p - Vector2(cw, cw) * 0.26, Vector2(cw, cw) * 0.52), Color(0.34, 0.37, 0.38))
	var hot := not lies or fmod(t, 0.8) < 0.25
	draw_rect(Rect2(p - Vector2(cw, cw) * 0.10, Vector2(cw, cw) * 0.20), Color(1.0, 0.30, 0.15) if hot else Color(0.35, 0.08, 0.06))
	if lies and hot:
		draw_arc(p, cw * 0.9, 0, TAU, 18, Color(1.0, 0.35, 0.2, 0.35), 2.0)


func _draw_fx() -> void:
	_draw_quest_fx()
	for e in game.fx:
		if int(e.get("z", -1)) != zone:
			continue
		var a: float = e.age
		var pos := Vector2(e.get("x", 0.0), e.get("y", 0.0))
		if e.type != "beam" and e.type != "zap" and not _seen(pos):
			continue
		match e.type:
			"flash":
				if a < 0.05:
					_glyph(pos, "*", Color(1.0, 0.95, 0.6), false)
			"hit":
				if a < 0.08:
					_glyph(pos, "+", Color.WHITE, false)
			"spark":
				if a < 0.1:
					_glyph(pos, "'", Color(1.0, 0.9, 0.6), false)
			"beam":
				var life := 0.08 if int(e.k) == 4 else (0.22 if int(e.k) == 11 else 0.35)
				if a < life:
					var p1 := Vector2(e.x1, e.y1)
					var dv := p1 - pos
					var ang := fposmod(dv.angle(), PI)
					var gl := "-"
					if ang > PI * 0.125 and ang < PI * 0.375:
						gl = "\\"
					elif ang >= PI * 0.375 and ang < PI * 0.625:
						gl = "|"
					elif ang >= PI * 0.625 and ang < PI * 0.875:
						gl = "/"
					var col := Color(1.0, 0.25, 0.2) if int(e.k) == 4 else (Color(1.0, 0.92, 0.65) if int(e.k) == 11 else Color(0.5, 0.95, 1.0))
					col.a = 1.0 - a / life
					if int(e.k) == 5:
						draw_line(w2s(pos), w2s(p1), Color(0.6, 1.0, 1.0, col.a * 0.6), 2.0)
					if int(e.k) == 11:
						draw_line(w2s(pos), w2s(p1), Color(1.0, 0.95, 0.75, col.a), 2.5)
						continue
					var n := int(dv.length() / 0.5)
					for i in n:
						_glyph(pos + dv * (float(i) / maxf(1, n)), gl if int(e.k) == 4 else "=", col, false)
			"boom":
				if a < 0.5:
					var r: float = e.r * (0.3 + a / 0.5)
					var chars := ["*", "▒", "░", "·"]
					var ci := clampi(int(a / 0.125), 0, 3)
					var col := Color(1.0, 0.9, 0.4).lerp(Color(0.7, 0.2, 0.1), a / 0.5)
					var n := int(r * 8.0) + 6
					for i in n:
						var ang := TAU * i / n
						_glyph(pos + Vector2(cos(ang), sin(ang)) * r, chars[ci], col, false)
					if a < 0.15:
						_glyph(pos, "☼", Color(1, 1, 0.7))
			"die":
				if a < 0.45:
					var d: Dictionary = Defs.ENEMIES[int(e.t)]
					var col: Color = d.c
					col.a = 1.0 - a / 0.45
					for i in 8:
						var ang := TAU * i / 8.0 + float(int(e.x * 13.0)) * 0.7
						_glyph(pos + Vector2(cos(ang), sin(ang)) * a * 4.0, "·" if i % 2 else "'", col, false)
			"dust":
				if a < 0.4:
					for i in 8:
						var ang := TAU * i / 8.0
						_glyph(pos + Vector2(cos(ang), sin(ang)) * (0.5 + a * 4.0), "░", Color(0.7, 0.6, 0.45, 1.0 - a / 0.4), false)
			"chip":
				if a < 0.35:
					for i in 6:
						var ang := TAU * i / 6.0 + float(int(e.x * 17.0))
						_glyph(pos + Vector2(cos(ang), sin(ang) * 0.6) * a * 4.0 - Vector2(0, 0.7 - a * 2.0), "'" if i % 2 else "`", Color(0.95, 0.80, 0.55, 1.0 - a / 0.35), false)
			"fell":
				if a < 0.9:
					var stony := int(e.get("k", 0)) == 1
					if not stony and a < 0.55:
						# ствол заваливается набок
						var fa := -PI * 0.5 + (a / 0.55) * (a / 0.55) * PI * 0.5
						var b0 := w2s(pos + Vector2(0, 0.35))
						draw_line(b0, b0 + Vector2.from_angle(fa) * cw * 2.6, Color(0.30, 0.20, 0.12), 6.0)
						draw_circle(b0 + Vector2.from_angle(fa) * cw * 2.4, cw * 0.9, Color(FELL_COL[_pl()], 0.85))
					for i in 14:
						var h := Defs.hash2(i * 7 + int(e.x * 3.0), i + 3)
						var ang := TAU * i / 14.0
						var far := (1.0 + (h % 10) * 0.16) * minf(1.0, a * 3.0)
						var lc: Color = Color(0.55, 0.57, 0.58) if stony else (FELL_COL[_pl()].lightened(0.15) if i % 3 else Color(0.62, 0.45, 0.28))
						lc.a = 1.0 - a / 0.9
						_glyph(pos + Vector2(cos(ang) * far, sin(ang) * far * 0.6 + a * a * 0.8 - 0.3), ["%", "o", "#"][i % 3] if stony else ["*", "'", "/"][i % 3], lc, false)
			"mark":
				if a < 1.7:
					var rr: float = e.r * cw
					draw_arc(w2s(pos), rr, 0, TAU, 40, Color(1.0, 0.25, 0.12, 0.9), 3.0)
					draw_circle(w2s(pos), rr * a / 1.7, Color(1.0, 0.30, 0.10, 0.22))
					var k := 1.0 - a / 1.7
					var mp := w2s(pos) + Vector2(k * 260.0, -k * 620.0)
					draw_line(mp, mp + Vector2(22, -54), Color(1.0, 0.65, 0.25, 0.7), 7.0)
					draw_circle(mp, 8.0, Color(1.0, 0.85, 0.5))
			"zap":
				if a < 0.16:
					var pp: PackedFloat32Array = e.p
					for i in range(0, pp.size() - 3, 2):
						var z0 := w2s(Vector2(pp[i], pp[i + 1]))
						var z1 := w2s(Vector2(pp[i + 2], pp[i + 3]))
						var pts := PackedVector2Array([z0])
						var nn := maxi(3, int(z0.distance_to(z1) / 20.0))
						for m in range(1, nn):
							pts.append(z0.lerp(z1, float(m) / nn) + Vector2(randf_range(-9, 9), randf_range(-9, 9)))
						pts.append(z1)
						draw_polyline(pts, Color(0.45, 0.45, 1.0, 0.5 * (1.0 - a / 0.16)), 7.0)
						draw_polyline(pts, Color(0.88, 0.92, 1.0, 1.0 - a / 0.2), 2.0)
			"rope":
				if a < 0.35:
					draw_line(w2s(pos), w2s(Vector2(e.x1, e.y1)), Color(0.08, 0.06, 0.04, 1.0 - a / 0.35), 5.0)
					draw_line(w2s(pos), w2s(Vector2(e.x1, e.y1)), Color(0.95, 0.80, 0.50, 1.0 - a / 0.35), 2.0)
			"shout":
				if a < 0.34:
					var sk0: float = a / 0.34
					for m in 4:
						var mr: float = e.r * cw * clampf(sk0 * 1.25 - m * 0.12, 0.05, 1.0)
						draw_arc(w2s(pos), mr, e.a - 0.55, e.a + 0.55, 18, Color(0.60, 0.88, 1.0, (1.0 - sk0) * (0.9 - m * 0.18)), 5.0 - m)
			"slash":
				if a < 0.16:
					var k0: float = e.a - 0.95 + 1.9 * a / 0.16
					for m in 4:
						draw_arc(w2s(pos), e.r * cw * (0.62 + m * 0.12), k0 - 0.75, k0 + 0.15, 14, Color(0.45, 1.0, 0.75, (1.0 - a / 0.16) * (0.3 + m * 0.2)), 3.0)
			"warn":
				if a < e.l:
					var wk: float = a / e.l
					draw_circle(w2s(pos), e.r * cw * wk, Color(1.0, 0.22, 0.12, 0.24))
					draw_arc(w2s(pos), e.r * cw, 0, TAU, 40, Color(1.0, 0.25, 0.12, 0.65 + 0.35 * sin(a * 24.0)), 3.0)
			"star":
				if a < e.l and a > e.l - 1.2:
					var sk: float = (e.l - a) / 1.2
					var mp2 := w2s(pos) + Vector2(sk * 300.0, -sk * 700.0)
					draw_arc(w2s(pos), cw * 0.7 * (1.0 - sk), 0, TAU, 24, Color(0.55, 1.0, 0.95, 0.8), 2.0)
					draw_line(mp2, mp2 + Vector2(40, -92), Color(0.55, 1.0, 0.95, 0.45), 5.0)
					_glyph(screen_to_world(mp2), "*", Color(0.85, 1.0, 1.0), false, 26)
			"wave":
				if a < 0.35:
					draw_arc(w2s(pos), (0.5 + a * 10.0) * cw, 0, TAU, 32, Color(0.4, 0.9, 1.0, 1.0 - a / 0.35), 3.0)
			"note":
				if a < 0.9:
					var nc: Color = SHROOM_COL[int(e.k)]
					var np := w2s(pos) + Vector2(sin(a * 7.0) * 9.0, -50.0 - a * 60.0)
					nc.a = 1.0 - a / 0.9
					draw_circle(np, 6.0, nc)
					draw_line(np + Vector2(5, 0), np + Vector2(5, -22), nc, 3.0)
					draw_line(np + Vector2(5, -22), np + Vector2(14, -15), nc, 3.0)
					draw_arc(w2s(pos), (0.6 + a * 2.6) * cw, 0, TAU, 30, Color(nc.r, nc.g, nc.b, nc.a * 0.7), 3.0)
			"dash":
				if a < 0.25:
					_glyph(pos, "≡", Color(0.8, 0.9, 1.0, 1.0 - a / 0.25), false)
			"txt":
				if a < 1.3:
					var sp := w2s(pos) + Vector2(0, -ch * 1.3 - a * 30.0)
					var col := Color(e.c)
					col.a = clampf(1.3 - a, 0.0, 1.0)
					_text_c(sp.x, sp.y, e.text, col, HUD_FS)


## Метка стройки: уголки вокруг клетки, куда встанет постройка, или кольцо сноса на своей
func _draw_build_mark() -> void:
	var m: Dictionary = game.mark
	if m.is_empty():
		return
	var a := w2s(Vector2(m.cell))
	var b := w2s(Vector2(m.cell) + Vector2.ONE)
	var col := Color(0.55, 1.0, 0.65) if m.ok else Color(1.0, 0.40, 0.32)
	col.a = 0.95 if m.hot else 0.42
	if m.own:
		col = Color(1.0, 0.78, 0.35, 0.9)
	var l := (b.x - a.x) * 0.28
	for q in [[a, 1, 1], [Vector2(b.x, a.y), -1, 1], [Vector2(a.x, b.y), 1, -1], [b, -1, -1]]:
		draw_line(q[0], q[0] + Vector2(l * q[1], 0), col, 2.0)
		draw_line(q[0], q[0] + Vector2(0, l * q[2]), col, 2.0)
	if m.get("fix", false) and not Settings.touch and m.hold <= 0.0:
		_text_c((a.x + b.x) * 0.5, b.y + (29 if m.own else 15), "%s: починить" % Settings.label(KEY_R), Color(0.60, 1.0, 0.70), 12)
	if m.own:
		var c := (a + b) * 0.5
		if m.hold > 0.0:
			draw_arc(c, cw * 0.75, -PI / 2, -PI / 2 + TAU * m.hold, 28, Color(1.0, 0.45, 0.30), 4.0)
		elif not Settings.touch:
			_text_c(c.x, b.y + 15, "держи ПКМ: снести", col, 12)


## Куда приземлишься, если нажать рывок у воды
func _draw_leap_mark() -> void:
	if zone != 0 or me.is_empty() or int(me[Defs.P_ST]) != 0 or float(me[Defs.P_DCD]) > 0.0 or float(me[Defs.P_LIFT]) != 0.0:
		return
	var pos := Vector2(me[Defs.P_X], me[Defs.P_Y])
	var dir: Vector2 = game.last_mv if game.last_mv.length() > 0.01 else (game.local_aim - pos)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var sk: PackedByteArray = me[Defs.P_SK]
	var rank := int(sk[Defs.skill_index("dash")]) if sk.size() > 0 else 0
	var far := Sim.leap_dist(game.maps[0], pos, dir, 9.0 + rank, int(game.cfg.get("planet", 0)))
	if far <= 0.0:
		return
	# показываем, только когда берег уже рядом
	var close := false
	for i in range(1, 8):
		var q0 := pos + dir * i * 0.5
		if game.maps[0].flags(floori(q0.x), floori(q0.y)) & Defs.F_WATER:
			close = true
	if not close:
		return
	var to := w2s(pos + dir * far)
	var from := w2s(pos)
	var col := Color(0.55, 0.95, 1.0, 0.85)
	for i in range(1, 12):
		var k := i / 12.0
		var q := from.lerp(to, k) - Vector2(0, sin(PI * k) * 26.0 * px)
		draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), col)
	draw_arc(to, cw * (0.45 + 0.05 * sin(t * 6.0)), 0, TAU, 24, col, 2.0)
	_text_c(to.x, to.y + cw * 0.95, "Пробел", col, 12)


## Меню: подписи над теми, кто в комнате
func _draw_room_names(s: Dictionary) -> void:
	for p in s.pl:
		if str(p[Defs.P_NAME]) != "":
			var sp := w2s(Vector2(p[Defs.P_X], p[Defs.P_Y]))
			_text_c(sp.x, sp.y - 43.0 * px, str(p[Defs.P_NAME]), Defs.suit(int(p[Defs.P_COL])).lightened(0.35), 16)


func _draw_players(s: Dictionary) -> void:
	for p in s.pl:
		if int(p[Defs.P_Z]) != zone or int(p[Defs.P_ST]) == 2 or int(p[Defs.P_FL]) & 32:
			continue
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		var col := Defs.suit(int(p[Defs.P_COL]))
		var fl := int(p[Defs.P_FL])
		var st := int(p[Defs.P_ST])
		var sp := w2s(pos)
		if float(p[Defs.P_LIFT]) != 0.0:
			continue
		if st == 1:
			_text_c(sp.x, sp.y - ch * 1.1, "РАНЕН %dс" % int(p[Defs.P_DT]), Color(1.0, 0.5, 0.4), 12)
			var rev: float = p[Defs.P_REV]
			if rev > 0.0:
				_text_c(sp.x, sp.y + ch * 1.4, "[" + _bar(10, rev / 3.0) + "]", Color(0.6, 1.0, 0.5), 12)
			continue
		if fl & 1:
			draw_arc(sp - Vector2(0, cw * 0.5), cw * 1.35, 0, TAU, 28, Color(0.4, 0.85, 1.0, 0.75 + 0.25 * sin(t * 15.0)), 2.0)
		var top := sp.y - 41.0 * px
		var k := clampf(float(p[Defs.P_HP]) / float(p[Defs.P_MHP]), 0.0, 1.0)
		_text_c(sp.x, top - 4, str(p[Defs.P_NAME]), col.lightened(0.3), 13)
		draw_rect(Rect2(sp.x - 23, top + 1, 46, 6), Color(0, 0, 0, 0.85))
		draw_rect(Rect2(sp.x - 22, top + 2, 44.0 * k, 4), Color(0.92, 0.26, 0.22).lerp(Color(0.42, 0.90, 0.46), smoothstep(0.15, 0.75, k)))


## Значок цели: 0 деталь, 1 топливо, 2 площадка, 3 станция (x.5 — уже запущена), 4 бункер
func goal_icon(ci: CanvasItem, p: Vector2, kind: float, r: float) -> Color:
	var k := int(kind)
	var col: Color = [Color(1.0, 0.85, 0.35), Color(1.0, 0.52, 0.20), Color(0.95, 0.97, 1.0), Color(0.45, 1.0, 0.70), Color(1.0, 0.80, 0.30), Color(1.0, 0.62, 0.92)][k]
	if k == 3 and kind < 3.2:
		col = Color(1.0, 0.45, 0.35)
	ci.draw_circle(p, r + 3.0, Color(0, 0, 0, 0.75))
	match k:
		0: ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), col)
		1:
			ci.draw_circle(p + Vector2(0, r * 0.25), r * 0.65, col)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.6, 0), p + Vector2(-r * 0.6, 0)]), col)
		2: ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.55, r * 0.8), p + Vector2(-r * 0.55, r * 0.8)]), col)
		3: ci.draw_arc(p, r * 0.7, 0, TAU, 20, col, 3.0)
		4:
			ci.draw_rect(Rect2(p - Vector2(r * 0.75, r * 0.3), Vector2(r * 1.5, r)), col)
			ci.draw_arc(p - Vector2(0, r * 0.25), r * 0.7, PI, TAU, 12, col, 3.0)
			ci.draw_rect(Rect2(p - Vector2(r * 0.25, 0), Vector2(r * 0.5, r * 0.7)), Color(0, 0, 0))
		5:
			var st5 := PackedVector2Array()
			for i in 10:
				st5.append(p + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * r * (1.15 if i % 2 == 0 else 0.5))
			ci.draw_colored_polygon(st5, col)
	return col


## Стрелки к известным целям: площадка, ближайшая деталь, ближайшее топливо, ближайшая станция
func _draw_goal_arrows(s: Dictionary) -> void:
	if zone != 0 or me.is_empty() or game.cfg.mode != "coop":
		return
	var mk: PackedFloat32Array = s.cp.mk
	var best := {}
	for i in range(0, mk.size(), 3):
		var k := int(mk[i])
		if k == 3 and mk[i] > 3.2:
			continue
		var d := Vector2(mk[i + 1], mk[i + 2]).distance_to(cam)
		if not best.has(k) or d < best[k][0]:
			best[k] = [d, i]
	var hb := -1
	var hd := 1e9
	for i in game.world.hatches.size():
		var hdist := Vector2(game.world.hatches[i]).distance_to(cam)
		if hdist < hd and i != Quest.SEA and not game.seen_bunkers.has(i + 1):
			hd = hdist
			hb = i
	if hb >= 0:
		mk = mk.duplicate()
		var dp := WorldGen.door_pos(game.world.hatches[hb], hb)
		mk.append_array([4.0, dp.x + 0.5, dp.y + 1.0])
		best[4] = [hd, mk.size() - 3]
	var rect := Rect2(Vector2(270, 100), size - Vector2(540, 250))
	for k in best:
		var i: int = best[k][1]
		var w := Vector2(mk[i + 1], mk[i + 2])
		var sp := w2s(w)
		if Rect2(Vector2.ZERO, size).has_point(sp):
			if k != 2 and not (k == 5 and best[k][0] < 5.0):
				goal_icon(self, sp + Vector2(0, -46 + sin(t * 3.0) * 4.0), mk[i], 8.0)
			continue
		var c := rect.get_center()
		var dir := (sp - c).normalized()
		var tx: float = rect.size.x * 0.5 / maxf(0.001, absf(dir.x))
		var ty: float = rect.size.y * 0.5 / maxf(0.001, absf(dir.y))
		var e := c + dir * minf(tx, ty)
		var col := goal_icon(self, e, mk[i], 10.0)
		var n := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([e + dir * 24, e + dir * 15 + n * 6, e + dir * 15 - n * 6]), col)
		_text_c(e.x, e.y + 28, "%d м" % int(best[k][0]), col, 12)


## Стрелки к союзникам, которые за краем экрана
func _draw_arrows(s: Dictionary) -> void:
	if game.cfg.mode != "coop" or me.is_empty():
		return
	_draw_goal_arrows(s)
	var inner := Rect2(Vector2(40, 90), size - Vector2(80, 230))
	var center := inner.get_center()
	var others_y := 108.0
	for p in s.pl:
		if int(p[Defs.P_ID]) == game.my_id or int(p[Defs.P_ST]) == 2:
			continue
		var col := Defs.suit(int(p[Defs.P_COL]))
		var name_s := str(p[Defs.P_NAME])
		if int(p[Defs.P_Z]) != zone:
			var where := "в бункере №%d" % int(p[Defs.P_Z]) if int(p[Defs.P_Z]) > 0 else "на поверхности"
			others_y += 18
			continue
		var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
		var sp := w2s(pos)
		if inner.has_point(sp):
			continue
		var dir := (sp - center).normalized()
		# точка пересечения луча с внутренним прямоугольником
		var tx := INF
		var ty := INF
		if absf(dir.x) > 0.001:
			tx = ((inner.end.x if dir.x > 0 else inner.position.x) - center.x) / dir.x
		if absf(dir.y) > 0.001:
			ty = ((inner.end.y if dir.y > 0 else inner.position.y) - center.y) / dir.y
		var edge := center + dir * minf(tx, ty)
		var pulse := 1.0 + 0.12 * sin(t * 6.0)
		var tip := edge + dir * 16.0 * pulse
		var side := Vector2(-dir.y, dir.x) * 10.0 * pulse
		var back := edge - dir * 6.0
		draw_colored_polygon(PackedVector2Array([tip + dir * 2, back + side * 1.25, back - side * 1.25]), Color(0, 0, 0, 0.85))
		draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), col)
		var dist := int(pos.distance_to(cam))
		var label := "%s %dм" % [name_s, dist]
		if int(p[Defs.P_ST]) == 1:
			label = "! %s РАНЕН %dм" % [name_s, dist]
		var lp := edge - dir * 26.0
		_text_c(lp.x, lp.y + 5, label, col if int(p[Defs.P_ST]) == 0 else Color(1, 0.4, 0.3), 13)


# ------------------------------------------------------------------ HUD


func skill_at(pos: Vector2) -> String:
	return hud.skill_at(pos)


func button_at(pos: Vector2) -> String:
	return hud.button_at(pos)


func _draw_cursor() -> void:
	if Settings.touch:
		_draw_touch_aim()
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not (fp_on() and shaft.on):
		var mp := size * 0.5 if fp_on() else get_local_mouse_position()
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			cursor.draw_line(mp + d * 5, mp + d * 14, Color(0, 0, 0, 0.8), 4.0)
			cursor.draw_line(mp + d * 6, mp + d * 13, C_ACC, 2.0)
		cursor.draw_rect(Rect2(mp - Vector2.ONE, Vector2(2, 2)), Color.WHITE)


# ------------------------------------------------------------------ задания планет

## Большие постройки заданий: вышка, бур, гриб-мать; и поющие грибы с зеркалами
func _quest_tile(s: Dictionary, g: Grid, tt: int, x: int, y: int) -> void:
	var w := Vector2(x + 0.5, y + 0.85)
	if tt == Defs.T.MIRROR:
		var mi: PackedByteArray = s.cp.get("q", {}).get("mi", PackedByteArray())
		var i: int = game.world.quest.mirrors.find(Vector2i(x, y))
		_prop("mirror1" if i >= 0 and i < mi.size() and mi[i] == 1 else "mirror0", w)
	elif tt == Defs.T.SHROOM:
		var i: int = game.world.quest.shrooms.find(Vector2i(x, y))
		var lit := false
		var ob: PackedFloat32Array = s.cp.get("q", {}).get("ob", PackedFloat32Array())
		for k in range(0, ob.size(), 4):
			lit = lit or (int(ob[k]) == Quest.O_LIT and int(ob[k + 3]) == i)
		var c: Color = SHROOM_COL[maxi(0, i)]
		_prop("shroom", w - Vector2(0, 0.12 if lit else 0.0), Color(c.r * 1.8, c.g * 1.8, c.b * 1.8) if lit else Color(c.r * 0.72, c.g * 0.72, c.b * 0.72))
	elif BIG_OF.has(tt):
		if tt == Defs.T.DRILL or tt == Defs.T.MOTHER:
			# постройка 3×3 рисуется один раз, от середины
			if g.at(x - 1, y) != tt or g.at(x + 1, y) != tt or g.at(x, y - 1) != tt or g.at(x, y + 1) != tt:
				return
			w.y += 0.6
		var d := cam - w
		var kind: String = BIG_OF[tt]
		var wpl := int(s.cp.get("pl", 0))
		if wpl == 4:
			kind = {Defs.T.TOWER_OFF: "mast_off", Defs.T.TOWER_ON: "mast_on", Defs.T.MOTHER: "coil"}.get(tt, kind)
		elif wpl > 4:
			kind = "shell" if wpl == 5 else "heart"
		if tt == Defs.T.DRILL and int(s.cp.get("q", {}).get("s", 0)) == 1:
			w.x += sin(t * 40.0) * 0.03
			kind = "drill_on"
		_blit(rigs.big_vp.get_texture(), rigs.big_region(kind), w, Rigs.big_foot(), 0.0, Color(1, 1, 1, 0.45 if absf(d.x) < 1.8 and d.y < -0.6 and d.y > -6.5 else 1.0), 60.0)
		rigs.big_seen = rigs.t


## То, что двигается: стержень, сердце, Росток
func _quest_thing(a: Array) -> void:
	var w: Vector2 = a[1]
	var held: bool = a[2] >= 1.0 and a[0] != Quest.O_SPROUT and a[0] != Quest.O_JELLY
	match a[0]:
		Quest.O_JELLY: _put_prop("jelly", w, 8.0 + sin(t * 1.8) * 5.0)
		Quest.O_ROD: _put_prop("pearl" if int(game.cfg.get("planet", 0)) == 5 else "rod", w, 30.0 if held else 0.0)
		Quest.O_ICE: _put_prop("heart_ice", w, 5.0 + sin(t * 3.0) * 3.0)
		Quest.O_FIRE: _put_prop("spark" if int(game.cfg.get("planet", 0)) == 4 else "heart_fire", w, 30.0 if held else 16.0 + sin(t * 3.0) * 2.0)
		Quest.O_SPROUT: _put_prop("sprout", w, absf(sin(t * 7.0)) * 4.0)


func _put_prop(kind: String, w: Vector2, up: float) -> void:
	rigs.props_seen = rigs.t
	_blit(rigs.props_vp.get_texture(), rigs.prop_region(kind), w + Vector2(0, 0.3), Rigs.prop_foot(), up, Color.WHITE, 22.0)


## Лучи храма, волны от вышек, пар бура, лечащий круг Ростка
func _draw_quest_fx() -> void:
	if zone != 0 or not game.world.has("quest") or game.world.quest.is_empty():
		return
	var q: Dictionary = game.snap.cp.get("q", {})
	var qw: Dictionary = game.world.quest
	var ob: PackedFloat32Array = q.get("ob", PackedFloat32Array())
	for i in range(0, ob.size(), 4):
		var p := w2s(Vector2(ob[i + 1], ob[i + 2]))
		if int(ob[i]) == Quest.O_CHARGE:
			draw_arc(p, 11.0 * cw, 0, TAU, 80, Color(0.45, 1.0, 0.65, 0.30 + 0.12 * sin(t * 4.0)), 2.0)
		elif int(ob[i]) == Quest.O_JELLY:
			draw_arc(p, 7.0 * cw, 0, TAU, 70, Color(0.45, 1.0, 0.95, 0.30 + 0.12 * sin(t * 2.0)), 2.0)
		elif int(ob[i]) == Quest.O_SPROUT:
			draw_arc(p, 5.0 * cw, 0, TAU, 60, Color(0.80, 0.55, 1.0, 0.25 + 0.1 * sin(t * 3.0)), 2.0)
	match int(game.snap.cp.get("pl", 0)):
		0:
			for c in qw.towers:
				if game.maps[0].at(c.x, c.y) != Defs.T.TOWER_ON:
					continue
				var p := w2s(Vector2(c) + Vector2(0.5, -5.6))
				for k in 3:
					var a := fmod(t * 0.7 + k / 3.0, 1.0)
					for sd in [0.0, PI]:
						draw_arc(p, 14.0 + a * 90.0, sd - 0.6, sd + 0.6, 16, Color(0.45, 1.0, 0.75, (1.0 - a) * 0.8), 3.0)
		1:
			if q.has("pr"):
				var p := w2s(Vector2(qw.drill) + Vector2(0.5, -2.4))
				var hot: float = q.pr[1]
				for k in 12:
					var a := fmod(t * (0.6 + hot) + k / 12.0, 1.0)
					draw_circle(p + Vector2(sin(k * 2.4) * (8.0 + a * 46.0), -a * 110.0), (5.0 + a * 16.0) * (0.5 + hot), Color(0.92, 0.95, 1.0, (1.0 - a) * (0.10 + 0.30 * hot)))
		2:
			if not q.has("mi") or int(q.s) > 0 or q.d:
				return
			var pts := Quest.trace(game.maps[0], qw.temple, qw.mirrors, q.mi)
			for i in pts.size() - 1:
				var a := w2s(Vector2(pts[i]) + Vector2(0.5, 0.40))
				var b := w2s(Vector2(pts[i + 1]) + Vector2(0.5, 0.40))
				var f := 0.85 + 0.15 * sin(t * 21.0 + i)
				draw_line(a, b, Color(1.0, 0.45, 0.12, 0.22 * f), 18.0)
				draw_line(a, b, Color(1.0, 0.65, 0.25, 0.55 * f), 8.0)
				draw_line(a, b, Color(1.0, 0.96, 0.80), 3.0)
				draw_circle(b, 7.0 + 2.0 * sin(t * 17.0), Color(1.0, 0.85, 0.5, 0.8))


## На телефоне вместо курсора — короткая линия туда, куда смотрит правый стик
func _draw_touch_aim() -> void:
	if me.is_empty() or game.touch == null or game.touch.look == Vector2.ZERO:
		return
	var p := w2s(Vector2(me[Defs.P_X], me[Defs.P_Y] - 0.4))
	var d: Vector2 = game.touch.last_dir
	for i in 7:
		cursor.draw_circle(p + d * (52.0 + i * 24.0), 3.2 - i * 0.3, Color(1.0, 0.75, 0.40, 0.75 - i * 0.09))
