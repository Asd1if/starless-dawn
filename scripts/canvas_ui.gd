class_name CanvasUI
extends Control
## Общие примитивы рисования текста и панелей.

const HUD_FS := 14
const C_ACC := Color(1.0, 0.80, 0.36)
const C_TXT := Color(0.86, 0.92, 0.90)
const C_DIM := Color(0.52, 0.62, 0.60)
var ui_buttons: Array = []   # [Rect2, id] — кликабельные кнопки оверлеев
var game
var font: Font
var gw := {}


func _gw(c: String, sz: int) -> float:
	var key := c + str(sz)
	var w = gw.get(key)
	if w == null:
		w = font.get_char_size(c.unicode_at(0), sz).x
		gw[key] = w
	return w


## Символ, центрированный в экранной точке
func _ch_at(sp: Vector2, c: String, col: Color, sz: int, outline := false) -> void:
	var a := font.get_ascent(sz)
	var d := font.get_descent(sz)
	var p := Vector2(sp.x - _gw(c, sz) * 0.5, sp.y - (a + d) * 0.5 + a)
	if outline:
		draw_char_outline(font, p, c, sz, maxi(3, sz / 4), Color(0, 0, 0, 0.8))
	draw_char(font, p, c, sz, col)


func _text(pos: Vector2, s: String, col: Color, sz := HUD_FS, outline := true) -> void:
	if outline:
		draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.9))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text_c(center_x: float, y: float, s: String, col: Color, sz := HUD_FS) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_text(Vector2(center_x - w * 0.5, y), s, col, sz)


func _lit(c: Color, l: Color) -> Color:
	return Color(c.r * l.r, c.g * l.g, c.b * l.b, c.a)


func _panel(r: Rect2, accent := Color(0.30, 0.52, 0.48, 0.55)) -> void:
	draw_rect(r, Color(0.005, 0.025, 0.028, 0.80))
	draw_rect(r, Color(accent.r, accent.g, accent.b, 0.35), false, 1.0)
	# акцентные уголки
	var k := 9.0
	for q in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
		draw_line(q[0], q[0] + Vector2(k * q[1], 0), accent, 2.0)
		draw_line(q[0], q[0] + Vector2(0, k * q[2]), accent, 2.0)


## Полоска из сегментов с подписью
func _meter(p: Vector2, w: float, label: String, value: String, frac: float, col: Color) -> void:
	_text(p + Vector2(0, 11), label, C_DIM, 12)
	var x := p.x + 34.0
	var bw := w - 34.0 - 62.0
	var n := 24
	var sw := bw / n
	for i in n:
		var on := float(i) + 0.5 <= frac * n
		var c := col if on else Color(0.12, 0.17, 0.17, 0.9)
		draw_rect(Rect2(x + i * sw, p.y + 1, sw - 2.0, 11), c)
	_text(Vector2(x + bw + 8, p.y + 12), value, C_TXT, 13)


func _btn(r: Rect2, tx: String, id: String, main := false) -> void:
	var hov := r.has_point(get_local_mouse_position())
	draw_rect(r, (Color(0.75, 0.52, 0.12) if hov else Color(0.50, 0.35, 0.08)) if main else (Color(0.13, 0.22, 0.20) if hov else Color(0.04, 0.09, 0.09)))
	draw_rect(Rect2(r.position, Vector2(6 if hov else 3, r.size.y)), C_ACC)
	_text_c(r.get_center().x, r.get_center().y + 6, tx, Color.WHITE if hov else C_TXT, 17)
	ui_buttons.append([r, id])


func button_at(pos: Vector2) -> String:
	for b in ui_buttons:
		if b[0].has_point(pos):
			return b[1]
	return ""


func _bullet_col(kind: int) -> Color:
	match kind:
		0: return Color(0.5, 0.95, 1.0)
		1: return Color(1.0, 0.92, 0.4)
		2: return Color(1.0, 0.75, 0.45)
		3: return Color(1.0, 0.5, 0.1)
		4: return Color(0.55, 1.0, 0.3)
		5: return Color(0.6, 1.0, 0.6)
		6: return Color(0.8, 0.5, 1.0)
		7: return Color(1.0, 0.3, 0.75)
		8: return Color(0.70, 0.95, 1.0)
		9: return Color(0.75, 1.0, 0.35)
		10: return Color(0.60, 0.92, 1.0)
		11: return Color(1.0, 0.62, 0.35)
		12: return Color(0.45, 1.0, 0.75)
		13: return Color(1.0, 0.45, 0.12)
		14: return Color(0.80, 1.0, 0.40)
	return Color.WHITE
