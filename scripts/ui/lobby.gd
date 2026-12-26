extends Control
## Меню: главный экран, скафандр, карта, вход по коду, комната, достижения.

const ACC := Color(1.0, 0.80, 0.36)
const TXT := Color(0.86, 0.92, 0.90)
const DIM := Color(0.50, 0.60, 0.58)
const LINE := Color(0.30, 0.52, 0.48, 0.55)
const PANEL_W := 500.0

var demo: Node
var demo_seed := -1
var shade: Control
var column: VBoxContainer
var body: VBoxContainer
var foot: VBoxContainer        # нижние кнопки: видны всегда, не прокручиваются
var scroll: ScrollContainer
var logo_box: VBoxContainer
var status: Label
var screen := "main"
var drawn_sig := ""
var copied := 0.0
var look_tab := "helmet"
var rocket_prev: TextureRect = null
var gen_task := -1       # фоновая генерация карты, чтобы меню не замирало
var gen_seed := -1
var gen_out := {}
var t := 0.0
var sure := false
var show_code := false    # код комнаты закрыт точками, чтобы не светить его на стриме


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	shade = Control.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.draw.connect(_draw_shade)
	add_child(shade)
	column = VBoxContainer.new()
	column.position = Vector2(48, 40)
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var logo := Control.new()
	logo.custom_minimum_size = Vector2(PANEL_W, 104)
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	logo.draw.connect(func(): _draw_logo(logo))
	logo_box = VBoxContainer.new()
	logo_box.mouse_filter = MOUSE_FILTER_IGNORE
	logo_box.add_child(logo)
	logo_box.add_child(_gap(10))
	column.add_child(logo_box)
	get_tree().process_frame.connect(logo.queue_redraw)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	if Settings.touch:
		column.position = Vector2(48, 14)
	# что не поместилось по высоте, прокручивается пальцем или колёсиком
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(body)
	column.add_child(scroll)
	foot = VBoxContainer.new()
	foot.custom_minimum_size = Vector2(PANEL_W, 0)
	foot.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(foot)
	status = _label("", 15, Color(1.0, 0.62, 0.45))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(PANEL_W, 0)
	column.add_child(status)
	Net.lobby_updated.connect(refresh)
	Net.join_status.connect(set_status)
	visibility_changed.connect(_sync_demo)
	_sync_demo()
	refresh()


func _process(dt: float) -> void:
	t += dt
	if visible:
		Sfx.mood = "menu"
		Sfx.set_air("air%d" % Net.planet, 0.35)
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	shade.size = size
	_fit()
	shade.queue_redraw()
	if demo:
		demo.show_tab = look_tab if screen == "suit" else ""
		if is_instance_valid(rocket_prev) and rocket_prev and demo.view:
			rocket_prev.texture = demo.view.rigs.rocket_tex(1.0, 2, int(Net.trying.get("rocket", Net.my_look.rocket)))
	if gen_task >= 0 and WorkerThreadPool.is_task_completed(gen_task):
		WorkerThreadPool.wait_for_task_completion(gen_task)
		gen_task = -1
		if visible:
			if gen_seed == _wid():
				WorldGen.put_cache(gen_seed, gen_out.w)
			drawn_sig = ""
			refresh()
	if copied > 0.0:
		copied -= dt
		if copied <= 0.0:
			drawn_sig = ""
			refresh()


## Меню всегда целиком на экране: сначала чуть уменьшаем, а если и так тесно — прокручиваем середину
func _fit() -> void:
	status.visible = status.text != ""
	foot.visible = foot.get_child_count() > 0
	var room := size.y - (44.0 if Settings.touch else 84.0)
	var rest := 0.0
	for c in [logo_box, foot, status]:
		if c.visible:
			rest += c.get_combined_minimum_size().y + 10.0
	var need := body.get_combined_minimum_size().y
	var k := clampf(minf(room / (need + rest), (size.x - 60.0) / (PANEL_W + 14.0)), 0.8, 1.0)
	var h := minf(need, maxf(80.0, room / k - rest))
	scroll.custom_minimum_size = Vector2(PANEL_W + (14.0 if need > h + 0.5 else 0.0), h)
	column.scale = Vector2(k, k)
	column.size = Vector2.ZERO


func _input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE and screen != "main" and screen != "room":
		_go("main")
		get_viewport().set_input_as_handled()


## Фон живёт только пока меню на экране
func _sync_demo() -> void:
	if not visible:
		if demo:
			demo.queue_free()
			demo = null
			demo_seed = -1
		return
	if not WorldGen.ready_for(_wid()):
		if gen_task < 0:
			gen_seed = _wid()
			var out := {}
			gen_out = out
			var sd := gen_seed
			gen_task = WorkerThreadPool.add_task(func(): out["w"] = WorldGen._generate(sd))
		return
	if demo_seed != _wid():
		if demo:
			demo.queue_free()
		demo_seed = _wid()
		demo = load("res://scripts/ui/demo.gd").new()
		add_child(demo)
		move_child(demo, 0)
		demo.setup(Net.seed_)


func _exit_tree() -> void:
	if gen_task >= 0:
		WorkerThreadPool.wait_for_task_completion(gen_task)


## Логотип: планеты на орбите и рассвет в конце пути
func _draw_logo(c: Control) -> void:
	var f: Font = Defs.font
	c.draw_string(f, Vector2(0, 38), "STARLESS", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color.WHITE)
	c.draw_string(f, Vector2(0, 82), "DAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, ACC)
	var y := 67.0
	c.draw_line(Vector2(128, y), Vector2(476, y), Color(0.35, 0.5, 0.48, 0.6), 1.0)
	var n := Defs.PLANETS.size()
	for i in n:
		var col: Color = Defs.PLANETS[i].col
		var p := Vector2(150 + i * (232.0 / (n - 1)), y + sin(t * 1.2 + i * 1.4) * 2.5)
		var r: float = [11.0, 9.0, 12.0, 10.0, 9.5, 11.0, 12.0][i % 7]
		c.draw_circle(p, r + 4.0, Color(col.r, col.g, col.b, 0.14))
		c.draw_circle(p, r, col.darkened(0.45))
		c.draw_circle(p - Vector2(r, r) * 0.22, r * 0.74, col.darkened(0.1))
	# маленькая ракета летит от планеты к планете
	var k := fmod(t * 0.07, 1.0)
	var q := Vector2(lerpf(134.0, 424.0, k), y - 17.0 - 5.0 * sin(k * PI * 4.0))
	c.draw_colored_polygon(PackedVector2Array([q + Vector2(9, 0), q + Vector2(-5, -4), q + Vector2(-5, 4)]), Color.WHITE)
	c.draw_line(q + Vector2(-6, 0), q + Vector2(-12 - 4.0 * sin(t * 20.0), 0), Color(1.0, 0.6, 0.2), 3.0)
	# солнце встаёт из-за края
	var h := Vector2(446, y)
	var up := 1.0 + 0.06 * sin(t * 1.5)
	for i in 7:
		var a := PI + PI * (i + 0.5) / 7.0
		c.draw_line(h + Vector2(cos(a), sin(a)) * 21.0, h + Vector2(cos(a), sin(a)) * 28.0 * up, ACC, 2.0)
	var arc := PackedVector2Array()
	for i in 17:
		arc.append(h + Vector2(cos(PI + PI * i / 16.0), sin(PI + PI * i / 16.0)) * 16.0)
	c.draw_colored_polygon(arc, ACC)


func _wid() -> int:
	return WorldGen.wid(Net.seed_, Net.planet)


func _draw_shade() -> void:
	# затемнение слева под текст и тонкая рамка
	var w := PANEL_W + 200.0
	var n := 48
	for i in n:
		var k := float(i) / n
		shade.draw_rect(Rect2(w * k, 0, w / n + 1.0, size.y), Color(0.005, 0.02, 0.022, 0.93 * (1.0 - k * k * k)))
	shade.draw_line(Vector2(28, 40), Vector2(28, size.y - 40), LINE, 1.0)
	shade.draw_rect(Rect2(26, 40 + fmod(t * 60.0, maxf(1.0, size.y - 120.0)), 5, 40), Color(ACC.r, ACC.g, ACC.b, 0.7))
	var f: Font = Defs.font
	var hint := "Esc — назад" if screen != "main" and screen != "room" else "Кооп до 4 игроков · PvP · каждый раз новый мир"
	if Settings.touch or screen == "room":
		return
	shade.draw_string(f, Vector2(48, size.y - 22), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)


# ------------------------------------------------------------------ элементы

func _label(tx: String, fs := 16, col := TXT) -> Label:
	var l := Label.new()
	l.text = tx
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


static func _box(bg: Color, border: Color, bw := 1, left := -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	if left >= 0:
		s.border_width_left = left
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s


func _button(tx: String, cb: Callable, fs := 18, main := false) -> Button:
	var b := Button.new()
	b.text = tx
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if main else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", fs)
	var clear := Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", _box(Color(0.55, 0.38, 0.08, 0.85), ACC) if main else _box(Color(0.04, 0.09, 0.09, 0.55), Color(0.30, 0.52, 0.48, 0.35), 0, 2))
	b.add_theme_stylebox_override("hover", _box(Color(0.75, 0.52, 0.12, 0.95), Color.WHITE) if main else _box(Color(0.12, 0.20, 0.18, 0.9), ACC, 0, 6))
	b.add_theme_stylebox_override("pressed", _box(Color(0.20, 0.30, 0.26, 0.95), ACC, 0, 10))
	b.add_theme_stylebox_override("disabled", _box(Color(0.05, 0.07, 0.07, 0.5), Color(0.2, 0.25, 0.25, 0.4), 0, 2))
	b.add_theme_stylebox_override("focus", _box(clear, clear, 0))
	b.add_theme_color_override("font_color", TXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE if main else ACC)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.46, 0.45))
	if Settings.touch:
		b.mouse_filter = MOUSE_FILTER_PASS
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play("back" if tx in ["Назад", "Выйти"] else "click", 0.7))
	b.mouse_entered.connect(func():
		if not b.disabled:
			Sfx.play("hover", 0.55, 1.0, 0.03))
	return b


func _edit(tx: String, hint: String, fs := 18) -> LineEdit:
	var e := LineEdit.new()
	e.text = tx
	e.placeholder_text = hint
	e.add_theme_font_size_override("font_size", fs)
	e.add_theme_color_override("font_color", TXT)
	e.add_theme_stylebox_override("normal", _box(Color(0.02, 0.05, 0.05, 0.9), LINE))
	e.add_theme_stylebox_override("focus", _box(Color(0.03, 0.07, 0.07, 0.95), ACC))
	e.add_theme_stylebox_override("read_only", _box(Color(0.02, 0.04, 0.04, 0.8), LINE))
	return e


## Кнопка-глазик: прячет код за точками и показывает его
func _eye(e: LineEdit) -> Button:
	e.secret = not show_code
	e.secret_character = "•"
	var b := _button("", func(): pass, 16)
	b.custom_minimum_size = Vector2(46, 0)
	b.tooltip_text = "Показать или скрыть код"
	b.pressed.connect(func():
		show_code = not show_code
		e.secret = not show_code
		b.queue_redraw())
	b.draw.connect(func():
		var c := b.size * 0.5
		var col := ACC if show_code else DIM
		# глаз из «пикселей», как всё в игре
		var pic := ["...#####...", ".##.....##.", "#...###...#", "#...###...#", "#...###...#", ".##.....##.", "...#####..."]
		for y in 7:
			for x in 11:
				if pic[y][x] == "#":
					b.draw_rect(Rect2(c + Vector2(x - 5.5, y - 3.5) * 2.0, Vector2(2, 2)), col)
		if not show_code:
			for k in range(-5, 6):
				b.draw_rect(Rect2(c + Vector2(k * 2 - 2, -k * 2 - 1), Vector2(4, 2)), TXT))
	return b


func _row(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


func _wide(c: Control) -> Control:
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	return c


func _title(tx: String) -> void:
	body.add_child(_label(tx, 24, Color.WHITE))
	var l := ColorRect.new()
	l.color = LINE
	l.custom_minimum_size = Vector2(PANEL_W, 1)
	body.add_child(l)


func _go(s: String) -> void:
	Net.trying = {}
	sure = false
	show_code = false
	screen = s
	scroll.scroll_vertical = 0
	set_status("")
	drawn_sig = ""
	refresh()


func set_status(msg: String) -> void:
	if status:
		status.text = msg


# ------------------------------------------------------------------ экраны

func refresh() -> void:
	if body == null or not visible:
		return
	var conn := Net.connected and not Net.is_solo
	if conn and screen != "room":
		screen = "room"
		show_code = false
		set_status("")
	elif not conn and screen == "room":
		screen = "main"
	_sync_demo()
	# пересобираем экран, только если что-то изменилось: иначе сбивается ввод
	var sig := str([screen, Net.my_color, Net.my_helmet, Net.my_look, look_tab, Net.seed_, Net.planet, Net.mode, Net.players, Net.room_code, Net.room_status, copied > 0.0, sure, Net.retry_to, Net.joining, Updater.label() if screen == "main" else ""])
	if sig == drawn_sig:
		return
	drawn_sig = sig
	for box in [body, foot]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	logo_box.visible = screen in ["main", "join"]
	match screen:
		"main": _s_main()
		"join": _s_join()
		"suit": _s_suit()
		"map": _s_map()
		"ach": _s_ach()
		"set": _s_set()
		"room": _s_room()


func _s_main() -> void:
	if Updater.label() != "":
		body.add_child(_button(Updater.label(), func():
			var err: String = Updater.press()
			if err != "":
				set_status(err), 18, Updater.state == "ready"))
	if Net.back_to() != "" and not Net.joining and Net.retry_to == "":
		body.add_child(_button("Вернуться в игру", func():
			var err := Net.join_text(Net.back_to())
			if err != "":
				set_status(err), 22, true))
	if Net.retry_to != "":
		body.add_child(_button("Хватит, не возвращаться", func():
			Net.stop_retry()
			Net.leave()
			_go("main"), 18))
	var sv := Saves.info(true)
	if not sv.is_empty():
		body.add_child(_button("Продолжить: %s, день %d" % ["корабль «Заря»" if sv.get("ship", false) else Defs.PLANETS[int(sv.planet)].name, int(sv.day)], func():
			Net.save_profile()
			if not Net.continue_game(true):
				set_status("Сохранение не читается. Начни новую игру."), 22, true))
	body.add_child(_button("Играть одному" if sv.is_empty() else ("Точно? Прошлая кампания сотрётся" if sure else "Новая игра"), func():
		if not sv.is_empty() and not sure:
			sure = true
			drawn_sig = ""
			refresh()
			return
		sure = false
		Net.save_profile()
		Net.solo(), 22))
	body.add_child(_button("Создать комнату", _on_host, 22))
	body.add_child(_button("Войти по коду", func(): _go("join"), 22))
	body.add_child(_gap(6))
	body.add_child(_button("Скафандр", func(): _go("suit")))
	body.add_child(_button("Карта", func(): _go("map")))
	body.add_child(_button("Достижения и рекорды", func(): _go("ach")))
	body.add_child(_button("Настройки", func(): _go("set")))
	body.add_child(_button("Выход", func(): get_tree().quit()))
	body.add_child(_gap(6))
	body.add_child(_label("%s · лучший забег: %d ноч. · убийств: %d · версия %s" % [Net.my_name, int(Net.profile.best), int(Net.profile.kills), Updater.version()], 14, DIM))


func _on_host() -> void:
	Net.save_profile()
	set_status("Создаю комнату...")
	var err: String = await Net.host(Net.DEFAULT_PORT)
	set_status(err)


func _s_join() -> void:
	_title("ВОЙТИ ПО КОДУ")
	body.add_child(_label("Код присылает тот, кто создал комнату.", 15, DIM))
	var e := _edit("", "XXXX-XXXX-XXXX-XXXX", 26)
	e.max_length = 40
	var cr := _row()
	cr.add_child(_wide(e))
	cr.add_child(_eye(e))
	body.add_child(cr)
	var go := func(_tx := ""):
		Net.save_profile()
		var err := Net.join_text(e.text)
		if err != "":
			set_status(err)
	e.text_submitted.connect(go)
	var r := _row()
	r.add_child(_wide(_button("Вставить из буфера", func(): e.text = DisplayServer.clipboard_get().strip_edges().left(40), 16)))
	r.add_child(_wide(_button("Подключиться", go, 18, true)))
	body.add_child(r)
	body.add_child(_button("Назад", func():
		Net.leave()
		_go("main"), 16))
	if not Settings.touch:
		e.grab_focus.call_deferred()


func _suit_picker() -> void:
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 7)
	g.add_theme_constant_override("v_separation", 7)
	for i in 16:
		var taken := Net.connected and not Net.is_solo and Net.color_taken(i)
		var sel := i == Net.my_color
		var c := Defs.suit(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(55, 34)
		b.tooltip_text = Defs.SUIT_NAMES[i]
		b.disabled = taken
		b.text = "занят" if taken else ""
		b.add_theme_font_size_override("font_size", 11)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var k := c.darkened(0.7) if taken else (c.lightened(0.2) if st == "hover" else c)
			if st == "focus":
				k = Color(0, 0, 0, 0)
			var sb := _box(k, Color.WHITE if sel else Color(0, 0, 0, 0.6), 3 if sel else 1)
			sb.set_content_margin_all(2)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func(): Net.request_color(i))
		g.add_child(b)
	body.add_child(g)


const TABS := [["helmet", "Шлем"], ["visor", "Визор"], ["pattern", "Окрас"], ["pack", "Ранец"], ["gun", "Оружие"], ["rocket", "Ракета"], ["trail", "След"], ["ship", "Корабль"]]


## Вкладки внешности. Наведение примеряет вещь на космонавта справа, даже если она ещё закрыта
func _look_grid() -> void:
	var tabs := _row(4)
	for q in TABS:
		var b := _button(q[1], func():
			look_tab = q[0]
			refresh(), 14)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if look_tab == q[0]:
			b.add_theme_stylebox_override("normal", _box(Color(0.30, 0.21, 0.05, 0.95), ACC, 0, 0))
			b.add_theme_color_override("font_color", ACC)
		for st in ["normal", "hover", "pressed"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(st)
			sb.content_margin_left = 6
			sb.content_margin_right = 6
		tabs.add_child(_wide(b))
	body.add_child(tabs)
	var hb := _row(12)
	var g := GridContainer.new()
	g.columns = 1 if look_tab == "rocket" else 2
	g.add_theme_constant_override("h_separation", 8)
	var list := Net.options(look_tab)
	g.add_theme_constant_override("v_separation", 6 if list.size() < 11 else 3)
	for i in list.size():
		var h: Dictionary = list[i]
		var open := Net.look_open(look_tab, i)
		var sel := i == Net.chosen(look_tab)
		var slot := look_tab
		var b := _button(h.name if open else "%s · %s" % [h.name, h.desc], func(): Net.request_look(slot, i), 15 if open else 12)
		b.custom_minimum_size = Vector2(330 if look_tab == "rocket" else PANEL_W * 0.5 - 4, 34 if list.size() < 11 else 26)
		b.clip_text = true
		b.disabled = not open
		b.tooltip_text = "" if open else "Открыть: " + h.desc
		b.mouse_entered.connect(func(): Net.trying = {slot: i})
		b.mouse_exited.connect(func(): Net.trying = {})
		if sel:
			b.add_theme_color_override("font_color", ACC)
			b.add_theme_stylebox_override("normal", _box(Color(0.20, 0.15, 0.04, 0.9), ACC, 0, 6))
		var sw = h.get("col", h.get("m", h.get("a", h.get("visor"))))
		if sw is Color:
			# образец цвета справа на кнопке
			var c := ColorRect.new()
			c.color = sw if open else Color(sw.r, sw.g, sw.b, 0.45)
			c.mouse_filter = MOUSE_FILTER_IGNORE
			c.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			c.offset_left = -14
			b.add_child(c)
		g.add_child(b)
	hb.add_child(g)
	if look_tab == "rocket" and demo:
		rocket_prev = TextureRect.new()
		rocket_prev.custom_minimum_size = Vector2(150, 236)
		rocket_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rocket_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rocket_prev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(rocket_prev)
	body.add_child(hb)


func _s_suit() -> void:
	_title("СКАФАНДР")
	var r := _row()
	r.add_child(_label("Имя", 16, DIM))
	var e := _edit(Net.my_name, "Космонавт")
	e.max_length = 16
	e.text_changed.connect(func(tx): Net.my_name = tx)
	r.add_child(_wide(e))
	body.add_child(r)
	body.add_child(_label("Цвет · %s" % Defs.SUIT_NAMES[Net.my_color], 15, DIM))
	_suit_picker()
	_look_grid()
	foot.add_child(_button("Готово", func():
		Net.save_profile()
		_go("main"), 18, true))


func _map_preview(sz: float) -> TextureRect:
	if not WorldGen.ready_for(_wid()):
		var blank := TextureRect.new()
		blank.custom_minimum_size = Vector2(sz, sz)
		var l := _label("Рисую карту...", 16, DIM)
		l.position = Vector2(sz * 0.32, sz * 0.46)
		blank.add_child(l)
		return blank
	var w := WorldGen.preview(_wid())
	var img := WorldGen.image_of(w.grid)
	for h in w.hatches:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				img.set_pixel(clampi(h.x + dx, 0, WorldGen.W - 1), clampi(h.y + dy, 0, WorldGen.H - 1), Color(1.0, 0.82, 0.25))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			img.set_pixel(int(w.crash.x) + dx, int(w.crash.y) + dy, Color(1.0, 0.45, 0.2))
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(sz, sz)
	return tr


## Выбор планеты старта: открываются, когда долетишь
func _planet_row() -> void:
	# семь планет в два ряда
	var r := _row(6)
	for i in Defs.PLANETS.size():
		if i == 4:
			body.add_child(r)
			r = _row(6)
		var open := i <= int(Net.profile.get("planet", 0))
		var pl: Dictionary = Defs.PLANETS[i]
		var b := _button(pl.name if open else "закрыто", func(): Net.set_planet(i), 15)
		b.disabled = not open or not (Net.is_host() or not Net.connected)
		b.tooltip_text = pl.sub if open else "Долети сюда на ракете"
		if i == Net.planet:
			for st in ["font_color", "font_disabled_color"]:
				b.add_theme_color_override(st, pl.col)
		r.add_child(_wide(b))
	body.add_child(r)


func _s_map() -> void:
	_title("КАРТА %d×%d" % [WorldGen.W, WorldGen.H])
	var pr := _map_preview(330)
	pr.size_flags_horizontal = SIZE_SHRINK_BEGIN
	body.add_child(pr)
	body.add_child(_label("жёлтое — бункеры, оранжевое — корабль", 13, DIM))
	_planet_row()
	var r := _row()
	r.add_child(_label("Сид", 16, DIM))
	var e := _edit(str(Net.seed_), "")
	e.text_submitted.connect(func(tx): Net.set_seed(absi(int(tx)) % 1000000))
	r.add_child(_wide(e))
	r.add_child(_wide(_button("Другая карта", func(): Net.set_seed(randi() % 1000000), 16)))
	body.add_child(r)
	foot.add_child(_button("Готово", func(): _go("main"), 18, true))


func _s_set() -> void:
	_title("НАСТРОЙКИ")
	body.add_child(load("res://scripts/ui/settings_panel.gd").new())
	foot.add_child(_button("Готово", func(): _go("main"), 18, true))


func _s_ach() -> void:
	_title("ДОСТИЖЕНИЯ")
	for i in range(1, Defs.HELMETS.size()):
		var h: Dictionary = Defs.HELMETS[i]
		var have := mini(int(Net.profile.get(h.req[0], 0)), int(h.req[1]))
		var open := Net.helmet_open(i)
		var r := _row(10)
		var n := _label(h.name, 16, h.visor if open else DIM)
		n.custom_minimum_size = Vector2(120, 0)
		r.add_child(n)
		var d := _label(h.desc, 14, TXT if open else DIM)
		r.add_child(_wide(d))
		r.add_child(_label("открыт" if open else "%d/%d" % [have, int(h.req[1])], 14, ACC if open else DIM))
		body.add_child(r)
	body.add_child(_gap(4))
	_title("РЕКОРДЫ")
	var sc := Net.load_scores()
	if sc.is_empty():
		body.add_child(_label("Пока пусто. Переживи первую ночь.", 15, DIM))
	for i in mini(5, sc.size()):
		var e: Dictionary = sc[i]
		body.add_child(_label("%d.  %-16s  ночей %d   убийств %d" % [i + 1, str(e.get("name", "?")), int(e.nights), int(e.kills)], 15, ACC if i == 0 else TXT))
	foot.add_child(_button("Назад", func(): _go("main"), 16))


func _s_room() -> void:
	var host := Net.is_host()
	_title("КОМНАТА")
	if host:
		var lan := Net.debug.has("lan")
		var r := _row()
		var e := _edit(Net.room_code, "", 22)
		e.editable = false
		e.add_theme_color_override("font_uneditable_color", ACC)
		r.add_child(_wide(e))
		r.add_child(_eye(e))
		var b := _button("Скопировано" if copied > 0.0 else "Копировать", func():
			DisplayServer.clipboard_set(Net.room_code)
			copied = 2.0
			refresh(), 16)
		b.disabled = not Net.p2p.online() or lan
		r.add_child(b)
		body.add_child(r)
		var st := _label(Net.room_status, 13, Color(0.55, 1.0, 0.65) if Net.room_ok else Color(1.0, 0.72, 0.42))
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(st)
	# места игроков
	var ids := Net.players.keys()
	ids.sort()
	for i in 4:
		var pc := PanelContainer.new()
		if i < ids.size():
			var p: Dictionary = Net.players[ids[i]]
			var c := Defs.suit(int(p.color))
			pc.add_theme_stylebox_override("panel", _box(Color(c.r * 0.14, c.g * 0.14, c.b * 0.14, 0.9), c, 0, 6))
			var r := _row()
			r.add_child(_wide(_label(str(p.name) + ("  (ты)" if ids[i] == multiplayer.get_unique_id() else ""), 17, c.lightened(0.25))))
			r.add_child(_label(Defs.HELMETS[int(p.get("helmet", 0))].name + ("  · хост" if int(ids[i]) == 1 else ""), 13, DIM))
			pc.add_child(r)
		else:
			pc.add_theme_stylebox_override("panel", _box(Color(0.03, 0.05, 0.05, 0.6), Color(0.2, 0.28, 0.27, 0.6), 0, 2))
			pc.add_child(_label("свободно", 15, Color(0.34, 0.41, 0.40)))
		body.add_child(pc)
	_suit_picker()
	var m := _row()
	for md in [["coop", "Кооператив"], ["pvp", "PvP"]]:
		var b := _button(("● " if Net.mode == md[0] else "") + md[1], func(): Net.set_mode(md[0]), 16)
		b.disabled = not host
		if Net.mode == md[0]:
			b.add_theme_color_override("font_color", ACC)
			b.add_theme_color_override("font_disabled_color", ACC)
		m.add_child(_wide(b))
	if host:
		m.add_child(_wide(_button("Другая карта", func(): Net.set_seed(randi() % 1000000), 16)))
	body.add_child(m)
	if Net.mode == "coop":
		_planet_row()
	body.add_child(_label("Соберите ракету и улетите. Раненых можно поднять." if Net.mode == "coop" else "Каждый сам за себя: лута мало, монстры нападают на всех.", 13, DIM))
	var r2 := _row()
	r2.add_child(_button("Выйти", func(): Net.leave(), 16))
	if host:
		var sv := Saves.info(false) if Net.mode == "coop" else {}
		if not sv.is_empty():
			var cb := _button("Продолжить: %s, день %d" % ["корабль «Заря»" if sv.get("ship", false) else Defs.PLANETS[int(sv.planet)].name, int(sv.day)], func():
				if not Net.continue_game(false):
					set_status("Сохранение не читается, начните заново."), 15)
			cb.tooltip_text = "Играли: " + ", ".join(sv.names)
			r2.add_child(_wide(cb))
		r2.add_child(_wide(_button("НАЧАТЬ" if sv.is_empty() else "НОВАЯ", func(): Net.start_game(), 20, true)))
	else:
		r2.add_child(_wide(_label("Ждём, пока хост начнёт...", 16, ACC)))
	foot.add_child(r2)
