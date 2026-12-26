class_name Art
extends RefCounted
## Все спрайты игры генерируются кодом при запуске (15 арт-пикселей на тайл).

const TREES := 5

static var tree: Array = []
static var pine: Array = []
static var autumn: Array = []
static var red_bush: Array = []
static var bush: Array = []
static var boulder: Array = []
static var drone: Texture2D
static var glow: Texture2D
static var puff: Texture2D
static var crystal: Array = []
static var shadow: Texture2D

static var _built := -1


## Набор растительности зависит от планеты
static func build(planet := 0) -> void:
	if _built == planet:
		return
	_built = planet
	for l in [tree, pine, autumn, red_bush, bush, crystal, boulder]:
		l.clear()
	for i in TREES:
		var bc := Color(0.42, 0.46, 0.47)
		match planet:
			0:
				tree.append(_tree(100 + i, false) if i % 5 != 4 else _birch(100 + i))
				autumn.append(_tree(150 + i, true))
				pine.append(_pine(200 + i, 0))
			1:
				tree.append(_bare(100 + i, Color(0.36, 0.34, 0.34), true) if i % 5 < 3 else _spire(100 + i, Color(0.62, 0.86, 1.0)))
				autumn.append(_bare(150 + i, Color(0.30, 0.30, 0.33), true))
				pine.append(_pine(200 + i, 1))
				bc = Color(0.62, 0.70, 0.78)
			2:
				tree.append(_bare(100 + i, Color(0.17, 0.12, 0.11), false))
				autumn.append(_bare(150 + i, Color(0.22, 0.13, 0.10), false))
				pine.append(_bare(200 + i, Color(0.14, 0.11, 0.11), false))
				bc = Color(0.34, 0.24, 0.22)
			3:
				tree.append(_shroom(100 + i, 1.0))
				autumn.append(_shroom(150 + i, 0.85))
				pine.append(_shroom(200 + i, 1.25))
				bc = Color(0.44, 0.38, 0.52)
			4:
				tree.append(_spire(100 + i, Color(0.42, 0.62, 0.95)))
				autumn.append(_spire(150 + i, Color(0.70, 0.52, 0.98)))
				pine.append(_bare(200 + i, Color(0.24, 0.24, 0.34), false, Color(0.55, 0.95, 1.0)))
				bc = Color(0.30, 0.36, 0.52)
			5:
				tree.append(_coral(100 + i, [Color(0.95, 0.42, 0.40), Color(0.98, 0.66, 0.34), Color(0.80, 0.36, 0.72)][i % 3]))
				autumn.append(_kelp(150 + i, Color(0.62, 0.70, 0.22)))
				pine.append(_kelp(200 + i, Color(0.12, 0.62, 0.52)))
				bc = Color(0.36, 0.50, 0.50)
			6:
				tree.append(_stalk(100 + i))
				autumn.append(_bare(150 + i, Color(0.62, 0.16, 0.20), false, Color(1.0, 0.75, 0.35)))
				pine.append(_ribs(200 + i))
				bc = Color(0.80, 0.72, 0.60)
		red_bush.append(_blob(350 + i, 19, 15, [[9, 8, 7, 5], [5, 9, 4, 4], [13, 9, 4, 4]], _bush_col(planet, true).lerp(_bush_col(planet, true) * 1.25, i * 0.2), 0.75, []))
		bush.append(_blob(300 + i, 17, 13, [[8, 7, 7, 5], [5, 8, 4, 4], [12, 8, 4, 4]], _bush_col(planet, false), 0.75, []))
		crystal.append(_crystal(500 + i))
		boulder.append(_blob(400 + i, 15, 12, [[7, 6, 6, 5], [10, 8, 4, 3]], bc, 0.3, []))
	drone = _strings(["GG...GG", ".DDDDD.", "..DVD..", "...D..."], {"G": Color(0.7, 0.75, 0.85), "D": Color(0.50, 0.40, 0.70), "V": Color(0.9, 0.6, 1.0)})
	var si := Image.create_empty(32, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		for x in 32:
			var q := pow((x - 15.5) / 16.0, 2) + pow((y - 5.5) / 6.0, 2)
			si.set_pixel(x, y, Color(0, 0, 0, clampf((1.0 - q) * 0.9, 0.0, 0.6)))
	shadow = ImageTexture.create_from_image(si)
	var gi := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 20:
			var q := clampf(1.0 - Vector2(x - 9.5, y - 9.5).length() / 9.5, 0.0, 1.0)
			gi.set_pixel(x, y, Color(1, 1, 1, q * q))
	glow = ImageTexture.create_from_image(gi)
	# клуб дыма: плотный шар, светлее сверху слева
	var pi := Image.create_empty(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 28:
			var d := Vector2(x - 13.5, y - 13.5) / 13.0
			if d.length() < 1.0:
				var k := clampf(0.78 - d.x * 0.28 - d.y * 0.34, 0.35, 1.0)
				pi.set_pixel(x, y, Color(k, k, k, 0.95))
	puff = ImageTexture.create_from_image(pi)
	_pack()


## Складывает все спрайты в один атлас: одинаковая текстура рисуется одной пачкой
static func _pack() -> void:
	var sheet := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
	var pos := [Vector2i(1, 1), 0]
	var put := func(tex: Texture2D) -> AtlasTexture:
		var im := tex.get_image()
		var sz := im.get_size()
		if pos[0].x + sz.x + 1 > 1024:
			pos[0] = Vector2i(1, pos[0].y + pos[1] + 2)
			pos[1] = 0
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, sz), pos[0])
		var at := AtlasTexture.new()
		at.region = Rect2(pos[0], sz)
		pos[0].x += sz.x + 2
		pos[1] = maxi(pos[1], sz.y)
		return at
	var all: Array = []
	for list in [pine, tree, autumn, boulder, crystal, bush, red_bush]:
		for i in list.size():
			list[i] = put.call(list[i])
			all.append(list[i])
	drone = put.call(drone)
	shadow = put.call(shadow)
	glow = put.call(glow)
	puff = put.call(puff)
	all.append_array([drone, shadow, glow, puff])
	var tex := ImageTexture.create_from_image(sheet)
	for a in all:
		a.atlas = tex


static func _strings(rows: Array, pal: Dictionary) -> Texture2D:
	var w: int = rows[0].length()
	var img := Image.create_empty(w + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in w:
			var c: String = rows[y][x]
			if pal.has(c):
				img.set_pixel(x + 1, y + 1, pal[c])
	img.resize(int(img.get_width() * 1.6), int(img.get_height() * 1.6), Image.INTERPOLATE_NEAREST)
	_outline(img)
	return ImageTexture.create_from_image(img)


static func _outline(img: Image) -> void:
	var src: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.0:
					img.set_pixel(x, y, Color(0.01, 0.02, 0.03, 0.85))
					break


## Комок из эллипсов [cx, cy, rx, ry] с объёмом и шерстью; dots — отдельные пиксели [x, y, цвет]
static func _blob(sd: int, w: int, h: int, els: Array, col: Color, rough: float, dots: Array) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var k := 1.5
	w = int(w * k)
	h = int(h * k)
	var fur := FastNoiseLite.new()
	fur.seed = sd
	fur.frequency = 0.16
	var img := Image.create_empty(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var best := -1.0
			var shade := 0.0
			for e in els:
				var nx: float = (x / k - e[0]) / float(e[2] + 0.4)
				var ny: float = (y / k - e[1]) / float(e[3] + 0.4)
				var q := 1.0 - nx * nx - ny * ny
				if q > best:
					best = q
					shade = 0.62 - nx * 0.22 - ny * 0.38 + q * 0.25
			var r := rng.randf()
			if best > 0.0 and (best > 0.18 or r > rough * 0.6):
				var c := col * clampf(shade * (1.0 + (r - 0.5) * rough + fur.get_noise_2d(x, y) * 0.9), 0.12, 1.35)
				c.a = 1.0
				img.set_pixel(x + 1, y + 1, c)
	_outline(img)
	for d in dots:
		for dy in 2:
			for dx in 2:
				img.set_pixel(int(d[0] * k) + 1 + dx, int(d[1] * k) + 1 + dy, d[2])
	return ImageTexture.create_from_image(img)


static func _trunk(img: Image, cx: int, y0: int, y1: int, half: int, rng: RandomNumberGenerator) -> void:
	for y in range(y0, y1):
		var hw := half + (1 if y > y1 - 3 else 0)
		for x in range(cx - hw, cx + hw + 1):
			var k := 0.55 + 0.35 * float(cx + hw - x) / (hw * 2.0 + 1.0) + rng.randf() * 0.25
			var c := Color(0.34, 0.33, 0.31) * k
			c.a = 1.0
			img.set_pixel(x, y, c)


## Лиственное дерево: ствол + крона из светотеневых клочьев
static func _tree(sd: int, red: bool) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var w := 62
	var h := 74
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_trunk(img, w / 2, 36, h - 1, 4, rng)
	var clumps: Array = []
	for i in 22:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		clumps.append([31.0 + cos(a) * r * 20.0, 26.0 + sin(a) * r * 16.0, rng.randf_range(6.0, 10.5)])
	clumps.sort_custom(func(p, q): return p[1] < q[1])
	var hue := rng.randf()
	var col := Color(0.15, 0.42, 0.33).lerp(Color(0.27, 0.46, 0.22), hue)
	if red:
		col = Color(0.74, 0.17, 0.16).lerp(Color(0.92, 0.46, 0.13), hue)
	for c in clumps:
		_leaf_clump(img, c[0], c[1], c[2], col, rng)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Берёза с висячими ветвями: белый ствол, золотистая крона
static func _birch(sd: int) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(58, 82, false, Image.FORMAT_RGBA8)
	for y in range(18, 80):
		for x in range(-2, 3):
			_dot(img, 29 + x, y, Color(0.88, 0.88, 0.82) * (1.05 - 0.13 * (x + 2)) if not (y % 7 < 2 and x > -1) else Color(0.16, 0.16, 0.16))
	for i in 17:
		var c := Vector2(29 + rng.randf_range(-15, 15), 22 + rng.randf_range(-14, 12))
		_leaf_clump(img, c.x, c.y, rng.randf_range(5.0, 8.0), Color(0.52, 0.66, 0.22), rng)
	for i in 14:
		var x := 29 + rng.randi_range(-20, 20)
		for y in rng.randi_range(8, 20):
			_dot(img, x + int(sin(y * 0.4 + i)), 30 + y, Color(0.60, 0.74, 0.28) * (0.65 + rng.randf() * 0.5))
	_outline(img)
	return ImageTexture.create_from_image(img)


static func _leaf_clump(img: Image, cx: float, cy: float, r: float, col: Color, rng: RandomNumberGenerator) -> void:
	for y in range(int(cy - r), int(cy + r) + 1):
		for x in range(int(cx - r), int(cx + r) + 1):
			if x < 1 or y < 1 or x >= img.get_width() - 1 or y >= img.get_height() - 1:
				continue
			var nx := (x - cx) / r
			var ny := (y - cy) / (r * 0.85)
			var q := nx * nx + ny * ny
			if q > 1.0 or (q > 0.65 and rng.randf() < 0.45):
				continue
			var k := 0.62 - nx * 0.22 - ny * 0.42 + (rng.randf() - 0.5) * 0.5
			var c := col * clampf(k, 0.16, 1.35)
			if rng.randf() < 0.02:
				c = Color(0.75, 0.80, 0.45)
			c.a = 1.0
			img.set_pixel(x, y, c)


## Хвойное: ярусы провисающих лап
static func _pine(sd: int, snow: int) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var w := 48
	var h := 84
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_trunk(img, w / 2, 52, h - 1, 2, rng)
	var col := Color(0.12, 0.38, 0.36).lerp(Color(0.18, 0.42, 0.30), rng.randf())
	var tiers := 7
	for k in tiers:
		var ty := 3 + k * 9
		var half := 4.0 + k * 2.6 + rng.randf() * 1.5
		for x in range(-int(half), int(half) + 1):
			var ax := absf(x) / half
			var top := ty + int(ax * 8.0)
			var length := int((1.0 - ax * 0.6) * 12.0) + rng.randi_range(0, 3)
			for y in length:
				var py := top + y
				if py >= h - 3:
					break
				var v := (1.05 - y / 13.0) * (0.75 + rng.randf() * 0.5) * (1.1 if x < 0 else 0.8)
				var c := col * clampf(v, 0.18, 1.4)
				if snow == 1 and y < 3 + rng.randi_range(0, 1):
					c = Color(0.80, 0.88, 0.95) * (0.75 + rng.randf() * 0.3)
				c.a = 1.0
				img.set_pixel(w / 2 + x, py, c)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Друза светящихся кристаллов
static func _crystal(sd: int) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(34, 38, false, Image.FORMAT_RGBA8)
	var col := Color(0.25, 0.90, 1.0) if sd % 3 else Color(0.72, 0.45, 1.0)
	for k in 6:
		var bx := 17.0 + (k - 2.5) * 3.6
		var lean := (k - 2.5) * 0.16 + rng.randf_range(-0.05, 0.05)
		var hh := rng.randf_range(12.0, 30.0) * (1.0 - absf(k - 2.5) * 0.14)
		var w := rng.randf_range(2.2, 3.8)
		for y in int(hh):
			var f := y / hh
			var ww := w * (1.0 if f < 0.7 else (1.0 - f) / 0.3)
			for x in range(-int(ww), int(ww) + 1):
				var px := int(bx + lean * y) + x
				var py := 36 - y
				if px < 1 or px > 32 or py < 1:
					continue
				var c := col * (1.15 if x < 0 else 0.55) * (0.65 + f * 0.6)
				if x == -int(ww):
					c = col.lerp(Color.WHITE, 0.65)
				c.a = 1.0
				img.set_pixel(px, py, c)
	_outline(img)
	return ImageTexture.create_from_image(img)


static func _bush_col(planet: int, alt: bool) -> Color:
	match planet:
		1: return Color(0.55, 0.64, 0.72) if alt else Color(0.46, 0.56, 0.64)
		2: return Color(0.42, 0.18, 0.10) if alt else Color(0.24, 0.17, 0.15)
		3: return Color(0.62, 0.26, 0.60) if alt else Color(0.24, 0.46, 0.48)
		4: return Color(0.58, 0.50, 0.30) if alt else Color(0.30, 0.36, 0.60)
		5: return Color(0.92, 0.46, 0.52) if alt else Color(0.20, 0.66, 0.62)
		6: return Color(0.98, 0.62, 0.40) if alt else Color(0.72, 0.22, 0.26)
	return Color(0.72, 0.24, 0.15) if alt else Color(0.16, 0.40, 0.32)


static func _dot(img: Image, x: int, y: int, c: Color) -> void:
	if x > 0 and y > 0 and x < img.get_width() - 1 and y < img.get_height() - 1:
		c.a = 1.0
		img.set_pixel(x, y, c)


## Голое дерево: ветви делятся рекурсивно; snow — на них лежит снег, иначе тлеют концы
static func _bare(sd: int, col: Color, snow: bool, tip := Color(1.0, 0.50, 0.12)) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(62, 74, false, Image.FORMAT_RGBA8)
	var stack: Array = [[Vector2(31, 72), -PI / 2 + rng.randf_range(-0.1, 0.1), 24.0, 3.6, 0]]
	while not stack.is_empty():
		var b: Array = stack.pop_back()
		var p: Vector2 = b[0]
		var a: float = b[1]
		var n := int(b[2])
		for i in n:
			a += rng.randf_range(-0.10, 0.10)
			p += Vector2(cos(a), sin(a))
			var w: float = b[3] * (1.0 - 0.35 * i / n)
			for x in range(-int(w), int(w) + 1):
				var k := 1.25 - 0.55 * (x + w) / (2.0 * w + 0.1) + rng.randf() * 0.25
				_dot(img, int(p.x) + x, int(p.y), col * k)
			if snow and absf(cos(a)) > 0.30:
				for q in 2:
					_dot(img, int(p.x), int(p.y - w) - q, Color(0.82, 0.90, 0.96) * (0.8 + rng.randf() * 0.25))
		if b[4] < 4:
			for k in 2 + (1 if rng.randf() < 0.4 else 0):
				stack.append([p, a + rng.randf_range(0.3, 0.85) * (1.0 if k % 2 == 0 else -1.0), b[2] * rng.randf_range(0.55, 0.75), b[3] * 0.62, b[4] + 1])
		elif not snow and rng.randf() < 0.5:
			_dot(img, int(p.x), int(p.y), tip)
			_dot(img, int(p.x) + 1, int(p.y), tip * 0.8)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Стеклянная игла: песок, сплавленный молнией
static func _spire(sd: int, col: Color) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(62, 80, false, Image.FORMAT_RGBA8)
	for k in 5:
		var o: float = [0.0, -13.0, 12.0, -6.0, 7.0][k]
		var hh := [72.0, 40.0, 46.0, 26.0, 24.0][k] * rng.randf_range(0.85, 1.05) as float
		var w := rng.randf_range(4.0, 6.5) * (1.25 if k == 0 else 0.9)
		var lean := o * 0.010 + rng.randf_range(-0.06, 0.06)
		for y in int(hh):
			var f := y / hh
			var ww := w * pow(1.0 - f, 0.62) + 0.6
			for x in range(-int(ww), int(ww) + 1):
				var c := col * (0.95 if x < -ww * 0.2 else (0.55 if x < ww * 0.45 else 0.30)) * (0.45 + 0.75 * f)
				if (int(y + x * 0.6)) % 13 == 0:
					c = col.lerp(Color.WHITE, 0.45)
				if x == -int(ww):
					c = col.lerp(Color.WHITE, 0.65)
				_dot(img, int(31.0 + o + lean * y * 1.6) + x, 77 - y + (3 if k > 2 else 0), c)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Коралл: толстые ветви с округлыми концами
static func _coral(sd: int, col: Color) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(66, 74, false, Image.FORMAT_RGBA8)
	var stack: Array = [[Vector2(33, 71), -PI / 2, 15.0, 5.0, 0]]
	while not stack.is_empty():
		var b: Array = stack.pop_back()
		var p: Vector2 = b[0]
		var a: float = b[1]
		for i in int(b[2]):
			a += rng.randf_range(-0.07, 0.07)
			p += Vector2(cos(a), sin(a))
			var w: float = b[3]
			for y in range(-int(w * 0.6), int(w * 0.6) + 1):
				for x in range(-int(w), int(w) + 1):
					if x * x / (w * w) + y * y / (w * w * 0.4 + 0.1) <= 1.0:
						_dot(img, int(p.x) + x, int(p.y) + y, col * (1.15 - 0.6 * (x + w) / (2.0 * w) + (rng.randf() - 0.5) * 0.3))
		if b[4] < 3:
			for k in 2 + int(rng.randf() < 0.5):
				stack.append([p, clampf(a + rng.randf_range(0.35, 0.8) * (1.0 if k % 2 == 0 else -1.0), -2.8, -0.35), b[2] * 0.82, b[3] * 0.76, b[4] + 1])
		else:
			for y in range(-2, 3):
				for x in range(-2, 3):
					if x * x + y * y < 6:
						_dot(img, int(p.x) + x, int(p.y) + y, col.lerp(Color(1.0, 0.95, 0.80), 0.65))
	_outline(img)
	return ImageTexture.create_from_image(img)


## Водоросли: высокие ленты с пузырями
static func _kelp(sd: int, col: Color) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(56, 86, false, Image.FORMAT_RGBA8)
	for k in 6:
		var x0 := 28.0 + (k - 2.5) * 6.5
		var hh := rng.randf_range(48.0, 80.0)
		var ph := rng.randf() * TAU
		for y in int(hh):
			var f := y / hh
			var cx := x0 + sin(y * 0.13 + ph) * (2.0 + 4.0 * f)
			var w := 2.6 * (1.0 - f * 0.6) + (2.4 if int(y + k * 3) % 11 < 5 else 0.0)
			for x in range(-int(w), int(w) + 1):
				_dot(img, int(cx) + x, 83 - y, col * (1.25 - 0.55 * (x + w) / (2.0 * w + 0.1)) * (0.45 + 0.75 * f + rng.randf() * 0.12))
			if int(y + k * 5) % 23 == 0 and f > 0.3:
				_dot(img, int(cx) + 3, 83 - y, Color(0.75, 1.0, 0.90))
	_outline(img)
	return ImageTexture.create_from_image(img)


## Глазастый стебель: ножка из мышц, наверху зрачок
static func _stalk(sd: int) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(62, 80, false, Image.FORMAT_RGBA8)
	var lean := rng.randf_range(-7, 7)
	var meat := Color(0.80, 0.24, 0.26).lerp(Color(0.62, 0.18, 0.34), rng.randf())
	for y in range(24, 78):
		var f := (y - 24) / 54.0
		var w := 4.0 + 6.0 * f * f + sin(y * 0.7) * 0.8
		var cx := 31.0 + lean * (1.0 - f) * (1.0 - f)
		for x in range(-int(w), int(w) + 1):
			_dot(img, int(cx) + x, y, meat * (1.15 - 0.70 * (x + w) / (2.0 * w) + (0.18 if y % 6 < 2 else 0.0) + (rng.randf() - 0.5) * 0.15))
	var r := rng.randf_range(12.0, 15.0)
	var look := rng.randf_range(-3.5, 3.5)
	for y in range(-int(r), int(r) + 1):
		for x in range(-int(r), int(r) + 1):
			if x * x + y * y > r * r:
				continue
			var c := Color(0.98, 0.90, 0.80) * clampf(0.95 - x / r * 0.28 - y / r * 0.25, 0.35, 1.2)
			var q := Vector2(x - look, y - 1.0).length()
			if q < r * 0.24:
				c = Color(0.04, 0.01, 0.02)
			elif q < r * 0.52:
				c = Color(1.0, 0.66, 0.16) * (0.75 + 0.4 * rng.randf())
			elif y < -r * 0.52:
				c = meat * (0.9 + rng.randf() * 0.2)
			elif rng.randf() < 0.07:
				c = Color(0.85, 0.20, 0.20)
			_dot(img, int(31.0 + lean) + x, 19 + y, c)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Рёбра, торчащие из плоти
static func _ribs(sd: int) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(60, 82, false, Image.FORMAT_RGBA8)
	var bone := Color(0.93, 0.86, 0.72)
	for k in 6:
		var sg := -1.0 if k % 2 else 1.0
		var base := Vector2(30.0 + sg * (7.0 + (k / 2) * 6.5), 78.0 - (k / 2) * 3.0)
		var hh := rng.randf_range(46.0, 70.0) - (k / 2) * 8.0
		for i in int(hh):
			var f := i / hh
			var x := base.x + sg * sin(f * PI) * 7.0 - sg * f * f * (9.0 + (k / 2) * 5.0)
			var w := 2.9 * (1.0 - f) + 0.6
			for q in range(-int(w), int(w) + 1):
				var c := bone * (1.10 - 0.50 * (q + w) / (2.0 * w + 0.1)) * (0.60 + 0.45 * f)
				if f < 0.16:
					c = Color(0.70, 0.18, 0.20) * (0.7 + rng.randf() * 0.5)
				_dot(img, int(x) + q, int(base.y - i), c)
	_outline(img)
	return ImageTexture.create_from_image(img)


## Гигантский гриб со светящимися пятнами
static func _shroom(sd: int, k: float) -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var img := Image.create_empty(62, 78, false, Image.FORMAT_RGBA8)
	var cap: Color = [Color(0.62, 0.20, 0.55), Color(0.28, 0.36, 0.70), Color(0.78, 0.30, 0.34), Color(0.24, 0.55, 0.52)][rng.randi() % 4]
	var spots: Color = Color(0.55, 1.0, 0.80) if cap.r > cap.g else Color(1.0, 0.75, 0.95)
	var ry := 15.0 * minf(k, 1.05)
	var rx := 25.0 * minf(k, 1.1)
	var cy := 34.0 / maxf(1.0, k)
	var lean := rng.randf_range(-3, 3)
	for y in range(int(cy), 76):
		var f := (y - cy) / (76.0 - cy)
		var w := 4.0 + 3.5 * f * f
		var cx := 31.0 + lean * (1.0 - f)
		for x in range(-int(w), int(w) + 1):
			_dot(img, int(cx) + x, y, Color(0.66, 0.60, 0.70) * (0.95 - 0.5 * (x + w) / (2.0 * w) + rng.randf() * 0.15) * (0.55 + 0.45 * minf(1.0, f * 4.0)))
	# пластинки под шляпкой
	for x in range(-int(rx) + 2, int(rx) - 1):
		var h := sqrt(maxf(0.0, 1.0 - pow(x / rx, 2))) * 6.0
		for y in int(h):
			_dot(img, int(31 + lean) + x, int(cy) + y, spots * (0.32 if absi(x) % 3 == 0 else 0.17))
	for y in range(-int(ry * 1.5), 1):
		for x in range(-int(rx), int(rx) + 1):
			var nx := x / rx
			var ny := y / (ry * 1.5)
			var q := nx * nx + ny * ny
			if q <= 1.0:
				_dot(img, int(31 + lean) + x, int(cy) + y, cap * clampf(0.72 - nx * 0.35 - ny * 0.45 + (rng.randf() - 0.5) * 0.28, 0.2, 1.5))
	for i in 9:
		var sx := rng.randf_range(-0.8, 0.8)
		var sy := -rng.randf_range(0.1, 0.8) * sqrt(1.0 - sx * sx)
		var r := rng.randi_range(1, 3)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if x * x + y * y <= r * r:
					_dot(img, int(31 + lean + sx * rx) + x, int(cy + sy * ry * 1.5) + y, spots)
	_outline(img)
	return ImageTexture.create_from_image(img)
