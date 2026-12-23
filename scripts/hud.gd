extends CanvasUI
## Интерфейс поверх игры: показатели, оружие, навыки, карта, взлом, пауза, итоги.
## Перерисовывается реже мира — так заметно дешевле.

const HINT_OF := {
	Defs.T.STATION_OFF: "[E] Запустить станцию (10 лома)",
	Defs.T.CRATE: "[E] Припасы: еда, лом", Defs.T.CRATE_GUN: "[E] Оружейный ящик: патроны", Defs.T.CRATE_MED: "[E] Аптечный ящик: еда, лекарства", Defs.T.CRATE_ENG: "[E] Инженерный ящик: лом, батареи", Defs.T.GEN_OFF: "[E] Запустить генератор", Defs.T.DOOR: "[E] Открыть хранилище (ключ-карта)",
	Defs.T.TOWER_OFF: "[E] Настроить вышку связи", Defs.T.VALVE_OFF: "[держи E] Открыть вентиль", Defs.T.POD: "[E] Открыть капсулу: внутри кто-то есть",
	Defs.T.MIRROR: "[E] Повернуть зеркало", Defs.T.MOTHER: "[E] Слушать гриб-мать", Defs.T.SHROOM: "[E] Тронуть гриб", Defs.T.LOCK: "Замок: направь на него луч",
	Defs.T.CRYSTAL: "Кристалл: расстреляй, внутри энергия", Defs.T.TERM: "[E] Взломать терминал", Defs.T.MED: "[E] Лечение", Defs.T.CRACK: "Стена треснула — стреляй!",
}

const HELP := [["WASD", "движение"], ["ЛКМ", "огонь"], ["Пробел", "рывок"], ["E", "действие, поднять"], ["1–3, колесо", "оружие"], ["Q", "щит"],
	["F", "съесть еду"], ["R", "стена, можно вести"], ["T", "турель"], ["ПКМ", "держать: снести своё"], ["G", "костёр"], ["C", "дрон"], ["L", "фонарик"], ["Y", "бросить оружие"], ["U", "бросить патроны"], ["Shift+U", "бросить половину"], ["X", "стимулятор"], ["K", "навыки"], ["M", "карта"], ["Колёсико", "метка другу"], ["Esc", "меню"], ["F1", "эта подсказка"]]

var v                        # view.gd
var skill_rects: Array = []
var frame := 0
var zone: int:
	get: return v.zone
var me: Array:
	get: return v.me
var t: float:
	get: return v.t
var amb: Color:
	get: return v.amb
var ch: int:
	get: return v.ch
var map_tex: Array:
	get: return v.map_tex


func w2s(w: Vector2) -> Vector2:
	return v.w2s(w)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	size = v.size
	frame += 1
	if frame % 3 == 0 or game.show_pause or (game.show_skills and frame % 2 == 0) or game.ammo_t > 0.0 or not game.hack.is_empty() or (v.me.size() > Defs.P_LIFT and absf(float(v.me[Defs.P_LIFT])) > 0.0):
		queue_redraw()


func _draw() -> void:
	var s: Dictionary = game.snap
	if s.is_empty() or v.zone >= game.maps.size():
		return
	ui_buttons.clear()
	if not game.show_skills:
		_draw_hud(s, game.maps[zone])
	if not me.is_empty() and absf(float(me[Defs.P_LIFT])) > 0.0:
		_draw_lift(float(me[Defs.P_LIFT]))
	if not game.hack.is_empty():
		_draw_hack()
	if game.lost_for() > 1.2:
		_text_c(size.x * 0.5, 92, "Нет связи с хостом, жду...", Color(1.0, 0.6, 0.45), 17)
	if game.quest_ui and game.quest_ui.kind != "":
		game.quest_ui.draw(self)
	if game.ammo_t > 0.0 and not me.is_empty():
		_draw_ammo_ask()
	if game.show_map:
		_draw_bigmap(s)
	if game.show_skills:
		_draw_skills()
	if int(s.tm[5]) == 1:
		_draw_over(s)
	elif game.show_pause:
		_draw_pause()
	if game.show_help and not Settings.touch:
		_draw_help()


var cp: Dictionary:
	get: return game.snap.get("cp", {})
var hover_skill := -1


## Кольцо-индикатор
func _ring(c: Vector2, r: float, frac: float, col: Color, w := 4.0) -> void:
	draw_arc(c, r, 0, TAU, 40, Color(0.10, 0.15, 0.15, 0.9), w)
	if frac > 0.004:
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU * clampf(frac, 0, 1), 40, col, w)


func _bar2(r: Rect2, frac: float, col: Color, text := "") -> void:
	draw_rect(r, Color(0.03, 0.06, 0.06, 0.92))
	var f := clampf(frac, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), col.darkened(0.25))
	draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y * 0.45)), col)
	draw_rect(r, Color(0, 0, 0, 0.8), false, 1.0)
	if text != "":
		_text_c(r.get_center().x, r.get_center().y + 5, text, Color.WHITE, 13)


func _pips(p: Vector2, n: int, have: int, col: Color) -> void:
	for i in n:
		var r := Rect2(p + Vector2(i * 17, 0), Vector2(13, 9))
		draw_rect(r, col if i < have else Color(0.12, 0.17, 0.17, 0.95))


func _draw_hud(s: Dictionary, g: Grid) -> void:
	_draw_sky(s)
	if Settings.touch:
		# слева вверху на телефоне кнопка оружия
		draw_set_transform(Vector2(112, 0))
	_draw_goal(s)
	draw_set_transform(Vector2.ZERO)
	_draw_team(s)
	var my := 118.0
	my += _draw_quest_bars()
	for m in game.msgs:
		var c: Color = m.c
		c.a = clampf(6.0 - m.age, 0.0, 1.0)
		_text_c(size.x * 0.5, my, m.text, c, 15)
		my += 20
	if me.is_empty():
		return
	if not Settings.touch:
		_draw_vitals()
	elif game.hack.is_empty() and game.quest_ui.kind == "":
		# снизу по центру: углы заняты стиком и огнём
		draw_set_transform(Vector2(size.x * 0.5 - 184.0, 0))
		_draw_vitals()
		draw_set_transform(Vector2.ZERO)
	if game.touch:
		game.touch.hint = ""
	if not Settings.touch:
		_draw_belt()
	_draw_loot()
	var p := me
	var st := int(p[Defs.P_ST])
	var cx := size.x * 0.5
	if st == 0:
		var hint := _hint(s, g, p)
		hint = hint.replace("[E]", "[%s]" % Settings.label(KEY_E)).replace("держи E", "держи " + Settings.label(KEY_E))
		if game.touch and hint.begins_with("["):
			# вместо подсказки — кнопка E возле «Огня»
			game.touch.hint = hint.get_slice("] ", 1)
			hint = ""
		if hint != "" and game.hack.is_empty() and game.quest_ui.kind == "" and float(p[Defs.P_LIFT]) == 0.0:
			var ps := w2s(Vector2(p[Defs.P_X], p[Defs.P_Y]))
			var tw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_rect(Rect2(ps.x - tw * 0.5 - 10, ps.y + ch * 0.9, tw + 20, 26), Color(0.0, 0.03, 0.03, 0.88))
			_text_c(ps.x, ps.y + ch * 0.9 + 18, hint, C_ACC, 15)
	elif st == 1:
		_text_c(cx, size.y * 0.30, "ТЫ РАНЕН", Color(1.0, 0.40, 0.32), 30)
		_text_c(cx, size.y * 0.30 + 26, "Союзник может поднять тебя: %d с" % int(p[Defs.P_DT]), C_TXT, 16)
	elif st == 2 and int(s.tm[5]) == 0:
		_text_c(cx, size.y * 0.30, "ТЫ ПОГИБ", Color(1.0, 0.35, 0.30), 30)
		_text_c(cx, size.y * 0.30 + 26, "Наблюдаешь за выжившими", C_TXT, 16)
	if int(cp.get("st", 0)) == 3:
		_text_c(cx, 190, "ПУСК ЧЕРЕЗ %d" % ceili(cp.cd), Color(1.0, 0.45, 0.30) if int(t * 3.0) % 2 == 0 else C_ACC, 38)
	_draw_card()


## Время: день, часы и тонкая полоска до смены суток. Без рамок
func _draw_sky(s: Dictionary) -> void:
	var tm: Array = s.tm
	var night := int(tm[1]) == 1
	var full: float = Defs.NIGHT_LEN if night else Defs.DAY_LEN
	var left: float = full - float(tm[2])
	var pc := Color(0.66, 0.78, 1.0) if night else C_ACC
	var cx := size.x * 0.5
	var soon := left < 20.0
	var time_s := "%d:%02d" % [int(left) / 60, int(left) % 60]
	var day_s := ("Ночь %d" if night else "День %d") % int(tm[0])
	var w1 := font.get_string_size(day_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w2 := font.get_string_size(time_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var x := cx - (w1 + w2 + 48.0) * 0.5
	# солнце или месяц
	var ic := Vector2(x + 9, 27)
	if night:
		draw_circle(ic, 8.0, pc)
		draw_circle(ic + Vector2(4, -3), 7.0, Color(0.02, 0.05, 0.07))
	else:
		draw_circle(ic, 5.5, pc)
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0 + t * 0.2)
			draw_line(ic + d * 8.0, ic + d * 11.0, pc, 2.0)
	_text(Vector2(x + 28, 35), day_s, Color.WHITE, 22)
	_text(Vector2(x + 48 + w1, 35), time_s, Color(1.0, 0.45, 0.35) if soon and not night and int(t * 3.0) % 2 == 0 else pc, 22)
	draw_rect(Rect2(cx - 90, 44, 180, 3), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(cx - 90, 44, 180.0 * float(tm[2]) / full, 3), pc)
	var sub := "скоро ночь" if soon and not night else ""
	if night and int(tm[7]) > 0:
		sub = "в рейде ещё %d" % int(tm[7])
	if zone > 0:
		var cl: Array = game.crates_left(zone)
		sub = ("%s · %s · ящиков %d из %d" if zone == Quest.SEA + 1 else "бункер " + str(zone) + " · %s · %s · ящиков %d из %d") % [BunkerGen.THEMES[game.bunkers[zone - 1].theme], "питание есть" if amb.r > 0.4 else "обесточена" if zone == Quest.SEA + 1 else "обесточен", cl[0], cl[1]]
	if sub != "":
		_text_c(cx, 64, sub, Color(0.80, 0.86, 0.84), 13)


## Слева сверху: задания, под ними клавиши — простым текстом
func _draw_goal(s: Dictionary) -> void:
	var y := 32.0
	if not cp.is_empty() and game.cfg.mode == "coop":
		var pl: Dictionary = Defs.PLANETS[int(cp.pl)]
		var st := int(cp.st)
		_text(Vector2(20, y), pl.name, pl.col, 20)
		y += 24
		var pad_known := false
		var mk: PackedFloat32Array = cp.mk
		for i in range(0, mk.size(), 3):
			if int(mk[i]) == 2:
				pad_known = true
		var todo := ""
		match st:
			0:
				if int(cp.pa) < 5:
					todo = "Ищи обломки ракеты и бункеры"
				else:
					todo = "Неси детали на ракетную станцию" if pad_known else "Найди ракетную станцию"
			1: todo = "Защищай ракету" + ("" if int(cp.fu) >= 6 else " и ищи топливо")
			2: todo = ("Жми E у ракеты: старт" if cp.get("q", {}).get("d", true) else "Ракете не хватает последнего") if int(cp.fu) >= 6 else "Нужно топливо для старта"
			3: todo = "Все к ракете, держите оборону!"
			4: todo = "Летим!"
		_text(Vector2(20, y), todo, Color.WHITE, 15)
		var qs: Dictionary = cp.get("q", {})
		if qs.get("tx", "") != "" and st < 3:
			y += 26
			var qc := Color(0.55, 0.95, 0.60) if qs.d else Color(1.0, 0.62, 0.92)
			v.goal_icon(self, Vector2(28, y - 5), 5.0, 6.0)
			_text(Vector2(44, y), qs.tx, qc, 15)
		y += 10
		if st == 0:
			_text(Vector2(20, y + 11), "Детали", C_TXT, 13)
			_pips(Vector2(92, y + 2), 5, int(cp.pa), C_ACC)
		else:
			_text(Vector2(20, y + 11), "Сборка", C_TXT, 13)
			_line(Vector2(92, y + 3), 140, cp.pr, C_ACC)
			_text(Vector2(240, y + 11), "%d%%" % int(cp.pr * 100.0), C_ACC, 13)
			y += 18
			var rc := Color(0.95, 0.30, 0.25) if cp.hp < 0.35 else Color(0.50, 0.84, 0.94)
			_text(Vector2(20, y + 11), "Ракета", C_TXT, 13)
			_line(Vector2(92, y + 3), 140, cp.hp, rc)
			_text(Vector2(240, y + 11), "%d%%" % ceili(cp.hp * 100.0), rc, 13)
		y += 18
		_text(Vector2(20, y + 11), "Топливо", C_TXT, 13)
		_pips(Vector2(92, y + 2), 6, int(cp.fu), Color(1.0, 0.55, 0.22))
		y += 40
	if not me.is_empty() and not Settings.touch:
		_draw_keys(y)


func _line(p: Vector2, w: float, k: float, col: Color, h := 7.0) -> void:
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, h + 2)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(p, Vector2(w * clampf(k, 0.0, 1.0), h)), col)


## Подсказки клавиш: недоступное сейчас — тусклое
## Клавиша на экране: с учётом переназначения, у броска ещё и русская буква
func key_name(k: String) -> String:
	if k == "Пробел":
		return Settings.label(KEY_SPACE)
	if k.length() == 1 and k >= "A" and k <= "Z":
		return Settings.label(k.unicode_at(0), k == "Y" or k == "U")
	return "Shift+" + Settings.label(KEY_U, true) if k == "Shift+U" else k


var ammo_rects: Array = []

func ammo_at(p: Vector2) -> int:
	for i in ammo_rects.size():
		if ammo_rects[i].has_point(p):
			return i
	return -1


## «Сколько патронов бросить»: четыре числа над оружием, клавишей или мышью
func _draw_ammo_ask() -> void:
	ammo_rects.clear()
	var picks: Array = game.ammo_picks()
	var o := Vector2(size.x * 0.5 - 186, size.y - 210)
	_text_c(size.x * 0.5, o.y - 12, "Сколько патронов бросить?", Color.WHITE, 15)
	for i in 4:
		var r := Rect2(o + Vector2(i * 94, 0), Vector2(90, 54))
		var hov := r.has_point(get_local_mouse_position())
		ammo_rects.append(r)
		draw_rect(r, Color(0.30, 0.21, 0.05, 0.95) if hov else Color(0.008, 0.030, 0.034, 0.9))
		_text(r.position + Vector2(7, 16), str(i + 1), C_ACC, 12)
		_text_c(r.get_center().x, r.position.y + 30, str(picks[i]), Color.WHITE, 20)
		_text_c(r.get_center().x, r.position.y + 47, ["немного", "четверть", "половина", "все"][i], C_DIM, 11)


func _draw_keys(y: float) -> void:
	var p := me
	var scrap := int(p[Defs.P_SCRAP])
	var bat: float = p[Defs.P_BAT]
	var sk: PackedByteArray = p[Defs.P_SK]
	var b := int(sk[Defs.skill_index("build")]) if sk.size() > 0 else 0
	var fl := int(p[Defs.P_FL])
	var c1 := maxi(1, 4 - b)
	var c2 := 15 - 2 * b
	var c3 := maxi(2, 6 - b)
	var dcd: float = p[Defs.P_DCD]
	var stims := 0
	var bg: PackedInt32Array = p[Defs.P_BAG]
	for i in range(0, bg.size(), 3):
		stims += bg[i + 1] if bg[i] == 18 else 0
	var list := [
		["Пробел", "рывок", dcd <= 0.0, ""],
		["Q", "щит", bat >= 25.0, "%.0f с" % p[Defs.P_SHT] if fl & 1 else ""],
		["F", "еда", int(p[Defs.P_FOOD]) > 0, str(int(p[Defs.P_FOOD]))],
		["C", "дрон", bat > 5.0, "летит" if fl & 8 else ""],
		["L", "фонарик", bat > 0.0, "" if fl & 4 else "выкл"],
		["R", "стена", scrap >= c1, "%d лома" % c1],
		["T", "турель", scrap >= c2, "%d лома" % c2],
		["G", "костёр", scrap >= c3, "%d лома" % c3],
		["X", "стимул.", stims > 0, str(stims) if stims > 0 else ""],
		["Y", "бросить оружие", false, ""],
		["U", "бросить патроны", false, ""],
		["K", "навыки", true, "очков: %d" % int(p[Defs.P_SP]) if int(p[Defs.P_SP]) > 0 else ""],
		["M", "карта", true, ""],
	]
	for a in list:
		if not _has_act(a[0], sk):
			continue
		var on: bool = a[2]
		if a[0] == "Y" or a[0] == "U":
			on = true
		_text(Vector2(20, y), key_name(a[0]), C_ACC if on else Color(0.48, 0.44, 0.34), 13)
		_text(Vector2(78, y), a[1], C_TXT if on else Color(0.46, 0.52, 0.51), 13)
		if a[3] != "":
			var hot: bool = a[0] == "K" or (a[0] == "Q" and fl & 1) or (a[0] == "C" and fl & 8)
			_text(Vector2(142, y), a[3], Color(1.0, 0.92, 0.55) if hot else Color(0.58, 0.66, 0.64), 13)
		if a[0] == "Пробел" and dcd > 0.0:
			_line(Vector2(142, y - 8), 40, 1.0 - dcd, Color(0.7, 0.8, 0.8), 4.0)
		y += 18


## Справа: что только что подобрано — картинка, название, количество
func _draw_loot() -> void:
	var y := size.y * 0.40
	var tex: Texture2D = v.rigs.items_vp.get_texture()
	for q in game.loot:
		var a := clampf(5.0 - q.age, 0.0, 1.0)
		var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - q.age * 5.0)
		var tx: String = Defs.ITEM_NAMES[q.k] + ("  +%d" % q.a if q.a > 1 or q.k <= 8 else "")
		var tw := font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var x := size.x - (150.0 if Settings.touch else 22.0) - tw
		var col: Color = Defs.ITEM_COL[q.k].lightened(0.25)
		_text(Vector2(x, y + 6), tx, Color(col.r, col.g, col.b, a), 16)
		var sz := 36.0 * pop
		draw_texture_rect_region(tex, Rect2(Vector2(x - 26, y) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Rect2(q.k * Rigs.ITEM_W, 0, Rigs.ITEM_W, Rigs.ITEM_W), Color(1, 1, 1, a))
		y += 32.0


## Справа сверху: напарники
func _draw_team(s: Dictionary) -> void:
	if game.cfg.mode != "coop":
		return
	var y := 78.0 if Settings.touch else 12.0
	for p in s.pl:
		if int(p[Defs.P_ID]) == game.my_id:
			continue
		var c := Defs.suit(int(p[Defs.P_COL]))
		var r := Rect2(size.x - 202, y, 190, 40)
		var st := int(p[Defs.P_ST])
		_text(r.position + Vector2(14, 17), str(p[Defs.P_NAME]), c.lightened(0.2), 14)
		var where := "погиб" if st == 2 else ("РАНЕН" if st == 1 else ("бункер %d" % int(p[Defs.P_Z]) if int(p[Defs.P_Z]) > 0 else ""))
		var tw := font.get_string_size(where, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(Vector2(r.end.x - tw - 8, y + 17), where, Color(1, 0.4, 0.3) if st > 0 else C_DIM, 12)
		_bar2(Rect2(r.position + Vector2(14, 25), Vector2(166, 7)), float(p[Defs.P_HP]) / float(p[Defs.P_MHP]) if st == 0 else 0.0, _hp_col(float(p[Defs.P_HP]) / float(p[Defs.P_MHP])))
		y += 46


static func _hp_col(k: float) -> Color:
	return Color(0.92, 0.26, 0.22).lerp(Color(0.40, 0.88, 0.45), smoothstep(0.15, 0.75, k))


## Слева снизу: портрет, здоровье, воздух, батарея, климат
func _draw_vitals() -> void:
	var p := me
	var hp: float = p[Defs.P_HP]
	var mhp: float = p[Defs.P_MHP]
	var suitc := Defs.suit(int(p[Defs.P_COL]))
	var blink := int(t * 5.0) % 2 == 0
	# квадратный портрет: рамка цвета скафандра, снизу полоска опыта, в углу уровень
	var fr := Rect2(14, size.y - 108, 94, 94)
	draw_rect(fr, Color(suitc.r * 0.10, 0.03 + suitc.g * 0.10, 0.035 + suitc.b * 0.10, 0.92))
	var tex: Texture2D = v.poses.get(game.my_id)
	if tex:
		draw_texture_rect_region(tex, Rect2(fr.position + Vector2(3, 3), Vector2(88, 82)), Rect2(26, 11, 32, 29.8), Color(1.6, 0.6, 0.6) if float(p[Defs.P_HURT]) > 0.0 else Color.WHITE)
	var lvl := int(p[Defs.P_LVL])
	draw_rect(Rect2(fr.position + Vector2(0, 86), Vector2(94, 8)), Color(0.02, 0.05, 0.05))
	draw_rect(Rect2(fr.position + Vector2(0, 86), Vector2(94.0 * clampf(float(p[Defs.P_XP]) / Defs.xp_need(lvl), 0.0, 1.0), 8)), C_ACC)
	draw_rect(fr, suitc.darkened(0.15), false, 2.0)
	var ls := str(lvl)
	var lw := font.get_string_size(ls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12.0
	draw_rect(Rect2(fr.end.x - lw, fr.position.y, lw, 21), C_ACC)
	_text(Vector2(fr.end.x - lw + 6, fr.position.y + 16), ls, Color(0.08, 0.05, 0.0), 15, false)
	var x := 122.0
	var w := 232.0
	var climate: String = Defs.PLANETS[int(cp.get("pl", 0))].climate if not cp.is_empty() else ""
	var y := size.y - (104.0 if climate != "" else 84.0)
	var hc := _hp_col(hp / mhp)
	_bar2(Rect2(x, y, w, 22), hp / mhp, Color(1.0, 0.75, 0.70) if hp / mhp < 0.25 and blink else hc, "%d / %d" % [ceili(hp), int(mhp)])
	y += 28
	var o2: float = p[Defs.P_O2]
	_mini(Vector2(x, y), w, "ВОЗДУХ", o2 / 100.0, Color(0.42, 0.78, 1.0), o2 < 25 and blink)
	y += 18
	_mini(Vector2(x, y), w, "БАТАРЕЯ", float(p[Defs.P_BAT]) / float(p[Defs.P_MBAT]), Color(0.74, 0.92, 0.35), false)
	if climate != "":
		y += 18
		var tp: float = p[Defs.P_TEMP]
		_mini(Vector2(x, y), w, climate, tp / 100.0, Defs.PLANETS[int(cp.pl)].col, tp < 30 and blink)
		if zone == 0 and int(p[Defs.P_SHEL]) == 1:
			_text(Vector2(x + w + 14, y + 10), "в укрытии", Color(0.6, 1.0, 0.7), 12)
		elif tp < 30:
			_text_c(184.0 if Settings.touch else size.x * 0.5, size.y - 176, "Нужно укрытие: " + Defs.PLANETS[int(cp.pl)].relief, Color(1.0, 0.6, 0.4), 15)
	# состояния: плюсы и минусы с секундами
	var fxb: PackedByteArray = p[Defs.P_FX]
	var fy := size.y - (142.0 if climate != "" else 122.0)
	for i in fxb.size():
		if fxb[i] > 0:
			var q: Array = Defs.STATUS[i]
			_text(Vector2(x, fy), ("▲ " if q[3] else "▼ ") + "%s %d с" % [q[1], fxb[i]], q[2], 14)
			fy -= 19.0
	# запасы строкой над полосками
	var ty := size.y - (118.0 if climate != "" else 98.0)
	_text(Vector2(x, ty), "лом %d" % int(p[Defs.P_SCRAP]), Color(0.84, 0.87, 0.90), 14)
	_text(Vector2(x + 78, ty), "аптечек %d" % int(p[Defs.P_MED]), Color(1.0, 0.50, 0.46) if int(p[Defs.P_MED]) > 0 else C_DIM, 14)
	_text(Vector2(x + 184, ty), "убито %d" % int(p[Defs.P_KILLS]), C_DIM, 14)


func _mini(p: Vector2, w: float, label: String, k: float, col: Color, warn: bool) -> void:
	_text(p + Vector2(0, 10), label, Color(1.0, 0.45, 0.35) if warn else C_DIM, 11)
	draw_rect(Rect2(p.x + 84, p.y + 1, w - 84, 9), Color(0.08, 0.12, 0.12))
	draw_rect(Rect2(p.x + 84, p.y + 1, (w - 84) * clampf(k, 0, 1), 9), Color(1, 0.35, 0.25) if warn else col)


## Справа внизу: оружие в руках крупно, остальные два — строками над ним
func _draw_belt() -> void:
	var p := me
	var packed := int(p[Defs.P_WM])
	var cur := int(p[Defs.P_CUR])
	var guns: Texture2D = v.rigs.guns_vp.get_texture()
	var rx := size.x - 22.0
	var y := size.y - 24.0
	var wi := int(p[Defs.P_W])
	var w: Dictionary = Defs.WEAPONS[wi]
	var am := "∞"
	var low := false
	if w.ammo != "":
		var have := float(p[Defs.P_AL + Defs.AMMO_KEYS.find(w.ammo)])
		am = str(int(have))
		low = have < Defs.AMMO_MAX[w.ammo] * 0.06
	# патроны большой цифрой, имя под ней
	var tw := font.get_string_size(am, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_text(Vector2(rx - tw, y - 16), am, Color(1.0, 0.36, 0.30) if low else Color.WHITE, 44)
	var u := int(p[Defs.P_UP][wi])
	var wn: String = w.name + (" +%d" % Defs.up_lv(u) if Defs.up_lv(u) > 0 else "") + (" · " + Defs.MODS[Defs.up_mod(u)].name if Defs.up_mod(u) >= 0 else "")
	var nw := font.get_string_size(wn, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_text(Vector2(rx - nw, y + 4), wn, C_ACC, 15)
	var gx := rx - maxf(tw, nw) - 206.0
	for o in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
		draw_texture_rect_region(guns, Rect2(Vector2(gx, y - 72) + o, Vector2(192, 83)), Rect2(wi * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H), Color(0, 0, 0, 0.7))
	draw_texture_rect_region(guns, Rect2(gx, y - 72, 192, 83), Rect2(wi * Rigs.GUN_W, 0, Rigs.GUN_W, Rigs.GUN_H))
	# остальные слоты
	var sy := y - 92.0
	for i in range(Defs.SLOTS - 1, -1, -1):
		var q := Defs.slot_weapon(packed, i)
		var sel := i == cur
		var tx := "пусто"
		if q >= 0:
			tx = Defs.WEAPONS[q].name
			if Defs.WEAPONS[q].ammo != "":
				tx += "  %d" % int(p[Defs.P_AL + Defs.AMMO_KEYS.find(Defs.WEAPONS[q].ammo)])
		var col := Color.WHITE if sel else (Color(0.72, 0.79, 0.77) if q >= 0 else Color(0.42, 0.48, 0.47))
		var lw := font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(Vector2(rx - 22 - lw, sy), tx, col, 14)
		_text(Vector2(rx - 9, sy), str(i + 1), C_ACC if sel else Color(0.60, 0.54, 0.40), 14)
		sy -= 21.0


## Заставка при высадке
func _draw_card() -> void:
	var tt: float = game.card_t
	if tt <= 0.0 or cp.is_empty() or game.cfg.mode != "coop":
		return
	var a := clampf(tt / 1.2, 0.0, 1.0)
	var pl: Dictionary = Defs.PLANETS[int(cp.pl)]
	var y := size.y * 0.36
	draw_rect(Rect2(0, y - 78, size.x, 150), Color(0.0, 0.015, 0.02, 0.80 * a))
	var c: Color = pl.col
	draw_rect(Rect2(0, y - 78, size.x, 2), Color(c.r, c.g, c.b, a))
	draw_rect(Rect2(0, y + 70, size.x, 2), Color(c.r, c.g, c.b, a))
	_text_c(size.x * 0.5, y - 14, pl.name.to_upper(), Color(c.r, c.g, c.b, a), 48)
	_text_c(size.x * 0.5, y + 16, pl.sub, Color(0.75, 0.82, 0.80, a), 16)
	_text_c(size.x * 0.5, y + 48, pl.lore, Color(1, 1, 1, a), 16)


## Поездка в лифте. Сначала платформа уходит в шахту прямо в мире (это рисует view), потом экран темнеет
## и открывается разрез земли: платформа с экипажем едет сквозь породу. В конце — снова мир.
const SHAFT_H := 2600.0        # длина шахты в точках, это 40 метров


func _draw_lift(l: float) -> void:
	var k := 1.0 - absf(l) / Sim.LIFT_T
	var black := smoothstep(0.22, 0.29, k) * (1.0 - smoothstep(0.74, 0.80, k))
	if black <= 0.0:
		return
	if black < 0.99:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, black))
		return
	var down := l > 0.0
	var q := smoothstep(0.27, 0.76, k)
	var depth := (q if down else 1.0 - q) * SHAFT_H
	var speed := sin(PI * clampf((k - 0.27) / 0.49, 0.0, 1.0))
	var bi: int = zone - 1
	if zone == 0:
		bi = 0
		for i in game.world.hatches.size():
			if Vector2(game.world.hatches[i]).distance_to(v.cam) < Vector2(game.world.hatches[bi]).distance_to(v.cam):
				bi = i
	var th := BunkerGen.theme_of(bi)
	var shake := Vector2(sin(t * 47.0), cos(t * 39.0)) * speed * 1.2
	var c := Vector2(size.x * 0.5, size.y * 0.62) + shake
	if th == 4:
		_shaft_sea(c, depth)
	else:
		_shaft_ground(c, depth, th)
	_shaft_tube(c, depth)
	_shaft_car(c, depth, speed, down)
	# подписи
	var m := int(depth / SHAFT_H * 40.0)
	_text(Vector2(40, size.y - 74), "ВНИЗ" if down else "НАВЕРХ", C_ACC, 20)
	_text(Vector2(40, size.y - 32), "-%d м" % m, Color.WHITE, 44)
	for i in 3:
		var a := fmod(t * 1.8 + (i if down else 2 - i) * 0.33, 1.0)
		var y := size.y - 104.0 + i * 13.0
		var s := 1.0 if down else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(172, y - 4 * s), Vector2(196, y - 4 * s), Vector2(184, y + 7 * s)]), Color(C_ACC.r, C_ACC.g, C_ACC.b, 0.25 + 0.75 * a))
	var name_s: String = ("подводная база" if th == 4 else "бункер %d · %s" % [bi + 1, BunkerGen.THEMES[th].to_lower()]) if down else Defs.PLANETS[int(cp.get("pl", 0))].name
	var tw := font.get_string_size(name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_text(Vector2(size.x - tw - 40, size.y - 34), name_s, C_TXT, 18)
	var fade := 1.0 - smoothstep(0.29, 0.35, k) * (1.0 - smoothstep(0.68, 0.74, k))
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade))


## Слои породы, которые проезжают мимо: у каждой планеты свои
func _shaft_ground(c: Vector2, depth: float, th: int) -> void:
	var pl := int(cp.get("pl", 0))
	var soil: Array = [
		[Color(0.10, 0.24, 0.13), Color(0.19, 0.125, 0.075), Color(0.125, 0.105, 0.095), Color(0.075, 0.085, 0.105)],
		[Color(0.62, 0.72, 0.82), Color(0.24, 0.36, 0.48), Color(0.13, 0.21, 0.31), Color(0.075, 0.105, 0.16)],
		[Color(0.16, 0.10, 0.08), Color(0.22, 0.09, 0.055), Color(0.145, 0.065, 0.05), Color(0.10, 0.055, 0.055)],
		[Color(0.27, 0.13, 0.33), Color(0.16, 0.10, 0.19), Color(0.10, 0.10, 0.155), Color(0.065, 0.085, 0.115)]][pl]
	var night := int(game.snap.tm[1]) == 1
	var sky: Color = Color(0.03, 0.05, 0.11) if night else [Color(0.20, 0.34, 0.36), Color(0.42, 0.54, 0.66), Color(0.36, 0.17, 0.11), Color(0.25, 0.17, 0.33)][pl]
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	# границы слоёв волнистые
	var bands := [[0.0, soil[0]], [60.0, soil[1]], [760.0, soil[2]], [1650.0, soil[3]], [2330.0, Color(0.17, 0.185, 0.19)]]
	for b in bands.size():
		var y0: float = c.y + bands[b][0] - depth
		var y1: float = c.y + (bands[b + 1][0] if b + 1 < bands.size() else 4000.0) - depth + 40.0
		if y1 < 0.0 or y0 - 40.0 > size.y:
			continue
		var x := 0.0
		while x < size.x:
			var w := 0.0 if b == 4 else (sin(x * 0.011 + b * 2.1) * 13.0 + sin(x * 0.037 + b) * 6.0) * (0.35 if b == 0 else 1.0)
			draw_rect(Rect2(x, y0 + w, 17, maxf(0.0, y1 - y0 - w)), bands[b][1])
			x += 16.0
	# порода набрана символами, как и весь мир
	var gy0 := floori((depth - c.y) / 24.0)
	for r in range(gy0, gy0 + int(size.y / 24.0) + 2):
		if r < 0:
			continue
		var wy := r * 24.0
		var y := c.y + wy - depth
		var base: Color = soil[1] if wy < 760.0 else (soil[2] if wy < 1650.0 else (soil[3] if wy < 2330.0 else Color(0.17, 0.185, 0.19)))
		for i in int(size.x / 26.0) + 1:
			var x := i * 26.0
			var h := Defs.hash2(i + 7, r)
			if absf(x - c.x) < 176.0 or h % 5 < 2:
				continue
			var gl: String = ["·", ",", "~", "o", "%", ":"][(h >> 4) % 6] if wy < 2330.0 else ["=", "|", "#", "+"][(h >> 4) % 4]
			draw_char(font, Vector2(x + (h >> 9) % 9, y + 12), gl, 17, base.lightened(0.10 + 0.05 * ((h >> 13) % 4)))
	# находки в породе: валуны, кристаллы, кости и те, кто смотрит из нор
	for r in range(floori((depth - c.y) / 210.0), floori((depth + size.y) / 210.0) + 1):
		if r < 1 or r > 10:
			continue
		for side in [-1.0, 1.0]:
			var h := Defs.hash2(r * 5 + int(side) * 2 + 11, pl * 13 + 5)
			var p := Vector2(c.x + side * (240.0 + (h % 1000) / 1000.0 * maxf(60.0, size.x * 0.5 - 330.0)), c.y + r * 210.0 + (h >> 10) % 90 - depth)
			match (h >> 18) % 4:
				0:
					draw_circle(p, 34, soil[3].lightened(0.13))
					draw_circle(p - Vector2(9, 10), 21, soil[3].lightened(0.23))
				1:
					var cc: Color = [Color(0.35, 0.95, 1.0), Color(0.75, 0.92, 1.0), Color(1.0, 0.55, 0.15), Color(0.65, 1.0, 0.55)][pl]
					for g in 3:
						draw_circle(p, 62.0 - g * 17.0, Color(cc.r, cc.g, cc.b, 0.07))
					for g in 5:
						var a := -PI / 2 + (g - 2) * 0.45
						var tip := p + Vector2(cos(a), sin(a)) * (44.0 - absf(g - 2) * 9.0)
						var o := Vector2(-sin(a), cos(a)) * 7.0
						draw_colored_polygon(PackedVector2Array([p + o, tip, p - o]), cc.darkened(0.12 * absf(g - 2)))
				2:
					var bone := Color(0.72, 0.69, 0.58)
					draw_line(p - Vector2(46, 0), p + Vector2(40, 6), bone, 6.0)
					for g in 5:
						draw_arc(p + Vector2(-32 + g * 16, 2), 19, 0.3, PI - 0.3, 8, bone, 3.0)
					draw_circle(p + Vector2(54, 5), 13, bone)
					draw_circle(p + Vector2(58, 3), 4, soil[3].darkened(0.5))
				3:
					draw_circle(p, 44, soil[3].darkened(0.65))
					if fmod(t + (h & 7), 3.4) > 0.25:
						var look := Vector2(clampf((c.x - p.x) * 0.02, -5, 5), clampf((c.y - p.y) * 0.02, -5, 5))
						for g in [-13.0, 13.0]:
							draw_circle(p + Vector2(g, -4) + look, 6, Color(1.0, 0.82, 0.30))
							draw_circle(p + Vector2(g, -4) + look * 1.4, 2.5, Color(0.1, 0, 0))
	# внизу — бетон бункера с полосой его цвета
	var by := c.y + 2330.0 - depth
	if by < size.y:
		draw_rect(Rect2(0, by, size.x, 10), v.THEME_COL[th].darkened(0.25))


func _shaft_tube(c: Vector2, depth: float) -> void:
	var w := 166.0
	var top := maxf(0.0, c.y - depth - 20.0)
	draw_rect(Rect2(c.x - w, top, w * 2.0, size.y - top), Color(0.030, 0.038, 0.042))
	# кольца крепи и балки задней стены
	for r in range(floori((depth - c.y) / 110.0), floori((depth + size.y) / 110.0) + 1):
		if r < 0:
			continue
		var y := c.y + r * 110.0 - depth
		draw_rect(Rect2(c.x - w, y, w * 2.0, 12), Color(0.105, 0.125, 0.135))
		draw_rect(Rect2(c.x - w, y, w * 2.0, 3), Color(0.17, 0.20, 0.21))
		draw_line(Vector2(c.x - w + 20, y + 12), Vector2(c.x + w - 20, y + 110), Color(0.060, 0.074, 0.080), 5.0)
		draw_line(Vector2(c.x + w - 20, y + 12), Vector2(c.x - w + 20, y + 110), Color(0.060, 0.074, 0.080), 5.0)
	for x in [-1.0, 1.0]:
		draw_rect(Rect2(c.x + x * w - (16.0 if x < 0 else 0.0), top, 16, size.y - top), Color(0.20, 0.215, 0.21))
		draw_rect(Rect2(c.x + x * 132.0 - 4.0, top, 8, size.y - top), Color(0.27, 0.30, 0.31))
		draw_rect(Rect2(c.x + x * 132.0 - 4.0, top, 2, size.y - top), Color(0.46, 0.50, 0.51))
	# лампы и отметки глубины
	for r in range(floori((depth - c.y) / 325.0), floori((depth + size.y) / 325.0) + 1):
		if r < 0:
			continue
		var y := c.y + r * 325.0 + 70.0 - depth
		for x in [-1.0, 1.0]:
			var p := Vector2(c.x + x * 155.0, y)
			for g in 5:
				draw_circle(p, 105.0 - g * 19.0, Color(1.0, 0.78, 0.42, 0.035))
			draw_rect(Rect2(p - Vector2(7, 13), Vector2(14, 26)), Color(1.0, 0.90, 0.62))
		if r % 2 == 0 and r > 0:
			_text(Vector2(c.x + 176.0, y + 5), "-%d" % (r * 5), Color(0.62, 0.68, 0.66), 14)


## Платформа с экипажем: те же 3D-космонавты, что и в мире
func _shaft_car(c: Vector2, depth: float, speed: float, down: bool) -> void:
	var near := absf(fposmod(depth - 70.0 + 162.5 - 90.0, 325.0) - 162.5) / 162.5
	var lit := lerpf(1.0, 0.52, near)
	# тросы и верхняя балка
	for x in [-84.0, 84.0]:
		draw_line(Vector2(c.x + x, 0), Vector2(c.x + x, c.y - 214), Color(0.34, 0.36, 0.37), 3.0)
	var steel := Color(0.40, 0.44, 0.47) * lit
	steel.a = 1.0
	var yel := Color(0.95, 0.72, 0.18) * lit
	yel.a = 1.0
	draw_rect(Rect2(c.x - 128, c.y - 222, 256, 16), steel)
	draw_rect(Rect2(c.x - 34, c.y - 238, 68, 18), steel.darkened(0.25))
	draw_circle(Vector2(c.x, c.y - 200), 7, Color(1.0, 0.92, 0.66))
	for g in 4:
		draw_circle(Vector2(c.x, c.y - 200), 90.0 - g * 20.0, Color(1.0, 0.85, 0.55, 0.04))
	for x in [-122.0, 114.0]:
		draw_rect(Rect2(c.x + x, c.y - 210, 8, 210), steel.darkened(0.2))
	# задняя решётка
	for i in 11:
		draw_line(Vector2(c.x - 110 + i * 22, c.y - 92), Vector2(c.x - 110 + i * 22, c.y), steel.darkened(0.45), 2.0)
	draw_rect(Rect2(c.x - 116, c.y - 96, 232, 6), yel.darkened(0.2))
	# экипаж
	var crew: Array = []
	for p in game.snap.pl:
		if absf(float(p[Defs.P_LIFT])) > 0.0 and int(p[Defs.P_Z]) == zone and v.poses.has(int(p[Defs.P_ID])) \
				and Vector2(p[Defs.P_X], p[Defs.P_Y]).distance_to(v.cam) < 4.0:
			crew.append(p)
	var foot := Rigs.PLAYER_PX * 0.5 + Rigs.foot(0.95, Rigs.PPA)
	var z := 3.0
	for i in crew.size():
		var x := c.x + (i - (crew.size() - 1) * 0.5) * 66.0
		var bob := sin(t * 2.4 + i) * 1.2 + (sin(t * 31.0 + i) * speed)
		var r := Rect2(x - Rigs.PLAYER_PX * z * 0.5, c.y + 4.0 - foot * z + bob, Rigs.PLAYER_PX * z, Rigs.PLAYER_PX * z)
		var tex: Texture2D = v.poses[int(crew[i][Defs.P_ID])]
		for o in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
			draw_texture_rect(tex, Rect2(r.position + o, r.size), false, Color(0, 0, 0, 0.8))
		draw_texture_rect(tex, r, false, Color(lit, lit * 0.97, lit * 0.92))
	# настил с полосами и ролики на рельсах
	draw_rect(Rect2(c.x - 128, c.y, 256, 18), steel)
	for i in 16:
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 128 + i * 16, c.y + 16), Vector2(c.x - 120 + i * 16, c.y + 16), Vector2(c.x - 112 + i * 16, c.y + 4), Vector2(c.x - 120 + i * 16, c.y + 4)]), yel if i % 1 == 0 else steel)
	draw_line(Vector2(c.x - 118, c.y + 18), Vector2(c.x, c.y + 52), steel.darkened(0.3), 7.0)
	draw_line(Vector2(c.x + 118, c.y + 18), Vector2(c.x, c.y + 52), steel.darkened(0.3), 7.0)
	for x in [-132.0, 132.0]:
		for y in [-150.0, 8.0]:
			draw_circle(Vector2(c.x + x, c.y + y), 9, steel.darkened(0.5))
			var a: float = depth * 0.09 + y
			draw_line(Vector2(c.x + x, c.y + y) - Vector2.from_angle(a) * 7.0, Vector2(c.x + x, c.y + y) + Vector2.from_angle(a) * 7.0, steel, 2.0)
		# искры с рельсов
		for i in 7:
			var f := fmod(t * 3.1 + i * 0.143 + absf(x), 1.0)
			if speed > 0.35 and sin(t * 9.0 + x) > -0.2:
				var sp := Vector2(c.x + x, c.y + 8) + Vector2(-signf(x) * (6.0 + f * 46.0 * (0.4 + 0.1 * i)), (-1.0 if down else 1.0) * f * 80.0 + f * f * 40.0)
				draw_line(sp, sp + Vector2(-signf(x) * 4.0, (-9.0 if down else 9.0)), Color(1.0, 0.80, 0.35, 1.0 - f), 2.0)
	# передняя калитка
	for i in 9:
		draw_line(Vector2(c.x - 112 + i * 28, c.y - 46), Vector2(c.x - 112 + i * 28, c.y), Color(steel.r, steel.g, steel.b, 0.75), 3.0)
	draw_rect(Rect2(c.x - 116, c.y - 50, 232, 6), yel)
	# пыль летит навстречу
	for i in 26:
		var h := Defs.hash2(i, 61)
		var px := c.x - 150.0 + (h % 300)
		var py := fposmod(((h >> 9) % 900) + (-depth if down else -depth) * (1.2 + (i % 4) * 0.25), size.y)
		draw_line(Vector2(px, py), Vector2(px, py + 3.0 + speed * 22.0), Color(0.9, 0.85, 0.7, 0.16), 1.0)


## Мини-игра взлома: повторить стрелки до конца таймера
func _draw_hack() -> void:
	var hk: Dictionary = game.hack
	var r := Rect2(size.x * 0.5 - 250, (12.0 if Settings.touch else size.y * 0.5 - 200), 500, 190)
	_panel(r, Color(0.35, 1.0, 0.55, 0.9))
	var cx := size.x * 0.5
	_text_c(cx, r.position.y + 34, "ВЗЛОМ ТЕРМИНАЛА", Color(0.45, 1.0, 0.60), 20)
	var n: int = hk.seq.size()
	for i in n:
		var q := Rect2(cx - n * 35.0 + i * 70.0 + 5, r.position.y + 54, 60, 60)
		var done: bool = i < hk.i
		var now: bool = i == hk.i
		draw_rect(q, Color(0.08, 0.36, 0.16) if done else (Color(0.42, 0.30, 0.06) if now else Color(0.03, 0.08, 0.06)))
		draw_rect(q, C_ACC if now else Color(0.25, 0.6, 0.4, 0.7), false, 2.0)
		var d: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][hk.seq[i]]
		var m := q.get_center()
		var sd := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([m + d * 18, m - d * 4 + sd * 15, m - d * 4 - sd * 15]), Color.WHITE if now else Color(0.55, 0.85, 0.65))
		draw_line(m - d * 4, m - d * 17, Color.WHITE if now else Color(0.55, 0.85, 0.65), 7.0)
	draw_rect(Rect2(r.position.x + 25, r.position.y + 128, 450, 6), Color(0.08, 0.14, 0.12))
	draw_rect(Rect2(r.position.x + 25, r.position.y + 128, 450 * clampf(hk.t / 6.0, 0, 1), 6), Color(0.45, 1.0, 0.6) if hk.t > 2.0 else Color(1, 0.35, 0.25))
	_text_c(cx, r.position.y + 162, ("Жми стрелки" if Settings.touch else "Жми WASD") + " по порядку. Ошибка — удар током и тревога.", C_DIM, 14)


func _hint(s: Dictionary, g: Grid, p: Array) -> String:
	var pos := Vector2(p[Defs.P_X], p[Defs.P_Y])
	var c := Vector2i(floori(pos.x), floori(pos.y))
	for q in s.pl:
		if q != p and int(q[Defs.P_ST]) == 1 and int(q[Defs.P_Z]) == zone and Vector2(q[Defs.P_X], q[Defs.P_Y]).distance_to(pos) < 1.9:
			return "[держи E] Поднять %s" % q[Defs.P_NAME]
	var it: PackedFloat32Array = s.it
	for i in range(0, it.size(), 4):
		if int(it[i + 3]) == zone and absf(it[i + 1] - pos.x) < 1.5 and absf(it[i + 2] - pos.y) < 1.5:
			var wi: int = Sim._item_weapon(int(it[i]))
			if Sim.is_mod(int(it[i])):
				var mw: int = Defs.slot_weapon(int(p[Defs.P_WM]), int(p[Defs.P_CUR]))
				if mw >= 0:
					var m := int(it[i]) - Defs.MOD0
					return "[E] Поставить модуль «%s» в %s: %s" % [Defs.MODS[m].name, Defs.WEAPONS[mw].name, Defs.MODS[m].desc.to_lower()]
			if wi < 0:
				continue
			var pk := int(p[Defs.P_WM])
			var has := false
			var free := false
			for q in Defs.SLOTS:
				has = has or Defs.slot_weapon(pk, q) == wi
				free = free or Defs.slot_weapon(pk, q) < 0
			if not has and not free:
				return "[E] Взять: %s вместо %s" % [Defs.WEAPONS[wi].name, Defs.WEAPONS[int(p[Defs.P_W])].name]
	var fr := Forge.row(s, zone)
	if not fr.is_empty() and not v.forge().is_empty():
		var fh := Forge.hint(fr, game.bunkers[zone - 1], g, pos, p)
		if fh != "":
			return fh
	var sh := _spot_hint(s, pos, p)
	if sh != "":
		return sh
	if zone == 0 and cp.has("q"):
		var ob: PackedFloat32Array = cp.q.get("ob", PackedFloat32Array())
		for i in range(0, ob.size(), 4):
			if int(ob[i]) != Quest.O_ROD:
				continue
			if int(ob[i + 3]) == int(p[Defs.P_ID]):
				var dr := Vector2(game.world.quest.drill) + Vector2(0.5, 0.5)
				return "[E] Вставить стержень в бур" if pos.distance_to(dr) < 3.4 else "[E] Бросить стержень"
			if ob[i + 3] < 1.0 and Vector2(ob[i + 1], ob[i + 2]).distance_to(pos) < 1.7:
				return "[E] Поднять стержень"
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var tt := g.at(c.x + dx, c.y + dy)
			if tt == Defs.T.ROCKET and not cp.is_empty() and game.cfg.mode == "coop":
				match int(cp.st):
					0: return "[E] Начать сборку" if int(cp.pa) >= 5 else "Нужны все 5 деталей: есть %d" % int(cp.pa)
					1: return "[E] Чинить (3 лома)" if cp.hp < 0.99 else "Сборка идёт: %d%%" % int(cp.pr * 100.0)
					2: return "[E] Чинить (3 лома)" if cp.hp < 0.99 else (("[E] ПУСК" if cp.q.d else "Сначала: " + cp.q.tx) if int(cp.fu) >= 6 else "Нужно топливо: %d из 6" % int(cp.fu))
				return ""
			if tt == Defs.T.HATCH or tt == Defs.T.LADDER:
				if pos.y < c.y + dy + 1.15:
					return "[E] Вниз, в бункер ▼" if tt == Defs.T.HATCH else "[E] Наверх ▲"
				return "Встань на платформу лифта"
			var qs := int(cp.get("q", {}).get("s", 0))
			match tt:
				Defs.T.TOWER_OFF:
					var ch_ob: PackedFloat32Array = cp.get("q", {}).get("ob", PackedFloat32Array())
					for i in range(0, ch_ob.size(), 4):
						if int(ch_ob[i]) == Quest.O_CHARGE and floori(ch_ob[i + 1]) == c.x + dx and floori(ch_ob[i + 2]) == c.y + dy:
							return "Держись рядом, передатчик греется"
				Defs.T.TOWER_ON: return "[E] Выйти на связь" if qs == 1 else ""
				Defs.T.DRILL: return ["Неси сюда светящиеся стержни", "[E] Сбросить пар", "", ""][mini(qs, 3)]
				Defs.T.ALTAR: return "[E] Взять Огненное сердце" if qs == 1 else ("Направь луч на три замка" if qs == 0 else "")
				Defs.T.MOTHER, Defs.T.SHROOM, Defs.T.MIRROR:
					if qs > 0 and not (tt == Defs.T.MOTHER and qs == 1):
						return ""
				Defs.T.DOOR:
					if not game.bunkers[zone - 1].valves.is_empty():
						return "За дверью вода: открой все вентили"
			if game.cfg.mode != "coop" and tt >= Defs.T.TOWER_OFF and not (tt >= Defs.T.VALVE_OFF and tt <= Defs.T.POD_OPEN):
				continue
			if HINT_OF.has(tt):
				return HINT_OF[tt]
	return ""


func _spot_hint(s: Dictionary, pos: Vector2, p: Array) -> String:
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	var on := 0
	for i in range(0, ev.size(), 6):
		on += 1 if int(ev[i]) == Happen.TELE and ev[i + 4] >= 1.0 else 0
	for i in range(0, ev.size(), 6):
		if int(ev[i + 3]) != zone or Vector2(ev[i + 1], ev[i + 2]).distance_to(pos) > 1.9:
			continue
		var stt := ev[i + 4]
		match int(ev[i]):
			Happen.CARGO: return "[держи E] Вскрыть груз"
			Happen.DIG: return "[держи E] Откопать тайник"
			Happen.ROBOT: return "[держи E] Починить робота (12 лома)" if int(p[Defs.P_SCRAP]) >= 12 else "Робот сломан: нужно 12 лома"
			Happen.TELE: return "[E] Запустить телепорт" if stt < 1.0 else ("[E] Прыгнуть к другому телепорту" if on > 1 else "Работает. Найди ещё один телепорт")
			Happen.ALTAR:
				if stt < 1.0:
					return "[E] Отдать алтарю 25 здоровья: дар или беда"
			Happen.SIREN:
				if stt <= 0.0:
					return "[E] Включить сирену: три волны врагов за награду"
			Happen.SLOT: return "[E] Сыграть (5 лома)"
	return ""


func _map_markers(s: Dictionary, r: Rect2, scale: float, dot: float) -> void:
	if zone == 0:
		for i in game.world.hatches.size():
			if not sea_seen(i):
				continue
			# пустые бункеры серые, рядом с остальными — сколько ящиков осталось
			var hp: Vector2 = r.position + Vector2(game.world.hatches[i]) * scale
			var cl: Array = game.crates_left(i + 1)
			draw_rect(Rect2(hp - Vector2(dot, dot) * 0.5, Vector2(dot, dot)), Color(1.0, 0.85, 0.2) if cl[0] > 0 else Color(0.45, 0.48, 0.48))
			_text(hp + Vector2(dot * 0.8, 5), str(cl[0]) if cl[0] > 0 else "пусто", Color(1.0, 0.88, 0.5) if cl[0] > 0 else Color(0.55, 0.60, 0.60), 11)
	var en: PackedFloat32Array = s.en
	for k in range(0, en.size(), 8):
		if int(en[k + 3]) == zone and int(en[k + 5]) == 0:
			draw_rect(Rect2(r.position + Vector2(en[k + 1], en[k + 2]) * scale - Vector2(1, 1), Vector2(2, 2)), Color(1, 0.2, 0.2))
	if zone == 0 and not cp.is_empty():
		var mk: PackedFloat32Array = cp.mk
		for i in range(0, mk.size(), 3):
			var q: Vector2 = r.position + Vector2(mk[i + 1], mk[i + 2]) * scale
			v.goal_icon(self, q, mk[i], 8.0)
	var ev: PackedFloat32Array = s.get("ev", PackedFloat32Array())
	for i in range(0, ev.size(), 6):
		var kd := int(ev[i])
		if int(ev[i + 3]) != zone or ev[i + 4] < 0.0 or kd == Happen.DIG or kd == Happen.BOT or ((kd == Happen.ALTAR or kd == Happen.SIREN) and ev[i + 4] >= 1.0):
			continue
		var q := r.position + Vector2(ev[i + 1], ev[i + 2]) * scale
		var ec: Color = v.SPOT[kd][1]
		draw_circle(q, 6.0, Color(0, 0, 0, 0.8))
		draw_circle(q, 4.0, ec)
		_text(q + Vector2(8, 5), Happen.NAMES[kd].to_lower(), ec, 11)
	for q in game.pings:
		if q.z == zone:
			v.ping_icon(self, r.position + q.pos * scale, 8.0 + 1.5 * sin(t * 6.0), v.ping_col(s, q.by))
	for p in s.pl:
		if int(p[Defs.P_Z]) != zone or int(p[Defs.P_ST]) == 2:
			continue
		if game.cfg.mode == "pvp" and int(p[Defs.P_ID]) != game.my_id:
			continue
		var c := Defs.suit(int(p[Defs.P_COL]))
		var pp := r.position + Vector2(p[Defs.P_X], p[Defs.P_Y]) * scale
		draw_rect(Rect2(pp - Vector2(dot, dot) * 0.6, Vector2(dot, dot) * 1.2), Color.BLACK)
		draw_rect(Rect2(pp - Vector2(dot, dot) * 0.5, Vector2(dot, dot)), c if int(t * 4) % 2 == 0 or int(p[Defs.P_ID]) != game.my_id else Color.WHITE)


func _draw_bigmap(s: Dictionary) -> void:
	var g: Grid = game.maps[zone]
	var avail := size - Vector2(120, 150)
	var scale := minf(avail.x / g.w, avail.y / g.h)
	var sz := Vector2(g.w, g.h) * scale
	var r := Rect2((size - sz) * 0.5 + Vector2(0, 14), sz)
	_dim()
	_text_c(size.x * 0.5, r.position.y - 20, "КАРТА" if zone == 0 else "ПЛАН БУНКЕРА %d" % zone, Color.WHITE, 24)
	draw_texture_rect(map_tex[zone], r, false)
	_panel_frame(r.grow(6))
	_map_markers(s, r, scale, maxf(5.0, scale * 2.0))
	if zone == 0:
		var cp: Vector2 = r.position + game.world.crash * scale
		_text_c(cp.x, cp.y - 10, "корабль", Color(1, 0.7, 0.4), 13)
	_text_c(size.x * 0.5, r.end.y + 30, "бункеры — жёлтые, цифра — ящики · детали — ромб · топливо — капля · станции — кольцо · задание — звезда" + ("" if Settings.touch else " · M закрыть"), C_DIM, 14)


func _panel_frame(r: Rect2) -> void:
	draw_rect(r, Color(0.30, 0.52, 0.48, 0.6), false, 1.0)


func _skill_area() -> Rect2:
	return Rect2(40, 74, size.x - 360, size.y - 120)


## Древо «Ясень»: ветви растут из семени, толщина и листва зависят от вложенных очков
func _draw_skills() -> void:
	skill_rects.clear()
	if me.is_empty():
		return
	var sk: PackedByteArray = me[Defs.P_SK]
	var sp := int(me[Defs.P_SP])
	var ar := _skill_area()
	var mp := get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.018, 0.020, 0.94))
	_text(Vector2(40, 44), "ЯСЕНЬ", Color.WHITE, 28)
	_text(Vector2(150, 44), "древо скафандра", C_DIM, 15)
	_text(Vector2(ar.end.x - 150, 44), "очков: %d" % sp, C_ACC if sp > 0 else C_DIM, 20)
	var at := func(p: Vector2) -> Vector2:
		return Vector2(ar.position.x + p.x * ar.size.x, ar.end.y - p.y * ar.size.y)
	# земля и ствол
	var gy: float = at.call(Vector2(0, 0.078)).y
	draw_line(Vector2(ar.position.x, gy), Vector2(ar.end.x, gy), Color(0.16, 0.22, 0.18), 1.5)
	# ветви
	for i in Defs.SKILLS.size():
		var s: Dictionary = Defs.SKILLS[i]
		if s.req == "":
			continue
		var pi := Defs.skill_index(s.req)
		var a: Vector2 = at.call(Defs.SKILLS[pi].pos)
		var b: Vector2 = at.call(s.pos)
		var c: Color = Defs.skill_col(s)
		var grown: bool = sk[i] > 0
		var fill: float = float(sk[i]) / float(s.max)
		var col := Color(0.42, 0.34, 0.25).lerp(c, 0.22) if grown else (Color(0.26, 0.24, 0.21) if sk[pi] > 0 else Color(0.13, 0.14, 0.14))
		var w0 := 7.0 if s.req == "core" else 5.0
		var w1 := 2.5 + (2.5 * fill if grown else 0.0)
		var side := (b - a).orthogonal().normalized() * (12.0 if i % 2 == 0 else -12.0)
		var prev := a
		for k in range(1, 15):
			var u := k / 14.0
			var q := a.lerp(b, u) + side * sin(u * PI) + Vector2(sin(t * 0.8 + i) * 1.5 * u, 0)
			draw_line(prev, q, col, lerpf(w0, w1, u) * (1.0 if grown else 0.55), true)
			if grown and k % 3 == 0:
				# листья: чем больше очков, тем гуще
				var n := 1 + int(fill * 3.0)
				for m in n:
					var h := Defs.hash2(i * 31 + k, m * 7)
					var lp := q + Vector2(((h & 31) - 15) * 0.9, (((h >> 5) & 31) - 15) * 0.9 + sin(t * 1.4 + h % 7) * 1.5)
					_ch_at(lp, ["♣", "♠", "'", "*"][h % 4], Color(c.r, c.g, c.b, 0.40 + 0.35 * fill), 9 + h % 4)
			prev = q
	# узлы
	hover_skill = -1
	for i in Defs.SKILLS.size():
		var s: Dictionary = Defs.SKILLS[i]
		var pos: Vector2 = at.call(s.pos)
		var c: Color = Defs.skill_col(s)
		var rank: int = sk[i]
		var open: bool = Defs.skill_lack(s, func(id): return sk[Defs.skill_index(id)]) == "" and int(s.get("pl", 0)) <= int(cp.get("pl", 0))
		var can: bool = open and sp > 0 and rank < s.max
		var far: bool = int(s.get("pl", 0)) > int(cp.get("pl", 0))
		var r := 11.0 if far else 17.0
		var r2 := Rect2(pos - Vector2(23, 23), Vector2(46, 46))
		var hov := r2.has_point(mp)
		if hov:
			hover_skill = i
			r += 2.5
		if can:
			draw_circle(pos, r + 6.0 + 1.5 * sin(t * 4.0 + i), Color(C_ACC.r, C_ACC.g, C_ACC.b, 0.13))
		draw_circle(pos, r, Color(c.r * 0.26, c.g * 0.26, c.b * 0.26) if rank > 0 else Color(0.03, 0.05, 0.055))
		_ring(pos, r, float(rank) / float(s.max), c, 3.0)
		if can or hov:
			draw_arc(pos, r + 3.5, 0, TAU, 32, C_ACC if can else C_DIM, 1.5)
		var bg := Color(c.r * 0.26, c.g * 0.26, c.b * 0.26) if rank > 0 else Color(0.03, 0.05, 0.055)
		SkillIcons.draw(self, s.id, pos, r * 0.62, Color.WHITE if rank > 0 else (c if open else Color(0.36, 0.42, 0.42)), bg)
		# под значком одно слово, сколько вложено — видно по кольцу
		if not far:
			_text_c(pos.x, pos.y + r + 14, s.tag, Color.WHITE if rank > 0 else (C_TXT if open else Color(0.45, 0.52, 0.51)), 11)
		skill_rects.append([r2, s.id])
	_draw_skill_card(sk, sp)


func _draw_skill_card(sk: PackedByteArray, sp: int) -> void:
	var r := Rect2(size.x - 300, 74, 270, size.y - 120)
	if hover_skill < 0:
		_panel(r)
		var y := r.position.y + 34
		_text(Vector2(r.position.x + 18, y), "Ветви", Color.WHITE, 18)
		for b in 4:
			y += 40
			var have := 0
			var all := 0
			for i in Defs.SKILLS.size():
				if Defs.SKILLS[i].br == b and Defs.SKILLS[i].id != "core" and not Defs.SKILLS[i].has("pl"):
					have += sk[i]
					all += Defs.SKILLS[i].max
			_text(Vector2(r.position.x + 18, y), Defs.BRANCHES[b], Defs.BRANCH_COL[b], 15)
			_text(Vector2(r.end.x - 70, y), "%d/%d" % [have, all], C_DIM, 14)
			draw_rect(Rect2(r.position.x + 18, y + 6, 234, 4), Color(0.1, 0.15, 0.15))
			draw_rect(Rect2(r.position.x + 18, y + 6, 234.0 * have / all, 4), Defs.BRANCH_COL[b])
		_wrap(Vector2(r.position.x + 18, y + 60), ("Коснись узла, чтобы узнать о нём. Второе касание вложит очко. " if Settings.touch else "Наведи на узел, чтобы узнать о нём. Клик — вложить очко. ") + "Корни внизу — навыки планет: каждый откроется, когда долетишь до своей.", 234, C_DIM, 13)
		_text(Vector2(r.position.x + 18, r.end.y - 18), "" if Settings.touch else "K — закрыть", C_DIM, 13)
		return
	var s: Dictionary = Defs.SKILLS[hover_skill]
	var c: Color = Defs.skill_col(s)
	var rank: int = sk[hover_skill]
	var there: bool = int(s.get("pl", 0)) <= int(cp.get("pl", 0))
	var lack := Defs.skill_lack(s, func(id): return sk[Defs.skill_index(id)])
	var open: bool = lack == "" and there
	_panel(r, c)
	var x := r.position.x + 18
	SkillIcons.draw(self, s.id, Vector2(r.end.x - 38, r.position.y + 40), 24.0, c, Color(0.01, 0.03, 0.033))
	_text(Vector2(x, r.position.y + 38), s.name, Color.WHITE, 19)
	_text(Vector2(x, r.position.y + 60), "%s · %s" % ["корень: " + Defs.PLANETS[s.pl].name if s.has("pl") else Defs.BRANCHES[s.br], s.tag], c, 12)
	for i in int(s.max):
		draw_rect(Rect2(x + i * (234.0 / s.max), r.position.y + 74, 234.0 / s.max - 3, 8), c if i < rank else Color(0.12, 0.17, 0.17))
	var y := _wrap(Vector2(x, r.position.y + 112), s.desc + (" за уровень" if s.max > 1 else ""), 234, C_TXT, 15)
	y = _wrap(Vector2(x, y + 14), "«" + s.lore + "»", 234, Color(0.68, 0.76, 0.66), 13)
	var tip := "Коснись ещё раз — вложить очко" if Settings.touch else "Клик — вложить очко"
	var tc := C_ACC
	if rank >= s.max:
		tip = "Выращено полностью"
		tc = c
	elif not there:
		tip = "Откроется, когда долетишь: " + Defs.PLANETS[s.pl].name
		tc = c
	elif not open:
		tip = "Сначала: " + Defs.SKILLS[Defs.skill_index(lack)].name
		tc = Color(1.0, 0.55, 0.45)
	elif sp <= 0:
		tip = "Нет свободных очков"
		tc = C_DIM
	_wrap(Vector2(x, r.end.y - 34), tip, 234, tc, 14)


## Текст с переносом; возвращает y следующей строки
func _wrap(p: Vector2, tx: String, w: float, col: Color, fs: int) -> float:
	var line := ""
	for word in tx.split(" "):
		var next: String = word if line == "" else line + " " + word
		if font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and line != "":
			_text(p, line, col, fs)
			p.y += fs + 6
			line = word
		else:
			line = next
	_text(p, line, col, fs)
	return p.y + fs + 6


func skill_at(pos: Vector2) -> String:
	for sr in skill_rects:
		if sr[0].has_point(pos):
			return sr[1]
	return ""


## Приём с этой клавишей уже есть у игрока? Закрытые нигде не показываем, пока не откроются
func _has_act(key: String, sk: PackedByteArray) -> bool:
	var lock := {"Q": "shield", "C": "drone", "G": "camp"}
	return not lock.has(key) or Defs.unlocked(lock[key], sk, int(game.cfg.get("planet", 0)))


func _draw_help() -> void:
	var sk: PackedByteArray = me[Defs.P_SK] if not me.is_empty() else PackedByteArray()
	var list := HELP.filter(func(a): return _has_act(a[0], sk))
	var w := 790.0
	var r := Rect2((size.x - w) * 0.5, size.y * 0.5 + 20, w, 214)
	_panel(r, C_ACC)
	for i in list.size():
		var p := r.position + Vector2(18 + (i / 8) * 248, 26 + (i % 8) * 21)
		_text(p, key_name(list[i][0]), C_ACC, 13)
		_text(p + Vector2(92, 0), list[i][1], C_TXT, 13)
	_text_c(size.x * 0.5, r.end.y - 14, "Днём ищи бункеры: оружие, еда, кислород. Ночью приходит рейд.", C_DIM, 13)


func _draw_pause() -> void:
	_dim()
	var cx := size.x * 0.5
	var y := size.y * 0.5 - 120
	_text_c(cx, y, "ПАУЗА" if Net.is_solo else "МЕНЮ", Color.WHITE, 30)
	if not Net.is_solo:
		_text_c(cx, y + 26, "Игра не останавливается: ты не один", C_DIM, 14)
	_btn(Rect2(cx - 160, y + 50, 320, 44), "Продолжить", "resume", true)
	if not Settings.touch:
		_btn(Rect2(cx - 160, y + 104, 320, 44), "Управление", "help")
	_btn(Rect2(cx - 160, y + 158, 320, 44), "Настройки", "set")
	_btn(Rect2(cx - 160, y + 212, 320, 44), "Выйти в главное меню", "quit")


func _draw_over(s: Dictionary) -> void:
	_dim(0.72)
	var cx := size.x * 0.5
	var y := size.y * 0.5 - 170
	var home: bool = int(s.tm[6]) == -1
	var won: bool = game.cfg.mode == "pvp" and int(s.tm[6]) != 0
	if home:
		_text_c(cx, y + 34, "Миазма позади. Впереди голубая точка: ты летишь домой.", C_TXT, 18)
	_text_c(cx, y, "ДОМОЙ!" if home else "ПОБЕДА" if won and int(s.tm[6]) == game.my_id else "ИГРА ОКОНЧЕНА", C_ACC if won or home else Color(1.0, 0.36, 0.30), 40)
	if won:
		_text_c(cx, y + 34, "Последний выживший: %s" % game.names.get(int(s.tm[6]), "?"), C_TXT, 18)
	var my_k := int(me[Defs.P_KILLS]) if not me.is_empty() else 0
	var lv := int(me[Defs.P_LVL]) if not me.is_empty() else 1
	var cards := [["НОЧЕЙ", str(int(s.tm[3]))], ["ТВОИ УБИЙСТВА", str(my_k)], ["ВСЕГО УБИТО", str(int(s.tm[8]))], ["УРОВЕНЬ", str(lv)]]
	for i in 4:
		var r := Rect2(cx - 340 + i * 172, y + 60, 164, 96)
		_panel(r, C_ACC if i == 0 else Color(0.30, 0.52, 0.48, 0.7))
		_text_c(r.get_center().x, r.position.y + 54, cards[i][1], Color.WHITE, 36)
		_text_c(r.get_center().x, r.position.y + 80, cards[i][0], C_DIM, 12)
	var unl: Array = game.new_helmets
	if not unl.is_empty():
		_text_c(cx, y + 190, "Открыто: " + ", ".join(unl), Color(0.5, 1.0, 0.9), 18)
	if multiplayer.is_server():
		_btn(Rect2(cx - 160, y + 215, 320, 48), "В меню" if Net.is_solo else "Вернуться в комнату", "lobby", true)
	else:
		_text_c(cx, y + 235, "Ждём, пока хост вернёт всех в комнату", C_DIM, 15)
		_btn(Rect2(cx - 160, y + 255, 320, 44), "Выйти", "quit")


func _dim(a := 0.68) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.015, 0.018, a))


## Подводную базу на карте показываем, только когда её координаты известны
func sea_seen(i: int) -> bool:
	return i != Quest.SEA or game.cfg.mode != "coop" or int(cp.get("q", {}).get("s", 0)) >= 2


## Полосы заданий под часами: прогрев вышки, бур и давление, время до взрыва сердца, вентиль
func _draw_quest_bars() -> float:
	var q: Dictionary = cp.get("q", {})
	var cx := size.x * 0.5
	var rows: Array = []
	var wk: PackedFloat32Array = q.get("wk", PackedFloat32Array())
	for i in range(0, wk.size(), 2):
		if int(wk[i]) == game.my_id:
			rows.append(["Вентиль", wk[i + 1], Color(0.45, 0.90, 1.0)])
	if zone == 0:
		var ob: PackedFloat32Array = q.get("ob", PackedFloat32Array())
		for i in range(0, ob.size(), 4):
			var d := Vector2(ob[i + 1], ob[i + 2]).distance_to(v.cam)
			if int(ob[i]) == Quest.O_CHARGE and d < 40.0:
				rows.append(["Передатчик" if d < 11.0 else "Вернись к вышке!", ob[i + 3], Color(0.45, 1.0, 0.65) if d < 11.0 else Color(1.0, 0.40, 0.30)])
			elif int(ob[i]) == Quest.O_SPROUT:
				rows.append(["Росток", ob[i + 3], Color(0.80, 0.55, 1.0) if ob[i + 3] > 0.35 else Color(1.0, 0.40, 0.30)])
		if q.has("pr"):
			rows.append(["Бур", q.pr[0], C_ACC])
			var hot: float = q.pr[1]
			rows.append(["ДАВЛЕНИЕ" if hot > 0.7 else "Давление", hot, Color(1.0, 0.25, 0.15) if hot > 0.7 and int(t * 6.0) % 2 == 0 else Color(1.0, 0.75, 0.30).lerp(Color(1.0, 0.35, 0.2), hot)])
		if q.has("left"):
			rows.append(["Взрыв через %d" % ceili(q.left[0]), q.left[0] / q.left[1], Color(1.0, 0.45, 0.20)])
	var y := 84.0
	for r in rows:
		_text_c(cx, y + 6, r[0], Color.WHITE, 15)
		draw_rect(Rect2(cx - 131, y + 12, 262, 10), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(cx - 130, y + 13, 260.0 * clampf(r[1], 0.0, 1.0), 8), r[2])
		y += 38.0
	return maxf(0.0, y - 100.0) if not rows.is_empty() else 0.0


## Спуск сквозь воду: лучи с поверхности, рыбы, водоросли у дна
func _shaft_sea(c: Vector2, depth: float) -> void:
	var k := depth / SHAFT_H
	for i in 24:
		var yk := clampf(k + (i / 24.0 - 0.62) * 0.30, 0.0, 1.0)
		var col := Color(0.10, 0.42, 0.50).lerp(Color(0.01, 0.05, 0.12), sqrt(yk))
		draw_rect(Rect2(0, size.y * i / 24.0, size.x, size.y / 24.0 + 1.0), col)
	var top := c.y - depth
	for i in 7:
		var x := size.x * (i + 0.5) / 7.0 + sin(t * 0.4 + i * 2.0) * 60.0
		var a := (1.0 - k) * 0.10
		draw_polygon(PackedVector2Array([Vector2(x - 20, minf(0.0, top)), Vector2(x + 40, minf(0.0, top)), Vector2(x + 190, size.y), Vector2(x + 20, size.y)]), PackedColorArray([Color(0.7, 1, 1, a), Color(0.7, 1, 1, a), Color(0.7, 1, 1, 0), Color(0.7, 1, 1, 0)]))
	if top > 0.0:
		draw_rect(Rect2(0, 0, size.x, top), Color(0.03, 0.05, 0.11) if int(game.snap.tm[1]) == 1 else Color(0.20, 0.34, 0.36))
		for x in range(0, int(size.x), 22):
			draw_char(font, Vector2(x, top + 6 + sin(t * 2.0 + x * 0.03) * 5.0), "~", 26, Color(0.75, 0.95, 1.0))
	# рыбы плывут стайками, ниже — те, что светятся
	for i in 46:
		var h := Defs.hash2(i, 91)
		var fy := 160.0 + float(h % 2300)
		var y := c.y + fy - depth + sin(t * 1.3 + i) * 9.0
		if y < maxf(-30.0, top + 24.0) or y > size.y + 30.0:
			continue
		var right := (h >> 12) & 1 == 1
		var sp := 26.0 + float((h >> 14) % 60)
		var x := fposmod(float((h >> 4) % 2000) + t * sp * (1.0 if right else -1.0), size.x + 160.0) - 80.0
		var deep := fy > 1400.0
		var col: Color = Color(0.35, 1.0, 0.85) if deep else [Color(1.0, 0.62, 0.30), Color(0.85, 0.92, 0.95), Color(1.0, 0.85, 0.40)][h % 3]
		if deep:
			draw_circle(Vector2(x + 14, y - 6), 26.0, Color(0.2, 0.9, 0.8, 0.10))
		draw_string(font, Vector2(x, y), ("><(((o>" if h % 3 == 0 else "><>") if right else ("<o)))><" if h % 3 == 0 else "<><"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16 + h % 9, col)
	# пузыри
	for i in 40:
		var h := Defs.hash2(i, 17)
		var y := size.y - fposmod(t * (50.0 + h % 60) + (h >> 6) % 1500 + depth * 0.3, size.y + 40.0)
		if y > top + 10.0:
			draw_arc(Vector2((h >> 3) % int(maxf(1.0, size.x)) + sin(t * 2.0 + i) * 6.0, y), 2.0 + h % 5, 0, TAU, 10, Color(0.75, 0.95, 1.0, 0.5), 1.5)
	var by := c.y + SHAFT_H - 60.0 - depth
	if by < size.y:
		draw_rect(Rect2(0, by, size.x, size.y), Color(0.16, 0.17, 0.15))
		for i in int(size.x / 34.0):
			var h := Defs.hash2(i, 5)
			for j in 3 + h % 5:
				draw_char(font, Vector2(i * 34.0 + sin(t * 1.4 + j * 0.6 + i) * (2.0 + j * 2.0), by + 6 - j * 15.0), "(" if (i + j) % 2 else ")", 20, Color(0.10, 0.42, 0.28))
