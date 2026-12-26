class_name QuestUI
extends RefCounted
## Окна заданий у игрока: настройка частоты вышки и разговор по рации.

# разговор: [кто говорит, текст, [[ответ, куда ведёт], ...]]; последний выбор отдаёт бонус
const TALK := [
	["...ш-ш-ш... приём! Есть кто живой наверху? Я вижу три огня на частоте. Скажите, что это не сон.",
		[["Слышим вас! Наш корабль разбился.", 1], ["Кто это? Откуда сигнал?", 2]]],
	["Живые! Настоящие! Я Вера, океанолог станции «Глубина». Мы на дне залива, у самого края карты. Точнее, теперь только я.",
		[["Что случилось со станцией?", 3], ["Мы собираем ракету. Полетите с нами?", 4]]],
	["Подводная станция «Глубина», океанолог Вера. Три недели говорю сама с собой, рыбы уже не отвечают.",
		[["Что случилось со станцией?", 3], ["Мы собираем ракету. Полетите с нами?", 4]]],
	["Рой прогрыз купол. Вода залила отсеки, насосы встали, я успела закрыться в капсуле. Воздуха снаружи нет: сначала запускайте генератор.",
		[["Держитесь, мы идём.", 5]]],
	["Ракету? Без навигации она уйдёт прямо в солнце. А я считаю курс быстрее любого прибора. Вытащите меня, и я доведу вас до дома.",
		[["Договорились. Как к вам попасть?", 5]]],
	["Открываю шлюз на платформе. Внутри три вентиля: откроете все, и вода уйдёт из моего отсека. Заряда хватит передать что-то одно. Что вам нужнее?",
		[["Карта: где детали и топливо", -1], ["Капсула с едой и аптечками", -2], ["Капсула с патронами", -3]]],
]

var game
var kind := ""
var freq := 3.0
var amp := 0.4
var tf := 5.0
var ta := 0.7
var lock := 0.0
var node := 0
var typed := 0.0
var life := 0.0
var rects: Array = []


func open_tune() -> void:
	kind = "tune"
	life = 0.0
	lock = 0.0
	tf = randf_range(3.0, 9.0)
	ta = randf_range(0.3, 0.95)
	freq = 3.0 if tf > 6.0 else 9.0
	amp = 0.3 if ta > 0.6 else 0.95
	Sfx.play("click", 0.6)


func open_radio() -> void:
	kind = "radio"
	life = 0.0
	node = 0
	typed = 0.0
	Sfx.play("click", 0.6)


func close() -> void:
	kind = ""


func tick(dt: float) -> void:
	if kind == "":
		return
	life += dt
	var m: Array = game.me_arr()
	if m.is_empty() or int(m[Defs.P_ST]) != 0:
		close()
		return
	if kind == "radio":
		var was := int(typed)
		typed += dt * 42.0
		if int(typed) / 3 != was / 3 and typed < TALK[node][0].length():
			Sfx.play("hit", 0.10, 2.4, 0.2)
		return
	var ax := Vector2.ZERO
	if Settings.down(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		ax.x += 1
	if Settings.down(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		ax.x -= 1
	if Settings.down(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		ax.y += 1
	if Settings.down(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		ax.y -= 1
	if game.touch and game.touch.pad != Vector2.ZERO:
		ax = game.touch.pad
	tune(ax, dt)


func tune(ax: Vector2, dt: float) -> void:
	freq = clampf(freq + ax.x * 2.4 * dt, 2.0, 10.0)
	amp = clampf(amp + ax.y * 0.42 * dt, 0.15, 1.0)
	if absf(freq - tf) < 0.22 and absf(amp - ta) < 0.07:
		lock += dt
		if lock >= 1.2:
			close()
			Sfx.play("level", 0.5)
			game.act("tune:ok")
	else:
		lock = maxf(0.0, lock - dt * 2.0)


func key(k: int) -> void:
	if k == KEY_ESCAPE:
		Sfx.play("back", 0.6)
		close()
	elif kind == "radio":
		if k >= KEY_1 and k <= KEY_3:
			pick(k - KEY_1)
		elif k in [KEY_E, KEY_SPACE, KEY_ENTER]:
			typed = 9999.0


func click(p: Vector2) -> void:
	if kind != "radio":
		return
	if typed < TALK[node][0].length():
		typed = 9999.0
		return
	for i in rects.size():
		if rects[i].has_point(p):
			pick(i)
			return


func pick(i: int) -> void:
	if typed < TALK[node][0].length():
		typed = 9999.0
		return
	var ans: Array = TALK[node][1]
	if i >= ans.size():
		return
	Sfx.play("click", 0.6)
	var to: int = ans[i][1]
	if to < 0:
		close()
		game.act("radio:%d" % (-to - 1))
		return
	node = to
	typed = 0.0


# ------------------------------------------------------------------ рисование

func draw(h) -> void:
	if kind == "tune":
		_draw_tune(h)
	elif kind == "radio":
		_draw_radio(h)


func _wave(h, r: Rect2, f: float, a: float, col: Color, w: float, noise: float) -> void:
	var pts := PackedVector2Array()
	for i in 121:
		var x := i / 120.0
		var y := sin(x * TAU * f * 0.5 + life * 3.0) * a
		y += (randf() - 0.5) * noise
		pts.append(Vector2(r.position.x + r.size.x * x, r.get_center().y - y * r.size.y * 0.42))
	h.draw_polyline(pts, col, w, true)


func _draw_tune(h) -> void:
	var cx: float = h.size.x * 0.5
	var r := Rect2(cx - 300, (12.0 if Settings.touch else h.size.y * 0.5 - 170), 600, 300)
	h._panel(r, Color(0.45, 0.90, 1.0, 0.9))
	h._text_c(cx, r.position.y + 36, "ПОЙМАЙ ЧАСТОТУ", Color(0.60, 0.95, 1.0), 20)
	var scr := Rect2(r.position + Vector2(30, 54), Vector2(540, 150))
	h.draw_rect(scr, Color(0.0, 0.05, 0.06))
	for i in 10:
		h.draw_line(scr.position + Vector2(54 * i, 0), scr.position + Vector2(54 * i, 150), Color(0.1, 0.3, 0.32, 0.5), 1.0)
	h.draw_line(scr.position + Vector2(0, 75), scr.position + Vector2(540, 75), Color(0.1, 0.3, 0.32, 0.8), 1.0)
	var miss := clampf(absf(freq - tf) * 0.10 + absf(amp - ta) * 0.4, 0.0, 0.5)
	_wave(h, scr, tf, ta, Color(1.0, 0.72, 0.30, 0.9), 5.0, miss * 0.25)
	_wave(h, scr, freq, amp, Color(0.45, 1.0, 0.70) if lock > 0.0 else Color(0.55, 0.92, 1.0), 2.5, 0.0)
	h.draw_rect(Rect2(scr.position.x, scr.end.y + 14, 540, 8), Color(0.05, 0.12, 0.12))
	h.draw_rect(Rect2(scr.position.x, scr.end.y + 14, 540 * clampf(lock / 1.2, 0, 1), 8), Color(0.45, 1.0, 0.60))
	h._text_c(cx, scr.end.y + 48, "Совмести свою волну с жёлтой и удержи", Color.WHITE, 15)
	h._text_c(cx, scr.end.y + 72, "← → — частота    ↑ ↓ — высота" if Settings.touch else "A D — частота    W S — высота    Esc — уйти", h.C_DIM, 14)


func _draw_radio(h) -> void:
	h._dim(0.45)
	var w := clampf(h.size.x - 60.0, 420.0, 820.0)
	var r := Rect2((h.size.x - w) * 0.5, h.size.y - 330, w, 290)
	h._panel(r, Color(1.0, 0.75, 0.35, 0.9))
	# экран рации с лицом из помех: проступает по мере разговора
	var f := Rect2(r.position + Vector2(22, 22), Vector2(170, 200))
	h.draw_rect(f, Color(0.0, 0.06, 0.06))
	var clear := clampf(0.35 + node * 0.14 + life * 0.02, 0.0, 0.92)
	var talk: bool = typed < TALK[node][0].length()
	for y in 20:
		for x in 17:
			var p := Vector2((x - 8) / 8.0, (y - 9) / 9.0)
			var g := ""
			var col := Color(0.35, 0.95, 0.90)
			var head := pow(p.x / 0.62, 2) + pow((p.y + 0.12) / 0.66, 2)
			if pow(p.x / 0.80, 2) + pow((p.y + 0.18) / 0.80, 2) < 1.0 and head >= 1.0 and p.y < 0.45:
				g = "%"
				col = Color(1.0, 0.55, 0.30)
			elif head < 1.0:
				g = ":" if p.y > -0.48 else "%"
				col = Color(1.0, 0.86, 0.72) if p.y > -0.48 else Color(1.0, 0.55, 0.30)
				if y == 7 and absi(x - 8) in [2, 3]:
					g = "-" if fmod(life, 3.6) < 0.14 else "@"
					col = Color(0.30, 0.90, 1.0)
				elif y == 11 and absi(x - 8) <= 1:
					g = "O" if talk and int(life * 9.0) % 2 == 0 else "="
					col = Color(1.0, 0.45, 0.45)
			elif p.y > 0.52 and absf(p.x) < 0.35 + (p.y - 0.5) * 1.3:
				g = "#"
			var n := randf()
			if n > clear:
				g = [".", ":", "~", "%", ""][int(n * 97.0) % 5]
				col = Color(0.35, 0.60, 0.60)
			if g != "":
				h.draw_char(h.font, f.position + Vector2(x * 10, y * 10 + 10), g, 14, col)
	h._text_c(f.get_center().x, f.end.y + 24, "ВЕРА" if node > 0 else "???", Color(1.0, 0.80, 0.45), 18)
	var x0 := f.end.x + 24.0
	var y0 := _wrap(h, Vector2(x0, r.position.y + 44), TALK[node][0].left(int(typed)), r.end.x - x0 - 24.0, Color.WHITE, 18)
	rects.clear()
	if talk:
		return
	y0 = maxf(y0 + 16.0, r.position.y + 150.0)
	var ans: Array = TALK[node][1]
	var mp: Vector2 = h.get_local_mouse_position()
	for i in ans.size():
		var q := Rect2(x0 - 8, y0 + i * 36.0, r.end.x - x0 - 14.0, 32)
		rects.append(q)
		var hov := q.has_point(mp)
		if hov:
			h.draw_rect(q, Color(0.55, 0.38, 0.08, 0.55))
		h._text(Vector2(x0, q.position.y + 22), "%d" % (i + 1), h.C_ACC, 17)
		h._text(Vector2(x0 + 24, q.position.y + 22), ans[i][0], Color.WHITE if hov else Color(0.80, 0.92, 0.90), 17)


func _wrap(h, p: Vector2, tx: String, w: float, col: Color, fs: int) -> float:
	var line := ""
	for word in tx.split(" "):
		var tr := word if line == "" else line + " " + word
		if h.font.get_string_size(tr, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			h._text(p, line, col, fs)
			p.y += fs * 1.4
			line = word
		else:
			line = tr
	h._text(p, line, col, fs)
	return p.y
