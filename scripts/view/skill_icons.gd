class_name SkillIcons
extends RefCounted
## Рисованные значки навыков: каждый показывает, что делает навык. Координаты -1..1, r — размер.


static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color, back := Color(0.03, 0.05, 0.055)) -> void:
	var P := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * r
	var line := func(a: Array, w: float, k: Color):
		for i in a.size() / 2 - 1:
			ci.draw_line(P.call(a[i * 2], a[i * 2 + 1]), P.call(a[i * 2 + 2], a[i * 2 + 3]), k, maxf(1.0, w * r), true)
	var poly := func(a: Array, k: Color):
		var q := PackedVector2Array()
		for i in a.size() / 2:
			q.append(P.call(a[i * 2], a[i * 2 + 1]))
		ci.draw_colored_polygon(q, k)
	var dot := func(x: float, y: float, s: float, k: Color): ci.draw_circle(P.call(x, y), s * r, k)
	var arc := func(x: float, y: float, s: float, a0: float, a1: float, w: float, k: Color): ci.draw_arc(P.call(x, y), s * r, a0, a1, 24, k, maxf(1.0, w * r), true)
	var rect := func(x: float, y: float, w: float, h: float, k: Color): ci.draw_rect(Rect2(P.call(x, y), Vector2(w, h) * r), k)
	var bullet := func(x: float, y: float, s: float, k: Color):
		rect.call(x - 0.18 * s, y - 0.15 * s, 0.36 * s, 0.75 * s, k)
		dot.call(x, y - 0.15 * s, 0.18 * s, k)
		poly.call([x - 0.18 * s, y - 0.18 * s, x, y - 0.68 * s, x + 0.18 * s, y - 0.18 * s], k)
		rect.call(x - 0.24 * s, y + 0.48 * s, 0.48 * s, 0.14 * s, k)
	var heart := func(x: float, y: float, s: float, k: Color):
		dot.call(x - 0.27 * s, y - 0.18 * s, 0.31 * s, k)
		dot.call(x + 0.27 * s, y - 0.18 * s, 0.31 * s, k)
		poly.call([x - 0.55 * s, y - 0.05 * s, x + 0.55 * s, y - 0.05 * s, x, y + 0.62 * s], k)
	match id:
		"core":
			line.call([0, 0.75, 0, -0.1], 0.13, col)
			for m in [-1.0, 1.0]:
				poly.call([0, -0.05, m * 0.25, -0.50, m * 0.72, -0.58, m * 0.58, -0.15], col)
			line.call([-0.45, 0.75, 0.45, 0.75], 0.13, col)
		"dmg":
			bullet.call(0.0, 0.05, 1.25, col)
		"rof":
			for i in 3:
				bullet.call(-0.52 + i * 0.52, 0.05 + (1 - i) * 0.12, 0.95, col)
		"crit":
			arc.call(0, 0, 0.55, 0, TAU, 0.12, col)
			for d in [[0, -0.88, 0, -0.3], [0, 0.88, 0, 0.3], [-0.88, 0, -0.3, 0], [0.88, 0, 0.3, 0]]:
				line.call(d, 0.12, col)
			dot.call(0, 0, 0.13, col)
		"pierce":
			rect.call(-0.10, -0.78, 0.20, 0.55, col)
			rect.call(-0.10, 0.23, 0.20, 0.55, col)
			line.call([-0.85, 0, 0.45, 0], 0.15, col)
			poly.call([0.40, -0.30, 0.90, 0, 0.40, 0.30], col)
		"ammo":
			poly.call([-0.42, -0.35, 0.42, -0.35, 0.56, 0.80, -0.28, 0.80], col)
			for i in 3:
				line.call([-0.22 + i * 0.04, -0.05 + i * 0.26, 0.34 + i * 0.04, -0.05 + i * 0.26], 0.09, back)
			bullet.call(-0.02, -0.55, 0.55, col)
		"leech":
			poly.call([0, -0.85, 0.48, 0.10, -0.48, 0.10], col)
			dot.call(0, 0.26, 0.50, col)
			rect.call(-0.09, -0.02, 0.18, 0.56, back)
			rect.call(-0.28, 0.17, 0.56, 0.18, back)
		"boom":
			var q := []
			for i in 16:
				var a := TAU * i / 16.0 - 0.2
				var s := 0.90 if i % 2 == 0 else 0.45
				q.append_array([cos(a) * s, sin(a) * s])
			poly.call(q, col)
			dot.call(0, 0, 0.24, back)
		"hp":
			heart.call(0.0, 0.08, 1.35, col)
			rect.call(-0.09, -0.20, 0.18, 0.56, back)
			rect.call(-0.28, -0.01, 0.56, 0.18, back)
		"armor":
			poly.call([-0.65, -0.62, 0, -0.85, 0.65, -0.62, 0.60, 0.15, 0, 0.85, -0.60, 0.15], col)
			poly.call([0, -0.62, 0.45, -0.46, 0.41, 0.08, 0, 0.58], back)
		"food":
			dot.call(-0.24, 0.16, 0.46, col)
			dot.call(0.24, 0.16, 0.46, col)
			rect.call(-0.35, 0.20, 0.70, 0.42, col)
			line.call([0, -0.22, 0.08, -0.62], 0.12, col)
			poly.call([0.08, -0.48, 0.52, -0.82, 0.55, -0.45], col)
		"lungs":
			rect.call(-0.32, -0.35, 0.64, 1.15, col)
			dot.call(0, -0.35, 0.32, col)
			rect.call(-0.10, -0.88, 0.20, 0.30, col)
			line.call([-0.34, -0.80, 0.34, -0.80], 0.13, col)
			arc.call(-0.10, 0.20, 0.13, 0, TAU, 0.08, back)
			line.call([0.10, 0.18, 0.20, 0.18, 0.10, 0.36, 0.22, 0.36], 0.07, back)
		"regen":
			rect.call(-0.15, -0.45, 0.30, 0.90, col)
			rect.call(-0.45, -0.15, 0.90, 0.30, col)
			arc.call(0, 0, 0.76, -0.3, 2.2, 0.11, col)
			arc.call(0, 0, 0.76, PI - 0.3, PI + 2.2, 0.11, col)
			poly.call([0.52, -0.28, 0.96, -0.30, 0.74, 0.08], col)
			poly.call([-0.52, 0.28, -0.96, 0.30, -0.74, -0.08], col)
		"thermal":
			dot.call(-0.12, 0.52, 0.32, col)
			line.call([-0.12, 0.5, -0.12, -0.65], 0.34, col)
			dot.call(-0.12, -0.66, 0.17, col)
			line.call([-0.12, 0.5, -0.12, -0.20], 0.12, back)
			dot.call(-0.12, 0.52, 0.17, back)
			for i in 3:
				line.call([0.25, -0.60 + i * 0.32, 0.58, -0.60 + i * 0.32], 0.11, col)
		"wind":
			heart.call(0.0, 0.10, 1.40, col)
			line.call([-0.80, 0.05, -0.30, 0.05, -0.14, -0.28, 0.08, 0.36, 0.24, 0.05, 0.80, 0.05], 0.13, back)
		"bat":
			rect.call(-0.48, -0.58, 0.96, 1.38, col)
			rect.call(-0.20, -0.82, 0.40, 0.24, col)
			poly.call([0.14, -0.42, -0.30, 0.18, 0.00, 0.18, -0.10, 0.64, 0.32, 0.00, 0.02, 0.00], back)
		"build":
			line.call([-0.55, 0.75, 0.18, -0.15], 0.22, col)
			poly.call([-0.28, -0.62, 0.20, -0.85, 0.82, -0.10, 0.52, 0.18, 0.30, -0.12, 0.05, 0.05], col)
		"shield":
			arc.call(0, 0.45, 0.86, PI, TAU, 0.15, col)
			line.call([-0.92, 0.50, 0.92, 0.50], 0.13, col)
			dot.call(0, -0.06, 0.17, col)
			poly.call([-0.24, 0.42, -0.17, 0.10, 0.17, 0.10, 0.24, 0.42], col)
		"hive":
			dot.call(-0.12, -0.18, 0.40, col)
			line.call([0.0, -0.24, 0.90, -0.24], 0.20, col)
			line.call([-0.12, 0.05, -0.12, 0.35], 0.18, col)
			line.call([-0.62, 0.80, -0.12, 0.28, 0.38, 0.80], 0.15, col)
			dot.call(-0.16, -0.20, 0.13, back)
		"drone":
			line.call([-0.66, -0.36, 0.66, -0.36], 0.12, col)
			for m in [-0.62, 0.62]:
				line.call([m - 0.30, -0.56, m + 0.30, -0.56], 0.11, col)
				line.call([m, -0.56, m, -0.30], 0.10, col)
			poly.call([-0.38, -0.36, 0.38, -0.36, 0.30, 0.22, -0.30, 0.22], col)
			dot.call(0, -0.04, 0.15, back)
			line.call([0, 0.30, 0, 0.45], 0.10, col)
			line.call([0, 0.58, 0, 0.75], 0.10, col)
		"rocket":
			poly.call([0, -0.92, 0.30, -0.45, 0.30, 0.38, -0.30, 0.38, -0.30, -0.45], col)
			poly.call([0.30, 0.02, 0.62, 0.55, 0.30, 0.42], col)
			poly.call([-0.30, 0.02, -0.62, 0.55, -0.30, 0.42], col)
			dot.call(0, -0.25, 0.14, back)
			poly.call([-0.17, 0.48, 0.17, 0.48, 0, 0.95], col)
		"speed":
			poly.call([-0.18, -0.70, 0.22, -0.70, 0.26, 0.05, 0.86, 0.32, 0.86, 0.58, -0.22, 0.58], col)
			rect.call(-0.24, 0.64, 1.12, 0.14, col)
			for i in 3:
				line.call([-0.88 + i * 0.08, -0.40 + i * 0.36, -0.40 + i * 0.03, -0.40 + i * 0.36], 0.11, col)
		"dash":
			for i in 2:
				line.call([-0.50 + i * 0.52, -0.62, 0.10 + i * 0.52, 0.0, -0.50 + i * 0.52, 0.62], 0.20, col)
			line.call([-0.92, 0.0, -0.45, 0.0], 0.13, col)
		"magnet":
			arc.call(0, 0.10, 0.52, 0, PI, 0.32, col)
			for m in [-0.52, 0.52]:
				rect.call(m - 0.16, -0.36, 0.32, 0.48, col)
				rect.call(m - 0.16, -0.66, 0.32, 0.22, col)
			line.call([-0.14, -0.72, 0.0, -0.48, 0.14, -0.72], 0.09, col)
		"ram":
			dot.call(-0.30, 0.0, 0.42, col)
			dot.call(-0.17, -0.02, 0.21, back)
			for a in [-0.9, -0.3, 0.3, 0.9]:
				line.call([0.25 + cos(a) * 0.10, sin(a) * 0.35, 0.32 + cos(a) * 0.52, sin(a) * 0.95], 0.13, col)
			line.call([-0.95, -0.25, -0.78, -0.25], 0.10, col)
			line.call([-0.95, 0.25, -0.78, 0.25], 0.10, col)
		"luck":
			for i in 4:
				var a := PI / 4 + i * PI / 2
				dot.call(cos(a - 0.35) * 0.45, -0.14 + sin(a - 0.35) * 0.45, 0.25, col)
				dot.call(cos(a + 0.35) * 0.45, -0.14 + sin(a + 0.35) * 0.45, 0.25, col)
			dot.call(0, -0.14, 0.24, col)
			line.call([0.0, -0.05, 0.10, 0.45, 0.32, 0.85], 0.12, col)
		"scan":
			poly.call([-0.92, 0, -0.45, -0.42, 0, -0.55, 0.45, -0.42, 0.92, 0, 0.45, 0.42, 0, 0.55, -0.45, 0.42], col)
			dot.call(0, 0, 0.37, back)
			dot.call(0, 0, 0.20, col)
		"exec":
			dot.call(0, -0.18, 0.55, col)
			rect.call(-0.32, 0.15, 0.64, 0.45, col)
			for m in [-0.22, 0.22]:
				dot.call(m, -0.15, 0.15, back)
			for m in [-0.13, 0.13]:
				line.call([m, 0.32, m, 0.62], 0.08, back)
		"giant":
			poly.call([-0.62, 0.75, -0.50, -0.10, 0, -0.42, 0.50, -0.10, 0.62, 0.75], col)
			for m in [-1.0, 1.0]:
				poly.call([m * 0.50, -0.05, m * 0.85, -0.85, m * 0.12, -0.35], col)
				dot.call(m * 0.22, 0.12, 0.11, back)
			line.call([-0.25, 0.45, 0.25, 0.45], 0.10, back)
		"blast":
			dot.call(-0.12, 0.20, 0.55, col)
			line.call([0.22, -0.20, 0.42, -0.48, 0.62, -0.48], 0.13, col)
			for a in 5:
				line.call([0.74 + cos(a * 1.26) * 0.10, -0.50 + sin(a * 1.26) * 0.10, 0.74 + cos(a * 1.26) * 0.24, -0.50 + sin(a * 1.26) * 0.24], 0.08, col)
			arc.call(-0.12, 0.20, 0.34, PI, PI * 1.5, 0.09, back)
		"last":
			heart.call(0, 0, 1.45, col)
			line.call([0.05, -0.50, -0.14, -0.12, 0.14, 0.05, -0.04, 0.60], 0.13, back)
		"thorn":
			dot.call(0, 0, 0.36, col)
			for i in 8:
				var a := TAU * i / 8.0
				poly.call([cos(a - 0.35) * 0.36, sin(a - 0.35) * 0.36, cos(a) * 0.92, sin(a) * 0.92, cos(a + 0.35) * 0.36, sin(a + 0.35) * 0.36], col)
		"medic":
			line.call([-0.85, 0.72, -0.30, 0.30, 0.45, 0.30], 0.26, col)
			rect.call(-0.13, -0.85, 0.30, 0.86, col)
			rect.call(-0.41, -0.57, 0.86, 0.30, col)
		"still":
			dot.call(0, -0.30, 0.42, col)
			dot.call(-0.40, -0.10, 0.32, col)
			dot.call(0.40, -0.10, 0.32, col)
			line.call([0, 0, 0, 0.60], 0.26, col)
			line.call([-0.60, 0.72, 0.60, 0.72], 0.16, col)
		"zap":
			arc.call(0, 0.35, 0.80, PI, TAU, 0.13, col)
			poly.call([0.12, -0.18, -0.26, 0.38, 0.0, 0.38, -0.12, 0.85, 0.28, 0.22, 0.03, 0.22], col)
		"master":
			line.call([-0.62, 0.70, 0.22, -0.14], 0.24, col)
			poly.call([-0.10, -0.42, 0.22, -0.80, 0.85, -0.18, 0.50, 0.18], col)
		"robo":
			rect.call(-0.55, -0.35, 1.10, 0.85, col)
			line.call([0, -0.35, 0, -0.72], 0.10, col)
			dot.call(0, -0.76, 0.14, col)
			for m in [-0.25, 0.25]:
				dot.call(m, -0.02, 0.14, back)
			line.call([-0.25, 0.30, 0.25, 0.30], 0.09, back)
		"belt":
			for m in [-0.55, 0.0, 0.55]:
				poly.call([m - 0.20, 0.10, m - 0.20, -0.45, m, -0.85, m + 0.20, -0.45, m + 0.20, 0.10], col)
			rect.call(-0.88, 0.22, 1.76, 0.46, col)
			for m in [-0.55, 0.0, 0.55]:
				rect.call(m - 0.12, 0.33, 0.24, 0.24, back)
		"dodge":
			dot.call(0.30, -0.52, 0.24, col)
			line.call([0.28, -0.28, 0.12, 0.22, 0.42, 0.75], 0.20, col)
			line.call([0.12, 0.22, -0.20, 0.72], 0.18, col)
			for y in [-0.45, -0.05, 0.35]:
				line.call([-0.88, y, -0.38, y], 0.09, col)
		"trade":
			for q in [[-0.24, 0.24], [0.24, -0.20]]:
				dot.call(q[0], q[1], 0.52, back)
				dot.call(q[0], q[1], 0.46, col)
				arc.call(q[0], q[1], 0.30, 0, TAU, 0.08, back)
		"wise":
			poly.call([-0.85, -0.50, -0.06, -0.32, -0.06, 0.68, -0.85, 0.48], col)
			poly.call([0.85, -0.50, 0.06, -0.32, 0.06, 0.68, 0.85, 0.48], col)
			for y in [-0.10, 0.16]:
				line.call([-0.65, y - 0.06, -0.22, y + 0.03], 0.07, back)
				line.call([0.65, y - 0.06, 0.22, y + 0.03], 0.07, back)
		"forage":
			dot.call(0, 0.22, 0.52, col)
			line.call([0, -0.20, 0.06, -0.62], 0.12, col)
			poly.call([0.06, -0.45, 0.35, -0.85, 0.72, -0.72, 0.42, -0.38], col)
			arc.call(0, 0.22, 0.32, PI, PI * 1.5, 0.09, back)
		"free":
			line.call([-0.55, 0.85, -0.42, 0.20, 0.0, -0.30, 0.62, -0.62], 0.14, col)
			for q in [[-0.40, 0.15, -1.0], [0.0, -0.30, 1.0], [0.62, -0.62, 1.0]]:
				poly.call([q[0], q[1], q[0] + 0.34 * q[2], q[1] - 0.02, q[0] + 0.44 * q[2], q[1] + 0.36, q[0] + 0.10 * q[2], q[1] + 0.30], col)
		"frost", "icearm":
			for i in 3:
				var a := i * PI / 3 + PI / 6
				var u := Vector2.from_angle(a)
				line.call([-u.x * 0.85, -u.y * 0.85, u.x * 0.85, u.y * 0.85], 0.12, col)
				for m in [-1.0, 1.0]:
					var e: Vector2 = u * 0.55 * m
					for n in [-0.7, 0.7]:
						var f: Vector2 = e + u.rotated(n) * 0.28 * m
						line.call([e.x, e.y, f.x, f.y], 0.09, col)
			if id == "icearm":
				arc.call(0, 0, 0.92, 0, TAU, 0.10, col)
		"ember":
			poly.call([0.05, -0.92, 0.52, -0.10, 0.50, 0.45, 0.0, 0.85, -0.50, 0.45, -0.46, -0.05, -0.20, -0.30], col)
			poly.call([0.02, 0.0, 0.22, 0.38, 0.0, 0.66, -0.22, 0.38], back)
		"slag":
			poly.call([0, -0.85, 0.70, -0.55, 0.62, 0.25, 0, 0.85, -0.62, 0.25, -0.70, -0.55], col)
			line.call([-0.32, -0.25, 0.0, 0.05, -0.12, 0.42], 0.10, back)
			line.call([0.0, 0.05, 0.34, -0.18], 0.10, back)
		"mycel":
			for q in [[0, -0.45, 0.30], [-0.55, 0.40, 0.24], [0.55, 0.40, 0.24]]:
				dot.call(q[0], q[1], q[2], col)
			line.call([0, -0.45, -0.55, 0.40, 0.55, 0.40, 0, -0.45], 0.10, col)
		"spore":
			for q in [[-0.35, 0.10, 0.40], [0.32, 0.05, 0.44], [0.0, -0.28, 0.40]]:
				dot.call(q[0], q[1], q[2], col)
			for q in [[-0.60, 0.72], [-0.12, 0.70], [0.36, 0.74], [0.70, -0.60], [-0.62, -0.55]]:
				dot.call(q[0], q[1], 0.10, col)
		"nest":
			# две турели на одном валу
			line.call([-0.85, 0.72, 0.85, 0.72], 0.16, col)
			for m in [-0.42, 0.42]:
				dot.call(m, 0.10, 0.27, col)
				line.call([m, 0.30, m, 0.66], 0.16, col)
				line.call([m, 0.06, m + 0.36, -0.42], 0.15, col)
			rect.call(-0.09, -0.92, 0.18, 0.52, col)
			rect.call(-0.26, -0.75, 0.52, 0.18, col)
		"arc":
			for q in [[-0.70, -0.55], [0.05, -0.05], [0.72, 0.52]]:
				dot.call(q[0], q[1], 0.20, col)
			line.call([-0.70, -0.55, -0.20, -0.62, -0.30, -0.10, 0.05, -0.05, 0.50, -0.12, 0.36, 0.40, 0.72, 0.52], 0.12, col)
		"ground":
			poly.call([0.20, -0.95, -0.34, -0.10, -0.02, -0.10, -0.16, 0.42, 0.42, -0.36, 0.08, -0.36], col)
			for i in 3:
				line.call([-0.70 + i * 0.22, 0.48 + i * 0.20, 0.70 - i * 0.22, 0.48 + i * 0.20], 0.11, col)
		"press":
			dot.call(0, 0, 0.38, col)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4.0
				var d := Vector2(cos(a), sin(a))
				line.call([d.x * 0.98, d.y * 0.98, d.x * 0.56, d.y * 0.56], 0.13, col)
				var n := d.orthogonal() * 0.22
				poly.call([d.x * 0.46, d.y * 0.46, d.x * 0.76 + n.x, d.y * 0.76 + n.y, d.x * 0.76 - n.x, d.y * 0.76 - n.y], col)
		"tide":
			for i in 3:
				var y := -0.45 + i * 0.45
				line.call([-0.88, y, -0.52, y - 0.24, -0.12, y, 0.28, y - 0.24, 0.62, y, 0.90, y - 0.16], 0.14, col)
		"thirst":
			poly.call([0, -0.90, 0.48, 0.05, -0.48, 0.05], col)
			dot.call(0, 0.26, 0.50, col)
			for m in [-0.22, 0.10]:
				poly.call([m, 0.05, m + 0.16, 0.05, m + 0.08, 0.46], back)
		"scar":
			line.call([-0.70, 0.70, 0.70, -0.70], 0.17, col)
			for i in 4:
				var k := -0.45 + i * 0.30
				line.call([k - 0.20, -k - 0.20, k + 0.20, -k + 0.20], 0.10, col)
		_:
			dot.call(0, 0, 0.4, col)
