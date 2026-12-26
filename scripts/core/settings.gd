extends Node
## Настройки (автозагрузка "Settings"): громкость, экран, удобство. Хранятся в user://settings.json

signal changed

const PATH := "user://settings.json"
var data := {"master": 0.8, "music": 0.6, "sfx": 0.8, "fullscreen": false, "vsync": true, "view": 34.0, "grain": 0.6, "ui": 1.0, "night": 0.3, "shake": true, "fp": false, "look": 1.0, "res3d": 0.7, "binds": {}}
# клавиши: обычная клавиша действия -> та, на которую её переназначили
const KEYS := [[KEY_W, "Вверх"], [KEY_S, "Вниз"], [KEY_A, "Влево"], [KEY_D, "Вправо"], [KEY_SPACE, "Рывок"], [KEY_E, "Действие"], [KEY_Q, "Щит"], [KEY_F, "Еда"],
	[KEY_Y, "Бросить оружие"], [KEY_U, "Бросить патроны"], [KEY_X, "Стимулятор"], [KEY_C, "Дрон"], [KEY_L, "Фонарик"], [KEY_R, "Стена"], [KEY_T, "Турель"], [KEY_G, "Костёр"], [KEY_K, "Навыки"], [KEY_M, "Карта"], [KEY_V, "Сменить вид"]]
const RU := {"Q": "Й", "W": "Ц", "E": "У", "R": "К", "T": "Е", "Y": "Н", "U": "Г", "I": "Ш", "O": "Щ", "P": "З", "A": "Ф", "S": "Ы", "D": "В", "F": "А", "G": "П", "H": "Р", "J": "О", "K": "Л", "L": "Д", "Z": "Я", "X": "Ч", "C": "С", "V": "М", "B": "И", "N": "Т", "M": "Ь"}
var binds := {}
var touch := false          # управление пальцами: телефон или запуск с --touch


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	touch = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	if touch:
		data.view = 26.0
		if not OS.has_feature("mobile"):
			Input.emulate_touch_from_mouse = true
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			data.merge(d, true)
	if not (data.binds is Dictionary):
		data.binds = {}
	for k in data.binds:
		binds[int(k)] = int(data.binds[k])
	# окно по размеру монитора: на Full HD и больше открываемся крупнее
	if not OS.has_feature("mobile") and not data.fullscreen and DisplayServer.screen_get_size().x >= 1900 and not is_test():
		get_window().size = Vector2i(1600, 900)
		get_window().move_to_center()
	if not OS.has_feature("mobile") and not is_test():
		get_window().min_size = Vector2i(800, 500)
	apply.call_deferred()
	get_window().size_changed.connect(_scale_ui)


## Интерфейс растёт вместе с окном: на 1080p и 4K он такого же относительного размера
func _scale_ui() -> void:
	# узкое окно тоже уменьшает интерфейс, иначе он вылезает за правый край
	var h := minf(float(get_window().size.y), float(get_window().size.x) * 720.0 / 1120.0)
	if touch:
		# на маленьком экране всё крупнее
		h = minf(h / 626.0, float(get_window().size.x) / 1150.0) * 720.0
	get_window().content_scale_factor = clampf(h / 720.0, 0.7, 4.0) * clampf(float(data.ui), 0.7, 1.5)


func put(key: String, v) -> void:
	data[key] = v
	apply()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func apply() -> void:
	for q in [["Master", "master"], ["Music", "music"], ["Sfx", "sfx"]]:
		var i := AudioServer.get_bus_index(q[0])
		if i < 0:
			continue
		var v := clampf(float(data[q[1]]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, v * v * 1.4)))
		AudioServer.set_bus_mute(i, v < 0.01 or (i == 0 and is_test()))
	if not is_test() and not OS.has_feature("mobile"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != bool(data.fullscreen):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED)
	_scale_ui()
	changed.emit()


func is_test() -> bool:
	return Net.debug.has("shot") or Net.debug.has("models")


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_F11 or (ev.physical_keycode == KEY_ENTER and ev.alt_pressed)):
		put("fullscreen", not data.fullscreen)
		get_viewport().set_input_as_handled()


## Системная кнопка «Назад» на телефоне работает как Esc
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for down in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_ESCAPE
			e.keycode = KEY_ESCAPE
			e.pressed = down
			Input.parse_input_event(e)


## Нажатая клавиша -> какое действие она значит (в виде обычной клавиши этого действия)
func canon(phys: int) -> int:
	for k in binds:
		if binds[k] == phys:
			return k
	return 0 if binds.has(phys) else phys


func down(k: int) -> bool:
	return Input.is_physical_key_pressed(binds.get(k, k))


func label(k: int, ru := false) -> String:
	var s := OS.get_keycode_string(binds.get(k, k))
	if s == "Space":
		return "Пробел"
	return s + ("/" + RU[s] if ru and RU.has(s) else "")


## Переназначить. Если клавиша уже занята, действия меняются клавишами
func bind(k: int, phys: int) -> void:
	var was: int = binds.get(k, k)
	for q in KEYS:
		if q[0] != k and binds.get(q[0], q[0]) == phys:
			binds[q[0]] = was
	binds[k] = phys
	for q in binds.keys():
		if binds[q] == q:
			binds.erase(q)
	var d := {}
	for q in binds:
		d[str(q)] = binds[q]
	put("binds", d)
