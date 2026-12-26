extends Node
## Корень: переключает лобби и игру, разбирает отладочные флаги командной строки.

var lobby: Control
var game: Node
var ui_theme: Theme
var trace_t := 0


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Lucida Console", "DejaVu Sans Mono", "Courier New", "monospace"])
	f.hinting = TextServer.HINTING_LIGHT
	# вне Windows нужных шрифтов может не быть, поэтому берём свой
	var own: Font = load("res://fonts/CascadiaMono.ttf")
	f.fallbacks = [own]
	Defs.font = f if OS.get_name() == "Windows" and not OS.get_cmdline_user_args().has("--ownfont") else own
	ui_theme = Theme.new()
	ui_theme.default_font = Defs.font
	ui_theme.default_font_size = 16
	Net.game_start.connect(_on_start)
	Net.to_lobby.connect(func(): _show_lobby(""))
	Net.failed.connect(func(msg): _show_lobby(msg))
	_parse_args()
	Settings.apply()
	if Net.debug.has("shot") or Net.debug.has("models") or Net.debug.has("icon"):
		# тестовые окна не мешают: за краем экрана и без фокуса
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(6000, 200))
		if Net.debug.has("res"):
			var wh: PackedStringArray = Net.debug.res.split("x")
			get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	if Net.debug.has("mapshot"):
		_mapshot()
		return
	if Net.debug.has("icon"):
		_iconshot()
		return
	if Net.debug.has("wavs"):
		_wavdump()
		return
	if Net.debug.has("models"):
		_modelshot()
		return
	if Net.debug.has("speed"):
		Engine.time_scale = float(Net.debug.speed)
	_show_lobby("")
	if Net.debug.is_empty() or Net.debug.has("intro"):
		add_child(load("res://scripts/ui/intro.gd").new())
	_auto()


func _parse_args() -> void:
	if OS.has_feature("mobile") and not OS.is_debug_build():
		return  # на телефоне ключи запуска могло бы передать чужое приложение
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		Net.debug[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if Net.debug.has("seed"):
		Net.seed_ = int(Net.debug.seed)
	if Net.debug.has("planet"):
		Net.planet = int(Net.debug.planet)
	if Net.debug.has("name"):
		Net.my_name = Net.debug.name
	if Net.debug.has("color"):
		Net.my_color = int(Net.debug.color)
	if Net.debug.has("helmet"):
		Net.my_helmet = int(Net.debug.helmet)
	for k in Net.my_look:
		# --ship занят отладкой корабля, его раскраска — --deck
		var dk: String = "deck" if k == "ship" else k
		if Net.debug.has(dk):
			Net.my_look[k] = int(Net.debug[dk])
	if not OS.is_debug_build():
		# в сборке для игроков подсказки разработчика отключены
		for k in ["give", "grown", "night", "day", "ui", "stage", "prog", "bunker", "bz", "crate", "at", "dx", "dy", "ride", "fly", "leap", "bot", "hold", "up", "quest", "wavs", "icon", "models", "mapshot", "boss", "savetest", "auto", "play", "pace", "brief", "speed", "ship", "built", "asm", "cont", "dump", "guns", "deck", "fp", "yaw", "pitch", "off", "press", "menu", "tab", "trace", "pile"]:
			Net.debug.erase(k)


## --trace: печатает каждый долгий кадр и что в этот миг происходило в игре
func _process(_dt: float) -> void:
	if not Net.debug.has("trace") or game == null or game.view == null or game.view.me.is_empty():
		return
	var now := Time.get_ticks_usec()
	var ms := (now - trace_t) / 1000.0
	trace_t = now
	var v = game.view
	if ms > 28.0:
		print("ДОЛГО %d мс  t=%.2f зона=%d лифт=%.2f шахта=%s 3D=%s" % [ms, now / 1e6, v.zone, float(v.me[Defs.P_LIFT]), v.shaft.on, v.fp_on()])


func _auto() -> void:
	var d := Net.debug
	if d.has("cont"):
		print("ПРОДОЛЖИТЬ ", Saves.info(true), " ", Net.continue_game(true))
	elif d.has("solo"):
		Net.solo()
	elif d.has("host"):
		await Net.host(int(d.get("port", str(Net.DEFAULT_PORT))))
		if d.has("showcode"):
			print("CODE ", Net.room_code)
			if d.showcode != "1":
				# --showcode=путь: код в файл, для проверки собранной игры
				var cf := FileAccess.open(d.showcode, FileAccess.WRITE)
				if cf:
					cf.store_string(Net.room_code)
		if d.has("pvp"):
			Net.set_mode("pvp")
		var need := int(d.get("autostart", "0"))
		if need > 0:
			while Net.players.size() < need:
				await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(0.5).timeout
			Net.start_game()
	elif d.has("join"):
		_show_lobby(Net.join_text(d.join if d.join != "1" else "127.0.0.1"))
	if d.has("tab"):
		load("res://scripts/ui/settings_panel.gd").tab = int(d.tab)
	if d.has("menu"):
		lobby._go(d.menu)      # --menu=map: сразу открыть экран меню
	if d.has("shot"):
		await get_tree().create_timer(float(d.get("delay", "4"))).timeout
		if game and d.has("ripple"):
			await _ripple()
		if game and d.has("prof"):
			await _profile()
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(d.shot)
		if d.has("shot2"):
			if d.has("press"):
				# --press=V: нажать клавишу между двумя снимками, как это сделал бы игрок
				# WD — колёсико вниз, несколько нажатий — через запятую
				for k in d.press.split(","):
					if k == "WD":
						var mb := InputEventMouseButton.new()
						mb.button_index = MOUSE_BUTTON_WHEEL_DOWN
						mb.pressed = true
						mb.position = Vector2(300, 300)
						Input.parse_input_event(mb)
					else:
						var ev := InputEventKey.new()
						ev.keycode = OS.find_keycode_from_string(k)
						ev.physical_keycode = ev.keycode
						ev.pressed = true
						Input.parse_input_event(ev)
					await get_tree().create_timer(0.3).timeout
			await get_tree().create_timer(float(d.get("delay2", "4"))).timeout
			get_viewport().get_texture().get_image().save_png(d.shot2)
		print("FPS ", Engine.get_frames_per_second(), " game=", game != null, " players=", Net.players.size(), " process_ms=", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		get_tree().quit()


## Отладка: насколько меняется картинка, когда камера сдвигается на один арт-пиксель.
## Идеал — кадр просто смещается, разница 0; всё остальное глаз видит как рябь.
func _ripple() -> void:
	var v: Control = game.view
	game.show_pause = true
	v.hud.visible = false
	v.cursor.visible = false
	v.set_process(false)
	for scale in [v.phys, 2.4]:
		v.phys = scale
		v.px = scale / v.ui_f
		v.cw = v.px * v.APT
		v.ch = v.cw
		var c0: Vector2 = v.cam
		var shots: Array = []
		for k in 4:
			for f in 4:
				v.ofs_px = ((c0 * v.APT - v.size / v.px * 0.5)).floor() + Vector2(k, 0)
				v.ofs = v.ofs_px / v.APT
				v._update_shader(game.maps[v.zone])
				v.actors.queue_redraw()
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			shots.append(get_viewport().get_texture().get_image())
		var sum := 0.0
		var n := 0
		for k in range(1, 4):
			var sh := roundi(scale * k)
			for y in range(200, 800, 7):
				for x in range(500, 1400, 5):
					sum += absf(shots[k].get_pixel(x, y).get_luminance() - shots[0].get_pixel(x + sh, y).get_luminance())
					n += 1
		print("ripple phys=", scale, " diff=", snappedf(sum / n, 0.0001))


## Отладка: сколько времени занимает каждая часть кадра
func _profile() -> void:
	var v: Control = game.view
	var s: Dictionary = game.snap
	var g: Grid = game.maps[v.zone]
	var run := func(n: String, f: Callable):
		var t0 := Time.get_ticks_usec()
		for i in 20:
			f.call()
		print("  ", n, " ms=", snappedf((Time.get_ticks_usec() - t0) / 20000.0, 0.01))
	run.call("sim", func(): game.sim.update(1.0 / 60.0))
	run.call("snapshot", func(): game.sim.snapshot())
	run.call("motion", func(): v._track_motion(s))
	run.call("light", func(): v._compute_light(s, g))
	run.call("shader", func(): v._update_shader(g))
	var vps := {"root": get_viewport(), "scene": v.scene_vp, "props": v.rigs.props_vp, "player": v.rigs.players[1].vp}
	for i in 7:
		vps["sheet%d" % i] = v.rigs.sheets[i].vp
	for k in vps:
		RenderingServer.viewport_set_measure_render_time(vps[k].get_viewport_rid(), true)
	var acc := {}
	for i in 40:
		await get_tree().process_frame
		for k in vps:
			var rid: RID = vps[k].get_viewport_rid()
			var a: Array = acc.get(k, [0.0, 0.0])
			acc[k] = [a[0] + RenderingServer.viewport_get_measured_render_time_cpu(rid) / 40.0, a[1] + RenderingServer.viewport_get_measured_render_time_gpu(rid) / 40.0]
	for k in acc:
		print("  vp ", k, " cpu_ms=", snappedf(acc[k][0], 0.01), " gpu_ms=", snappedf(acc[k][1], 0.01))
	print("  draw_actors ms=", snappedf(v.prof_actors, 0.01), " draw_ui ms=", snappedf(v.prof_ui, 0.01))
	print("  enemies=", game.sim.enemies.size(), " lights=", v.lights.size())
	await get_tree().process_frame


## Иконка: шлем крупно, в визоре отражается дом
func _iconshot() -> void:
	var N := 512
	var r := Rigs.new()
	add_child(r)
	# трое: двое сзади по бокам, командир впереди. [цвет, шлем, поворот, охват камеры, сдвиг]
	var crew := []
	for q in [[7, 2, 0.34, 1.75, Vector2i(-126, -62)], [11, 3, 0.66, 1.75, Vector2i(126, -62)], [1, 1, 0.46, 1.66, Vector2i(0, 54)]]:
		var a := r._new_astronaut(q[0], q[1])
		a.vp.size = Vector2i(N, N)
		var cam: Camera3D = a.vp.get_child(0)
		cam.size = q[3]
		cam.position = Vector3(0, 1.50 + sin(0.12) * 25.0, cos(0.12) * 25.0)
		cam.rotation = Vector3(-0.12, 0, 0)
		a.root.rotation.y = -PI * q[2]
		for g in a.guns:
			g.visible = false
		crew.append([a, q[4]])
	for i in 6:
		await get_tree().process_frame
	var src := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for i in 3:
		var one: Image = crew[i][0].vp.get_texture().get_image()
		one.convert(Image.FORMAT_RGBA8)
		# тёмный контур отделяет переднего от задних
		var edge := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var c := one.get_pixel(x, y)
				if c.a > 0.4:
					edge.set_pixel(x, y, Color(0.02, 0.04, 0.05))
					if i < 2:
						one.set_pixel(x, y, Color(c.r * 0.96, c.g * 0.96, c.b * 0.98, 1.0))
		for o in [Vector2i(-9, 0), Vector2i(9, 0), Vector2i(0, -14), Vector2i(-7, -9), Vector2i(7, -9)]:
			src.blend_rect(edge, Rect2i(0, 0, N, N), crew[i][1] + o)
		src.blend_rect(one, Rect2i(0, 0, N, N), crew[i][1])
	var vp := SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Control.new()
	vp.add_child(c)
	var f: Font = Defs.font
	c.draw.connect(func():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.012, 0.05, 0.065)
		sb.set_corner_radius_all(96)
		sb.border_color = Color(1.0, 0.80, 0.36)
		sb.set_border_width_all(10)
		c.draw_style_box(sb, Rect2(4, 4, N - 8, N - 8))
		for i in 40:
			var h := Defs.hash2(i, 5)
			c.draw_circle(Vector2(30 + h % 450, 30 + (h >> 10) % 450), 1.5 + (h >> 20) % 3, Color(0.8, 0.95, 1.0, 0.5))
		var cw := 9
		var chh := 14
		var ramp := ".:;+xoXS#%@"
		for y in range(0, N, chh):
			for x in range(0, N, cw):
				var q := src.get_pixel(mini(N - 1, x + 4), mini(N - 1, y + 7))
				if q.a < 0.4 or y < 18 or y > N - 30 or x < 14 or x > N - 24:
					continue
				var l := q.get_luminance()
				c.draw_rect(Rect2(x, y, cw, chh), Color(q.r * 0.85, q.g * 0.85, q.b * 0.85))
				c.draw_char(f, Vector2(x, y + 12), ramp[clampi(int(sqrt(l) * 11.0), 0, 10)], 15, Color(minf(1, q.r * 1.7 + 0.06), minf(1, q.g * 1.7 + 0.06), minf(1, q.b * 1.7 + 0.06))))
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	# обрезаем по скруглённому квадрату
	for y in N:
		for x in N:
			var q := Vector2(absf(x - 255.5), absf(y - 255.5)) - Vector2(155, 155)
			if Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() > 96.0:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	out.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	out.save_png(Net.debug.icon)
	get_tree().quit()


## Отладка: выгрузить синтезированные звуки в файлы
func _wavdump() -> void:
	await Sfx.build_all()
	print("synth ms ", Time.get_ticks_msec())
	for k in Sfx.bank:
		Sfx.bank[k].save_to_wav(Net.debug.wavs + "/" + k + ".wav")
	get_tree().quit()


## Отладка: лист со всеми моделями
func _modelshot() -> void:
	Art.build()
	var r := Rigs.new()
	add_child(r)
	var n := Rigs.PLAYER_PX
	for k in 12:
		for i in 16:
			r.pose(i, i, (i + 5) % Defs.HELMETS.size(), Defs.pack_look({"visor": i % 9, "pattern": (i + 3) % 11, "pack": (i + 2) % 10, "gun": i % 12}), i % 6 if i < 8 else i + 5, Vector2.from_angle(TAU * i / 8.0), Vector2.from_angle(TAU * i / 8.0) * (5.6 if i > 7 else 0.0), 0.05, i == 15, false)
		for m in Defs.ENEMIES.size():
			r.sheet(m)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out := Image.create_empty(1420, 1000, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.12, 0.17, 0.16))
	var put := func(tex: Texture2D, y: int, x: int):
		var im := tex.get_image()
		im.convert(Image.FORMAT_RGBA8)
		out.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(x, y))
	for i in 16:
		put.call(r.players[i].vp.get_texture(), 0, i * n)
	var y := n
	for m in 6:
		put.call(r.sheet(m), y, 0 if m % 2 == 0 else 640)
		if m % 2 == 1:
			y += 95
	for m in range(7, Defs.ENEMIES.size()):
		put.call(r.sheet(m), y, 0 if m % 2 == 1 else 680)
		if m % 2 == 0:
			y += 104
	put.call(r.items_vp.get_texture(), 860, 0)
	put.call(r.props_vp.get_texture(), 905, 0)
	put.call(r.rocket_tex(1.0, 2, 0), 0, 1200)
	out.resize(2130, 1500, Image.INTERPOLATE_NEAREST)
	out.save_png(Net.debug.models)
	get_tree().quit()


func _mapshot() -> void:
	var t0 := Time.get_ticks_msec()
	var w := WorldGen.overworld(WorldGen.wid(Net.seed_, Net.planet), false)
	print("map gen ms: ", Time.get_ticks_msec() - t0, " bridges: ", w.bridges, " hatches: ", w.hatches.size(), " ruins: ", w.ruins.size())
	var img := WorldGen.image_of(w.grid)
	img.resize(900, 900, Image.INTERPOLATE_NEAREST)
	img.save_png(Net.debug.mapshot)
	var b := WorldGen.bunker(Net.seed_, 0)
	var bi := WorldGen.image_of(b.grid)
	bi.resize(BunkerGen.BW * 10, BunkerGen.BH * 10, Image.INTERPOLATE_NEAREST)
	bi.save_png(Net.debug.mapshot.replace(".png", "_bunker.png"))
	get_tree().quit()


func _show_lobby(msg: String) -> void:
	if Net.debug.has("auto"):
		print("СВЯЗЬ gd:0 ", Time.get_ticks_msec() / 1000, " ", msg)
	if game:
		Saves.write(game)
		remove_child(game)
		game.queue_free()
		game = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if lobby == null:
		lobby = load("res://scripts/ui/lobby.gd").new()
		lobby.theme = ui_theme
		add_child(lobby)
	lobby.visible = true
	lobby.drawn_sig = ""
	lobby.refresh()
	lobby.set_status(msg)
	if Net.debug.has("screen"):
		lobby.look_tab = Net.debug.get("tab", "helmet")
		lobby._go(Net.debug.screen)


func _on_start(cfg: Dictionary) -> void:
	if lobby:
		lobby.visible = false
	if game:
		remove_child(game)
		game.queue_free()
	game = load("res://scripts/core/game.gd").new()
	game.name = "Game"
	game.cfg = cfg
	add_child(game)
