class_name TouchPad
extends Control
## Управление с телефона по макету: слева стик, справа «Огонь» (потянуть — целиться), выше рывок,
## рядом E, когда есть к чему подойти. Оружие и вещи: зажать кнопку и провести до нужного.
## Наружу отдаёт то же, что клавиатура с мышью: move, firing, use и точку прицела.

const R := 76.0              # радиус стиков
const ACC := Color(1.0, 0.80, 0.36)

var game
var font: Font
var move := Vector2.ZERO
var look := Vector2.ZERO     # куда смотрит правый стик
var firing := false
var use := false
var last_dir := Vector2.RIGHT
var pad := Vector2.ZERO      # крестовина мини-игр
var fingers := {}            # палец -> что держит: "move", "aim" или имя кнопки
var home := {}               # центр стика, пока он под пальцем
var popup := ""              # открытый список: "gun", "bag" или ничего
var popup_new := false       # список открыт этим же касанием
var hover := ""              # на чём палец внутри списка
var hint := ""               # что сделает E
var glow := {}               # недавно нажатые кнопки


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font = Defs.font


func _process(dt: float) -> void:
	for k in glow.keys():
		glow[k] -= dt * 4.0
		if glow[k] <= 0.0:
			glow.erase(k)
	if _mode() != "play" and _mode() != "pad":
		_drop_all()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_drop_all()


func _drop_all() -> void:
	fingers.clear()
	home.clear()
	popup = ""
	hover = ""
	move = Vector2.ZERO
	look = Vector2.ZERO
	pad = Vector2.ZERO
	firing = false
	use = false


## play — обычная игра, pad — мини-игра с крестовиной, close — открыто окно, "" — кнопок нет
func _mode() -> String:
	if game.show_pause or game.over_handled or game.settings_box != null:
		return ""
	if game.show_skills or game.show_map or game.quest_ui.kind == "radio":
		return "close"
	if not game.hack.is_empty() or game.quest_ui.kind == "tune":
		return "pad"
	return "play"


func _rest(k: String) -> Vector2:
	return Vector2(158, size.y - 148) if k == "move" else Vector2(size.x - 136, size.y - 136)


## Кнопки: имя -> [центр, радиус, подпись, действие]
func buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	match _mode():
		"close":
			return {"close": [Vector2(w - 44, 44), 30.0, "×", ""]}
		"pad":
			var c := Vector2(170, h - 150)
			return {"up": [c + Vector2(0, -52), 34.0, "↑", ""], "down": [c + Vector2(0, 52), 34.0, "↓", ""], "left": [c + Vector2(-92, 0), 34.0, "←", ""],
				"right": [c + Vector2(92, 0), 34.0, "→", ""], "close": [Vector2(w - 44, 44), 30.0, "×", ""]}
		"play":
			var b := {
				"gun": [Vector2(66, 62), 40.0, "", ""], "bag": [Vector2(w - 264, h - 58), 32.0, "Вещи", ""],
				"dash": [Vector2(w - 94, h - 264), 42.0, "Рывок", "dash"],
				"skills": [Vector2(w - 160, 42), 25.0, "Навык", ""], "map": [Vector2(w - 98, 42), 25.0, "Карта", ""], "pause": [Vector2(w - 36, 42), 25.0, "II", ""]}
			if not _open("dash"):
				b.erase("dash")
			if hint != "":
				b["use"] = [Vector2(w - 254, h - 222), 46.0, "E", "interact"]
			if popup == "gun":
				for i in Defs.SLOTS:
					b["w%d" % i] = [Vector2(203, 57 + i * 60), 28.0, "", "w:%d" % i]
			elif popup == "bag":
				var n := 0
				for q in [["eat", "Еда"], ["shield", "Щит"], ["drone", "Дрон"], ["flash", "Свет"], ["bar", "Стена"], ["tur", "Турель"], ["camp", "Костёр"], ["raze", "Снести"]]:
					if not _open(q[0]):
						continue
					b[q[0]] = [Vector2(w - 340 - (n % 4) * 74, h - 58 - (n / 4) * 76), 32.0, q[1], q[0]]
					n += 1
			return b
	return {}


## Пункт открытого списка (а не обычная кнопка)?
func _item(k: String) -> bool:
	return (k.length() == 2 and k[0] == "w") or k in ["eat", "shield", "drone", "flash", "bar", "tur", "camp", "raze"]


func _hit(p: Vector2) -> String:
	var b := buttons()
	var best := ""
	var bd := 1.0
	for k in b:
		var d: float = p.distance_to(b[k][0]) / (b[k][1] + 7.0)
		if k.length() == 2 and k[0] == "w":
			d = 0.0 if Rect2(b[k][0] - Vector2(79, 30), Vector2(158, 60)).has_point(p) else 2.0
		if d < bd:
			bd = d
			best = k
	return best


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		if ev.pressed:
			_down(ev.index, p)
		else:
			_up(ev.index, p)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, ev.position)


func _down(i: int, p: Vector2) -> void:
	var m := _mode()
	if m == "":
		return
	var k := _hit(p)
	if popup != "" and k != popup and not _item(k) and not fingers.values().has(popup):
		popup = ""       # касание мимо закрывает список
	if k != "":
		fingers[i] = k
		glow[k] = 1.0
		if k == "gun" or k == "bag":
			popup_new = popup != k
			popup = k
			return
		if _item(k):
			hover = k
			return
		_press(k, buttons()[k][3])
		return
	if m != "play":
		return
	var held := fingers.values()
	if p.distance_to(_rest("aim")) < R * 1.35 and not held.has("aim"):
		# «Огонь»: нажал — стреляет, потянул — целится
		fingers[i] = "aim"
		home["aim"] = p
		firing = true
	elif p.x < size.x * 0.42 and p.y > size.y * 0.30 and not held.has("move"):
		fingers[i] = "move"
		home["move"] = p


func _drag(i: int, p: Vector2) -> void:
	var k: String = fingers.get(i, "")
	if k == "gun" or k == "bag" or _item(k):
		var q := _hit(p)
		hover = q if _item(q) else ""
		return
	if k != "move" and k != "aim":
		return
	var d: Vector2 = p - home[k]
	if d.length() > R:
		# стик тянется за пальцем: не надо возвращаться к центру
		home[k] += d - d.limit_length(R)
		d = d.limit_length(R)
	d /= R
	if k == "move":
		move = d.normalized() * smoothstep(0.12, 0.7, d.length())
	else:
		look = d if d.length() > 0.22 else Vector2.ZERO


func _up(i: int, p: Vector2) -> void:
	var k: String = fingers.get(i, "")
	fingers.erase(i)
	home.erase(k)
	if k == "gun" or k == "bag" or _item(k):
		var q := _hit(p)
		if _item(q):
			glow[q] = 1.0
			game.act(buttons()[q][3])
			popup = ""
		elif q != k or not popup_new:
			popup = ""       # отпустил мимо или нажал кнопку второй раз
		hover = ""
		return
	match k:
		"move": move = Vector2.ZERO
		"aim":
			look = Vector2.ZERO
			firing = false
		"use": use = false
		"up", "down", "left", "right": pad = Vector2.ZERO


func _press(k: String, a: String) -> void:
	match k:
		"use": use = true
		"skills": game.show_skills = true
		"map": game.show_map = true
		"pause": game.show_pause = true
		"close":
			if game.show_skills or game.show_map:
				game.show_skills = false
				game.show_map = false
			elif not game.hack.is_empty():
				game._hack_key(KEY_ESCAPE)
			else:
				game.quest_ui.key(KEY_ESCAPE)
		"up", "down", "left", "right":
			pad = {"up": Vector2(0, 1), "down": Vector2(0, -1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[k]
			if not game.hack.is_empty():
				game._hack_key({"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D}[k])
	if a != "":
		game.act(a)
	elif k in ["skills", "map", "pause", "close"]:
		Sfx.play("click", 0.6)


## Точка прицела в мире. Если рядом с направлением стика есть враг, прицел мягко липнет к нему.
func aim_point(pos: Vector2, enemies: PackedFloat32Array, zone: int) -> Vector2:
	if look != Vector2.ZERO:
		last_dir = look.normalized()
		var best := 0.32
		for k in range(0, enemies.size(), 8):
			if int(enemies[k + 3]) != zone or int(enemies[k + 5]) != 0:
				continue
			var d := Vector2(enemies[k + 1], enemies[k + 2]) - pos
			if d.length() > 13.0 or d.length() < 0.3:
				continue
			var a := absf(look.angle_to(d))
			if a < best:
				best = a
				last_dir = d.normalized()
	elif firing:
		# просто нажал «Огонь»: ближайший враг в пределах видимости
		var near := 11.0
		for k in range(0, enemies.size(), 8):
			if int(enemies[k + 3]) != zone or int(enemies[k + 5]) != 0:
				continue
			var d := Vector2(enemies[k + 1], enemies[k + 2]) - pos
			if d.length() < near and d.length() > 0.05:
				near = d.length()
				last_dir = d.normalized()
	elif move.length() > 0.2:
		last_dir = move.normalized()
	return pos + last_dir * 6.0


# ------------------------------------------------------------------ рисование

func _draw() -> void:
	var m := _mode()
	if m == "" or game.snap.is_empty():
		return
	var me: Array = game.me_arr()
	if m == "play":
		if me.is_empty() or absf(float(me[Defs.P_LIFT])) > 0.0:
			return
		if int(me[Defs.P_ST]) == 0:
			for k in ["move", "aim"]:
				_stick(k)
	var b := buttons()
	for k in b:
		if m == "play" and int(me[Defs.P_ST]) != 0 and not k in ["map", "pause"]:
			continue
		if k == "gun":
			_gun_btn(b[k][0], me)
			continue
		if k.length() == 2 and k[0] == "w":
			_gun(b[k][0], int(k[1]), me)
			continue
		var on := _ready_to(k, me)
		var hot: float = 1.0 if fingers.values().has(k) or hover == k or popup == k or k == "use" else glow.get(k, 0.0)
		if _item(k):
			draw_circle(b[k][0], b[k][1], Color(0.01, 0.05, 0.055, 0.6))
		var c := ACC if on else Color(0.55, 0.62, 0.60)
		var r: float = b[k][1]
		draw_circle(b[k][0], r, Color(0.01, 0.05, 0.055, 0.55).lerp(Color(0.55, 0.38, 0.08, 0.85), hot))
		draw_arc(b[k][0], r, 0, TAU, 40, Color(c.r, c.g, c.b, 0.75 if on else 0.35), 2.0, true)
		var fs := 26 if b[k][2].length() == 1 else (15 if r > 33.0 else 12)
		_label(b[k][0], b[k][2], Color.WHITE if on else Color(0.6, 0.66, 0.65), fs)
		var sub := _sub(k, me)
		if sub != "":
			_label(b[k][0] + Vector2(0, 16), sub, ACC if on else Color(0.6, 0.6, 0.55), 11)
		if k == "use":
			var tw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_label(b[k][0] + Vector2(minf(0.0, 42.0 - tw * 0.5), 62), hint, ACC, 14)
		if k == "dash" and not me.is_empty() and float(me[Defs.P_DCD]) > 0.0:
			draw_arc(b[k][0], r - 4.0, -PI / 2, -PI / 2 + TAU * (1.0 - float(me[Defs.P_DCD])), 32, Color.WHITE, 3.0, true)


func _stick(k: String) -> void:
	var held: bool = home.has(k)
	var c: Vector2 = home.get(k, _rest(k))
	var a := 0.75 if held else 0.32
	draw_circle(c, R, Color(0.01, 0.05, 0.055, 0.40 if held else 0.25))
	draw_arc(c, R, 0, TAU, 48, Color(0.75, 0.88, 0.85, a) if k == "move" else Color(1.0, 0.62, 0.35, a), 2.0, true)
	var d := move if k == "move" else look
	var kn := c + d * R * 0.72
	draw_circle(kn, 29.0, Color(0.75, 0.88, 0.85, a * 0.6) if k == "move" else (Color(1.0, 0.45, 0.20, 0.8) if firing else Color(1.0, 0.62, 0.35, a * 0.6)))
	if k == "aim":
		_label(c + d * R * 0.72, "ОГОНЬ", Color(1, 1, 1, 0.9), 15)


## Кнопка оружия: картинка и патроны того, что в руках
func _gun_btn(c: Vector2, me: Array) -> void:
	var wi := int(me[Defs.P_W])
	draw_circle(c, 40.0, Color(0.30, 0.21, 0.05, 0.85) if popup == "gun" else Color(0.01, 0.05, 0.055, 0.6))
	draw_arc(c, 40.0, 0, TAU, 40, ACC, 2.0, true)
	draw_texture_rect_region(game.view.rigs.guns_vp.get_texture(), Rect2(c - Vector2(36, 26), Vector2(72, 31)), Rect2(wi * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H))
	_label(c + Vector2(0, 18), _ammo(wi, me), Color.WHITE, 17)


func _ammo(wi: int, me: Array) -> String:
	var w: Dictionary = Defs.WEAPONS[wi]
	return "∞" if w.ammo == "" else str(int(me[Defs.P_AL + Defs.AMMO_KEYS.find(w.ammo)]))


## Строка списка оружия
func _gun(c: Vector2, i: int, me: Array) -> void:
	var wi := Defs.slot_weapon(int(me[Defs.P_WM]), i)
	var sel: bool = hover == "w%d" % i or (hover == "" and int(me[Defs.P_CUR]) == i)
	var r := Rect2(c - Vector2(75, 27), Vector2(150, 54))
	draw_rect(r, Color(0.30, 0.21, 0.05, 0.95) if sel else Color(0.01, 0.05, 0.055, 0.92))
	draw_rect(Rect2(r.position, Vector2(4, 54)), ACC if sel else Color(0.35, 0.45, 0.43))
	if wi < 0:
		_label(c, "пусто", Color(0.5, 0.56, 0.55), 13)
		return
	draw_string(font, r.position + Vector2(14, 23), Defs.WEAPONS[wi].name, HORIZONTAL_ALIGNMENT_LEFT, 132, 15, Color.WHITE)
	draw_string(font, r.position + Vector2(14, 44), _ammo(wi, me), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ACC)
	draw_texture_rect_region(game.view.rigs.guns_vp.get_texture(), Rect2(r.position + Vector2(76, 25), Vector2(66, 28)), Rect2(wi * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H))


func _label(c: Vector2, tx: String, col: Color, fs: int) -> void:
	var w := font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(c.x - w * 0.5, c.y + fs * 0.35)
	draw_string_outline(font, p, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8 * col.a))
	draw_string(font, p, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _costs(me: Array) -> Array:
	var sk: PackedByteArray = me[Defs.P_SK]
	var b := int(sk[Defs.skill_index("build")]) if sk.size() > 0 else 0
	return [maxi(1, 4 - b), 15 - 2 * b, maxi(2, 6 - b)]


## Открыт ли приём: закрытые кнопки не показываем
func _open(k: String) -> bool:
	var me: Array = game.me_arr()
	return Defs.unlocked(k, me[Defs.P_SK] if not me.is_empty() else PackedByteArray(), int(game.cfg.get("planet", 0)))


func _ready_to(k: String, me: Array) -> bool:
	if me.is_empty():
		return true
	match k:
		"dash": return float(me[Defs.P_DCD]) <= 0.0
		"eat": return int(me[Defs.P_FOOD]) > 0
		"shield": return float(me[Defs.P_BAT]) >= 25.0
		"drone": return float(me[Defs.P_BAT]) > 5.0
		"flash": return int(me[Defs.P_FL]) & 4 != 0
		"bar", "tur", "camp": return int(me[Defs.P_SCRAP]) >= _costs(me)[["bar", "tur", "camp"].find(k)]
	return true


func _sub(k: String, me: Array) -> String:
	if me.is_empty():
		return ""
	match k:
		"eat": return str(int(me[Defs.P_FOOD]))
		"bar", "tur", "camp": return str(_costs(me)[["bar", "tur", "camp"].find(k)])
		"skills": return "+%d" % int(me[Defs.P_SP]) if int(me[Defs.P_SP]) > 0 else ""
	return ""
