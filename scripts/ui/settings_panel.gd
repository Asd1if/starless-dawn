extends VBoxContainer
## Панель настроек: одна и та же в меню и на паузе.

const L := preload("res://scripts/ui/lobby.gd")
const WIDTH := 500.0


const TABS := ["Звук", "Экран", "Игра", "Управление"]
static var tab := 0             # какую вкладку открывали в прошлый раз
var page: VBoxContainer
var tab_row: HBoxContainer
var paints: Array[Callable] = []


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	custom_minimum_size = Vector2(WIDTH, 0)
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	add_child(tab_row)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	page.custom_minimum_size = Vector2(WIDTH, 250)
	add_child(page)
	Settings.changed.connect(_repaint)
	_open(tab)


## Открыть вкладку
func _open(i: int) -> void:
	# пальцем управляют на экране: клавиш и мыши там нет
	tab = i if i < 3 or not Settings.touch else 0
	wait_key = 0
	key_btns.clear()
	paints.clear()
	for box in [tab_row, page]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for q in (3 if Settings.touch else 4):
		var b := _small(TABS[q])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		if q == tab:
			b.add_theme_color_override("font_color", L.ACC)
			b.add_theme_stylebox_override("normal", L._box(Color(0.30, 0.21, 0.05, 0.95), L.ACC))
		b.pressed.connect(func():
			Sfx.play("click", 0.7)
			_open(q))
		tab_row.add_child(b)
	match tab:
		0: _t_sound()
		1: _t_screen()
		2: _t_game()
		3: _t_keys()


func _repaint() -> void:
	for f in paints:
		f.call()


func _t_sound() -> void:
	_slider("Общая громкость", "master", 0.0, 1.0, 0.05)
	_slider("Музыка", "music", 0.0, 1.0, 0.05)
	_slider("Звуки", "sfx", 0.0, 1.0, 0.05)


func _t_screen() -> void:
	if not Settings.touch:
		_toggle("Полный экран (F11)", "fullscreen")
		_toggle("Вертикальная синхронизация", "vsync")
	_slider("Размер интерфейса", "ui", 0.7, 1.5, 0.05)
	_slider("Яркость ночи", "night", 0.0, 1.0, 0.05)
	_slider("Зернистость символов", "grain", 0.0, 1.0, 0.05)
	if not Settings.touch:
		_slider("Чёткость картинки 3D", "res3d", 0.4, 1.0, 0.05)
		_note("Если 3D тормозит, убавь чёткость.")


func _t_game() -> void:
	if not Settings.touch:
		_toggle("Вид от первого лица (3D)", "fp")
	_slider("Обзор при виде сверху", "view", 22, 46, 2)
	_toggle("Тряска камеры", "shake")


func _note(tx: String) -> void:
	var l := Label.new()
	l.text = tx
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", L.DIM)
	page.add_child(l)


func _row(tx: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := Label.new()
	l.text = tx
	l.custom_minimum_size = Vector2(230, 0)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", L.TXT)
	h.add_child(l)
	page.add_child(h)
	return h


func _slider(tx: String, key: String, a: float, b: float, st: float) -> void:
	var h := _row(tx)
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = st
	s.value = float(Settings.data[key])
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	s.focus_mode = FOCUS_NONE
	s.scrollable = false          # колёсико листает меню, а не сбивает ползунки
	var track := L._box(Color(0.08, 0.13, 0.13), Color(0.25, 0.4, 0.37, 0.6))
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", track)
	var fill := L._box(L.ACC.darkened(0.2), L.ACC, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	h.add_child(s)
	var v := Label.new()
	v.custom_minimum_size = Vector2(48, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 15)
	v.add_theme_color_override("font_color", L.DIM)
	var show := func(x: float): v.text = "%d м" % int(x) if key == "view" else "%d%%" % roundi(x * 100.0)
	show.call(s.value)
	h.add_child(v)
	s.value_changed.connect(func(x: float):
		show.call(x)
		if key == "ui":
			# масштаб меняем после отпускания, иначе ползунок убегает из-под мыши
			return
		Settings.put(key, x)
		if key != "music":
			Sfx.play("hover", 0.8, 1.0, 0.09))
	if key == "ui":
		s.drag_ended.connect(func(_c): Settings.put(key, s.value))


func _toggle(tx: String, key: String) -> void:
	var h := _row(tx)
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(90, 30)
	b.add_theme_font_size_override("font_size", 15)
	var paint := func():
		var on := bool(Settings.data[key])
		b.text = "вкл" if on else "выкл"
		b.add_theme_color_override("font_color", L.ACC if on else L.DIM)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, L._box(Color(0.30, 0.21, 0.05, 0.9) if on else Color(0.05, 0.09, 0.09, 0.9), L.ACC if on or st == "hover" else L.LINE))
	paint.call()
	b.pressed.connect(func():
		Settings.put(key, not bool(Settings.data[key]))
		Sfx.play("click", 0.7)
		paint.call())
	paints.append(paint)
	h.add_child(b)


var wait_key := 0
var key_btns := {}


func _small(tx: String) -> Button:
	var b := Button.new()
	b.text = tx
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", L.TXT)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, L._box(Color(0.05, 0.09, 0.09, 0.9), L.ACC if st == "hover" else L.LINE))
	return b


## Мышь и список клавиш в два столбца
func _t_keys() -> void:
	_slider("Скорость мыши в 3D", "look", 0.2, 3.0, 0.05)
	_note("Чтобы сменить клавишу, нажми на неё, потом на новую.")
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 8)
	page.add_child(g)
	for q in Settings.KEYS:
		var l := Label.new()
		l.text = q[1]
		l.custom_minimum_size = Vector2(140, 0)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", L.TXT)
		g.add_child(l)
		var b := _small("")
		b.custom_minimum_size = Vector2(88, 28)
		b.pressed.connect(func():
			wait_key = q[0]
			_paint_keys())
		g.add_child(b)
		key_btns[q[0]] = b
	_paint_keys()
	var r := _small("Вернуть как было")
	r.pressed.connect(func():
		Settings.binds.clear()
		Settings.put("binds", {})
		_paint_keys())
	page.add_child(r)


func _paint_keys() -> void:
	for k in key_btns:
		key_btns[k].text = "..." if wait_key == k else Settings.label(k, true)


func _input(ev: InputEvent) -> void:
	if wait_key == 0 or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	get_viewport().set_input_as_handled()
	var k: int = ev.physical_keycode
	# цифры, Esc, Enter и функциональные клавиши заняты самой игрой
	if k != KEY_ESCAPE and not (k >= KEY_0 and k <= KEY_9) and (k < KEY_SPECIAL or k in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_TAB, KEY_CAPSLOCK]):
		if k != KEY_SHIFT:
			Settings.bind(wait_key, k)
	wait_key = 0
	_paint_keys()
