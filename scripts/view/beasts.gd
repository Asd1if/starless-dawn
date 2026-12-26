class_name Beasts
extends RefCounted
## Модели местных зверей и боссов (виды 22 и дальше) и планетные наросты на обычных монстрах.

# размер кадра, высота взгляда камеры, частота шага, покачивание — по порядку видов, начиная с 22
const CELL := [64, 72, 68, 72, 60, 84, 84, 92, 84, 88, 72, 84, 104, 176, 192, 176, 176, 160, 176, 144, 72, 88]
const LOOK := [0.50, 0.55, 0.50, 0.60, 0.65, 0.95, 0.85, 0.55, 0.70, 0.55, 0.65, 0.80, 0.85, 1.85, 1.50, 1.45, 1.80, 1.65, 1.45, 1.30, 0.75, 0.70]
const STEP := [10.0, 11.0, 7.0, 8.0, 17.0, 7.0, 6.0, 8.0, 7.0, 9.0, 22.0, 10.0, 5.0, 3.5, 4.5, 4.0, 4.0, 3.0, 3.5, 6.0, 2.0, 4.0]
const BOB := [0.05, 0.12, 0.04, 0.09, 0.12, 0.06, 0.04, 0.12, 0.05, 0.03, 0.14, 0.05, 0.05, 0.14, 0.12, 0.06, 0.12, 0.03, 0.07, 0.10, 0.02, 0.05]


static func _m(r: float, g: float, b: float, glow := 0.0, flesh := false) -> Material:
	return Rigs.mat(Color(r, g, b), glow, 0.85, 0.0, flesh)


## Пара ног с каждой стороны: xs — где они крепятся вдоль тела
static func _feet(root: Node3D, legs: Array, xs: Array, y: float, z: float, r: float, m: Material, foot: Material, swing := 0.6) -> void:
	for sd in [-1.0, 1.0]:
		for i in xs.size():
			var lp := Rigs.pivot(root, Vector3(xs[i], y, z * sd))
			Rigs.limb(lp, Vector3.ZERO, Vector3(-0.05, -y * 0.5, 0.05 * sd), r, m)
			Rigs.limb(lp, Vector3(-0.05, -y * 0.5, 0.05 * sd), Vector3(0.05, -y + r * 0.7, 0.05 * sd), r * 0.75, foot)
			legs.append([lp, (0.0 if i % 2 else PI) + (0.0 if sd > 0 else PI), swing, false])


## Паучьи ноги: колено вверх, лапа в сторону
static func _spider(root: Node3D, legs: Array, n: int, x0: float, dx: float, y: float, z: float, reach: float, r: float, m: Material, tip: Material) -> void:
	for i in n * 2:
		var sd := -1.0 if i % 2 else 1.0
		var lp := Rigs.pivot(root, Vector3(x0 - (i / 2) * dx, y, z * sd))
		Rigs.limb(lp, Vector3.ZERO, Vector3(0.05, y * 0.45, reach * 0.55 * sd), r, m)
		Rigs.limb(lp, Vector3(0.05, y * 0.45, reach * 0.55 * sd), Vector3(0.08, -y, reach * sd), r * 0.6, tip)
		legs.append([lp, i * 2.1, 0.32, true])


## Щупальца по кругу
static func _tent(root: Node3D, legs: Array, n: int, r0: float, y: float, reach: float, r: float, m: Material, tip: Material) -> void:
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		var lp := Rigs.pivot(root, d * r0 + Vector3(0, y, 0))
		Rigs.limb(lp, Vector3.ZERO, d * reach * 0.55 + Vector3(0, y * 0.25, 0), r, m)
		Rigs.limb(lp, d * reach * 0.55 + Vector3(0, y * 0.25, 0), d * reach + Vector3(0, -y * 0.92, 0), r * 0.62, m)
		Rigs.ball(lp, d * reach + Vector3(0, -y * 0.88, 0), r * 0.8, tip)
		legs.append([lp, i * 1.5, 0.22, true])


static func build(type: int, root: Node3D, body: Node3D, legs: Array, arms: Array) -> void:
	var dark := _m(0.10, 0.09, 0.12)
	var bone := _m(0.95, 0.89, 0.77, 0.1)
	match type:
		22:  # Шипострел: зелёный ёж, шипы веером вперёд
			var skin := _m(0.36, 0.52, 0.18, 0.05, true)
			var thorn := _m(0.92, 0.95, 0.45, 0.8)
			Rigs.ball(body, Vector3(0, 0.44, 0), 0.34, skin, Vector3(1.15, 0.95, 1.0))
			Rigs._spikes(body, Vector3(-0.06, 0.46, 0), 0.30, 30, 0.34, thorn, 71, 0.0)
			for z in [-0.12, 0.12]:
				Rigs._eye(body, Vector3(0.35, 0.52, z), 0.06, Color(1.0, 0.55, 0.3))
			Rigs.cyl(body, Vector3(0.42, 0.36, 0), 0.10, 0.20, dark, Vector3(0, 0, -PI / 2), 0.13)
			_feet(root, legs, [-0.16, 0.18], 0.26, 0.20, 0.07, skin, dark, 0.7)
		23:  # Снежный прыгун: белая лягушка-заяц
			var fur := _m(0.90, 0.95, 1.0, 0.12, true)
			var blue := _m(0.42, 0.62, 0.90, 0.1, true)
			var ice := _m(0.60, 0.92, 1.0, 1.0)
			Rigs.ball(body, Vector3(-0.08, 0.50, 0), 0.36, fur, Vector3(1.25, 0.95, 1.0))
			Rigs.ball(body, Vector3(0.30, 0.66, 0), 0.24, fur)
			Rigs.ball(body, Vector3(0.05, 0.34, 0), 0.28, blue, Vector3(1.2, 0.6, 1.0))
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(0.42, 0.80, 0.13 * z), 0.08, Color(0.3, 0.9, 1.0))
				Rigs.limb(body, Vector3(0.20, 0.84, 0.10 * z), Vector3(-0.18, 1.18, 0.20 * z), 0.07, blue)
				# задние лапы согнуты пружиной
				var lp := Rigs.pivot(root, Vector3(-0.28, 0.46, 0.30 * z))
				Rigs.limb(lp, Vector3.ZERO, Vector3(0.30, 0.06, 0.12 * z), 0.15, fur)
				Rigs.limb(lp, Vector3(0.30, 0.06, 0.12 * z), Vector3(-0.10, -0.36, 0.14 * z), 0.09, blue)
				Rigs.box(lp, Vector3(0.10, -0.42, 0.14 * z), Vector3(0.44, 0.07, 0.18), ice)
				legs.append([lp, 0.0, 0.35, false])
				var fp := Rigs.pivot(root, Vector3(0.28, 0.40, 0.20 * z))
				Rigs.limb(fp, Vector3.ZERO, Vector3(0.06, -0.34, 0.03 * z), 0.06, fur)
				legs.append([fp, PI, 0.45, false])
			Rigs._spikes(body, Vector3(-0.2, 0.62, 0), 0.30, 9, 0.24, ice, 72, 0.3)
		24:  # Огнеплюй: жаба с жерлом на спине
			var crust := _m(0.20, 0.15, 0.15)
			var lava := _m(1.0, 0.45, 0.10, 2.3)
			Rigs.ball(body, Vector3(0, 0.36, 0), 0.40, crust, Vector3(1.15, 0.80, 1.1))
			Rigs.ball(body, Vector3(0.10, 0.28, 0), 0.38, lava, Vector3(1.05, 0.50, 1.02))
			Rigs.cyl(body, Vector3(-0.12, 0.74, 0), 0.27, 0.34, crust, Vector3(0, 0, 0.2), 0.16)
			Rigs.ball(body, Vector3(-0.15, 0.92, 0), 0.14, lava)
			for i in 3:
				Rigs.ball(body, Vector3(-0.18 - i * 0.03, 1.06 + i * 0.12, 0.06 * (i - 1)), 0.07 - i * 0.015, _m(1.0, 0.8, 0.3, 2.6))
			for z in [-0.20, 0.20]:
				Rigs.ball(body, Vector3(0.28, 0.62, z), 0.12, crust)
				Rigs._eye(body, Vector3(0.36, 0.64, z), 0.08, Color(1.0, 0.85, 0.3))
			_feet(root, legs, [-0.22, 0.22], 0.24, 0.32, 0.10, crust, lava, 0.5)
		25:  # Пузырник: гроздь пузырей, внутри зреют мелкие
			var film := _m(0.80, 0.50, 0.95, 0.35)
			var seed_ := _m(0.62, 1.0, 0.55, 1.6)
			for q in [[0, 0.55, 0, 0.38], [-0.30, 0.42, 0.22, 0.25], [-0.28, 0.40, -0.24, 0.24], [0.24, 0.36, 0.26, 0.20], [0.22, 0.36, -0.26, 0.22], [-0.10, 0.94, 0.06, 0.24], [0.16, 0.86, -0.12, 0.17]]:
				Rigs.ball(body, Vector3(q[0], q[1], q[2]), q[3], film)
				Rigs.ball(body, Vector3(q[0] + q[3] * 0.62, q[1] + q[3] * 0.5, q[2] + q[3] * 0.40), q[3] * 0.36, seed_)
			for z in [-0.12, 0.12]:
				Rigs._eye(body, Vector3(0.36, 0.60, z), 0.07, Color(1.0, 1.0, 0.7))
			_feet(root, legs, [-0.12, 0.12], 0.20, 0.18, 0.08, film, dark, 0.8)
		26:  # Искровик: шар-молния в клетке из костей
			var arc := _m(0.60, 0.95, 1.0, 2.6)
			var shell := _m(0.16, 0.20, 0.34)
			Rigs.ball(body, Vector3(0, 0.66, 0), 0.20, arc)
			for i in 3:
				Rigs.ring(body, Vector3(0, 0.66, 0), 0.31, 0.035, shell, Vector3(i * 1.05, 0, i * 0.7))
			for i in 6:
				var a := TAU * i / 6.0
				Rigs.cyl(body, Vector3(cos(a) * 0.40, 0.66 + 0.10 * (i % 2), sin(a) * 0.40), 0.045, 0.28, arc if i % 2 else shell, Vector3(sin(a) * 1.4, 0, -cos(a) * 1.4), 0.0)
			for z in [-0.09, 0.09]:
				Rigs._eye(body, Vector3(0.30, 0.72, z), 0.055, Color(1, 1, 1))
			for i in 3:
				var lp := Rigs.pivot(root, Vector3(-0.10 + i * 0.10, 0.42, (i - 1) * 0.14))
				Rigs.limb(lp, Vector3.ZERO, Vector3(-0.06, -0.30, 0), 0.025, arc)
				legs.append([lp, i * 2.0, 0.8, false])
		27:  # Громовержец: шаман с катушкой вместо головы
			var robe := _m(0.24, 0.22, 0.46, 0.0, true)
			var brass := _m(0.92, 0.70, 0.30)
			var arc := _m(0.75, 0.80, 1.0, 2.6)
			Rigs.cyl(body, Vector3(0, 0.62, 0), 0.36, 1.0, robe, Vector3.ZERO, 0.17)
			for y in [0.34, 0.62, 0.90]:
				Rigs.ring(body, Vector3(0, y, 0), 0.40 - y * 0.18, 0.035, brass)
			Rigs.cyl(body, Vector3(0, 1.26, 0), 0.11, 0.36, dark)
			for y in [1.16, 1.27, 1.38]:
				Rigs.ring(body, Vector3(0, y, 0), 0.16, 0.035, brass)
			Rigs.ball(body, Vector3(0, 1.60, 0), 0.19, arc)
			for z in [-0.09, 0.09]:
				Rigs._eye(body, Vector3(0.20, 1.02, z), 0.06, Color(0.75, 0.85, 1.0))
			for z in [-1.0, 1.0]:
				var a := Rigs.pivot(body, Vector3(0.05, 0.98, 0.20 * z))
				Rigs.limb(a, Vector3.ZERO, Vector3(0.24, 0.08, 0.20 * z), 0.065, robe)
				Rigs.limb(a, Vector3(0.24, 0.08, 0.20 * z), Vector3(0.36, 0.42, 0.24 * z), 0.045, brass)
				Rigs.ball(a, Vector3(0.36, 0.50, 0.24 * z), 0.08, arc)
				arms.append([a, PI if z > 0 else 0.0, 0.35])
			_feet(root, legs, [0.0], 0.16, 0.14, 0.09, dark, dark, 0.6)
		28:  # Конденсатор: шагающая батарея, даёт щит соседям
			var brass := _m(0.90, 0.66, 0.24)
			var glass := _m(0.45, 0.85, 1.0, 1.5)
			Rigs.cyl(body, Vector3(0, 0.82, 0), 0.40, 0.80, dark)
			for i in 6:
				var a := TAU * i / 6.0
				Rigs.cyl(body, Vector3(cos(a) * 0.40, 0.82, sin(a) * 0.40), 0.08, 0.66, glass)
			for y in [0.44, 0.82, 1.20]:
				Rigs.ring(body, Vector3(0, y, 0), 0.47, 0.055, brass)
			Rigs.ball(body, Vector3(0, 1.24, 0), 0.34, brass, Vector3(1, 0.55, 1))
			Rigs.cyl(body, Vector3(0, 1.56, 0), 0.05, 0.40, brass)
			Rigs.ball(body, Vector3(0, 1.80, 0), 0.12, glass)
			Rigs._eye(body, Vector3(0.48, 1.02, 0), 0.13, Color(1.0, 0.8, 0.3))
			_spider(root, legs, 2, 0.24, 0.48, 0.46, 0.30, 0.42, 0.10, brass, dark)
		29:  # Скат: плоское тело, крылья волной, хвост-плеть
			var skin := _m(0.12, 0.42, 0.50, 0.05, true)
			var lit := _m(0.45, 1.0, 0.90, 1.8)
			Rigs.ball(body, Vector3(0.05, 0.50, 0), 0.30, skin, Vector3(1.35, 0.42, 0.9))
			for i in 4:
				Rigs.ball(body, Vector3(0.24 - i * 0.16, 0.62, 0), 0.05, lit)
				Rigs.limb(body, Vector3(-0.32 - i * 0.18, 0.50 + 0.02 * i, 0), Vector3(-0.50 - i * 0.18, 0.52 + 0.03 * i, 0), 0.055 - i * 0.011, skin)
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(0.38, 0.58, 0.12 * z), 0.055, Color(1.0, 0.95, 0.5))
				var w := Rigs.pivot(body, Vector3(0, 0.50, 0.18 * z))
				Rigs.ball(w, Vector3(0.0, 0, 0.36 * z), 0.44, skin, Vector3(0.78, 0.07, 1.0))
				for i in 3:
					Rigs.ball(w, Vector3(0.05 - i * 0.12, 0.05, (0.28 + i * 0.14) * z), 0.045, lit)
				arms.append([w, z, -1.0])
		30:  # Удильщик: огромная пасть и фонарик-приманка
			var skin := _m(0.10, 0.22, 0.28, 0.0, true)
			var lure := _m(0.55, 1.0, 0.80, 2.8)
			Rigs.ball(body, Vector3(-0.08, 0.62, 0), 0.46, skin, Vector3(1.15, 1.0, 0.95))
			Rigs.ball(body, Vector3(0.30, 0.52, 0), 0.32, Rigs.mat(Color(0.30, 0.03, 0.08)), Vector3(0.7, 1.0, 1.15))
			for i in 6:
				var z := -0.28 + i * 0.112
				Rigs.cyl(body, Vector3(0.50, 0.76, z), 0.04, 0.26, bone, Vector3(0, 0, PI), 0.0)
				Rigs.cyl(body, Vector3(0.48, 0.28, z * 0.9), 0.04, 0.24, bone, Vector3.ZERO, 0.0)
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(0.30, 0.96, 0.20 * z), 0.08, Color(0.9, 1.0, 0.6))
				Rigs.ball(body, Vector3(-0.20, 0.58, 0.46 * z), 0.22, _m(0.16, 0.45, 0.46), Vector3(1.0, 0.7, 0.15))
			Rigs.limb(body, Vector3(-0.05, 1.05, 0), Vector3(0.22, 1.44, 0), 0.035, skin)
			Rigs.limb(body, Vector3(0.22, 1.44, 0), Vector3(0.64, 1.34, 0), 0.028, skin)
			Rigs.ball(body, Vector3(0.70, 1.26, 0), 0.12, lure)
			Rigs.ball(body, Vector3(-0.62, 0.66, 0), 0.26, _m(0.16, 0.45, 0.46), Vector3(0.9, 1.1, 0.18))
			_feet(root, legs, [-0.05], 0.24, 0.22, 0.10, skin, _m(0.16, 0.45, 0.46), 0.7)
		31:  # Панцирник: краб за круглым щитом
			var shell := _m(0.86, 0.34, 0.28, 0.05, true)
			var rim := _m(1.0, 0.80, 0.60)
			Rigs.ball(body, Vector3(-0.10, 0.50, 0), 0.44, shell, Vector3(1.0, 0.62, 1.2))
			Rigs._spikes(body, Vector3(-0.10, 0.52, 0), 0.38, 10, 0.20, rim, 81, 0.35)
			Rigs.ball(body, Vector3(0.44, 0.50, 0), 0.52, _m(0.62, 0.20, 0.24, 0.0, true), Vector3(0.24, 0.95, 1.05))
			Rigs.ring(body, Vector3(0.47, 0.50, 0), 0.47, 0.06, rim, Vector3(0, 0, PI / 2))
			Rigs.ball(body, Vector3(0.58, 0.50, 0), 0.13, rim)
			for z in [-1.0, 1.0]:
				Rigs.limb(body, Vector3(0.22, 0.72, 0.12 * z), Vector3(0.30, 1.05, 0.16 * z), 0.03, shell)
				Rigs._eye(body, Vector3(0.32, 1.10, 0.16 * z), 0.07, Color(0.6, 1.0, 0.9))
			_spider(root, legs, 3, 0.20, 0.26, 0.40, 0.36, 0.46, 0.075, shell, rim)
		32:  # Кровосос: комар с полным брюхом
			var skin := _m(0.36, 0.06, 0.12, 0.0, true)
			var blood := _m(1.0, 0.16, 0.22, 0.9)
			var wing := _m(1.0, 0.70, 0.72, 0.35)
			Rigs.ball(body, Vector3(0.08, 0.70, 0), 0.15, skin)
			Rigs.ball(body, Vector3(-0.26, 0.62, 0), 0.23, blood, Vector3(1.35, 0.95, 0.95))
			Rigs.ball(body, Vector3(0.28, 0.72, 0), 0.12, skin)
			Rigs.limb(body, Vector3(0.36, 0.70, 0), Vector3(0.70, 0.46, 0), 0.022, bone)
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(0.34, 0.78, 0.08 * z), 0.075, Color(1.0, 0.8, 0.3))
				var w := Rigs.pivot(body, Vector3(0.05, 0.82, 0.08 * z))
				Rigs.ball(w, Vector3(-0.12, 0, 0.34 * z), 0.34, wing, Vector3(0.45, 0.04, 1.0))
				arms.append([w, z, -1.0])
			_spider(root, legs, 3, 0.16, 0.13, 0.48, 0.10, 0.34, 0.025, skin, skin)
		33:  # Сшиватель: паук-хирург с иглами
			var skin := _m(0.86, 0.60, 0.54, 0.05, true)
			var steel := Rigs.mat(Color(0.78, 0.84, 0.88), 0.2, 0.3, 0.4)
			var thread := _m(1.0, 0.25, 0.32, 1.4)
			Rigs.ball(body, Vector3(-0.18, 0.72, 0), 0.38, skin, Vector3(1.2, 0.95, 1.0))
			Rigs.ball(body, Vector3(0.26, 0.86, 0), 0.24, skin)
			for i in 5:
				Rigs.box(body, Vector3(-0.44 + i * 0.13, 1.07 - 0.02 * absi(i - 2), 0), Vector3(0.03, 0.05, 0.26), thread)
			Rigs.box(body, Vector3(-0.18, 1.09, 0), Vector3(0.56, 0.03, 0.03), thread)
			for i in 5:
				Rigs._eye(body, Vector3(0.44 - 0.02 * absi(i - 2), 0.90 + 0.05 * (i % 2), -0.16 + i * 0.08), 0.045, Color(1.0, 0.9, 0.5))
			for z in [-1.0, 1.0]:
				var a := Rigs.pivot(body, Vector3(0.24, 0.80, 0.22 * z))
				Rigs.limb(a, Vector3.ZERO, Vector3(0.22, 0.34, 0.18 * z), 0.05, skin)
				Rigs.limb(a, Vector3(0.22, 0.34, 0.18 * z), Vector3(0.66, -0.10, 0.12 * z), 0.028, steel)
				arms.append([a, PI if z > 0 else 0.0, 0.5])
			_spider(root, legs, 3, 0.10, 0.28, 0.60, 0.28, 0.52, 0.055, skin, steel)
		34:  # Костолом: носорог в костяной броне
			var skin := _m(0.62, 0.14, 0.18, 0.0, true)
			Rigs.ball(body, Vector3(-0.15, 0.86, 0), 0.58, skin, Vector3(1.35, 0.95, 1.0))
			for i in 5:
				Rigs.ring(body, Vector3(-0.68 + i * 0.27, 0.90, 0), 0.56 - 0.05 * absi(i - 2), 0.055, bone, Vector3(0, 0, PI / 2))
			Rigs.ball(body, Vector3(0.70, 0.86, 0), 0.40, bone, Vector3(1.05, 0.95, 1.05))
			Rigs.cyl(body, Vector3(1.10, 1.05, 0), 0.16, 0.72, bone, Vector3(0, 0, -0.95), 0.0)
			Rigs.cyl(body, Vector3(0.82, 1.30, 0), 0.11, 0.38, bone, Vector3(0, 0, -0.5), 0.0)
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(0.98, 0.98, 0.24 * z), 0.07, Color(1.0, 0.25, 0.2))
				Rigs.cyl(body, Vector3(0.05, 1.20, 0.44 * z), 0.12, 0.44, bone, Vector3(0.7 * z, 0, 0), 0.0)
			_feet(root, legs, [-0.55, 0.35], 0.48, 0.36, 0.19, skin, bone, 0.45)
		35:  # Громовой пастырь: парящая мантия, вокруг кольцо молний
			var robe := _m(0.18, 0.20, 0.44, 0.05, true)
			var brass := _m(0.95, 0.74, 0.32, 0.15)
			var arc := _m(0.60, 0.85, 1.0, 2.7)
			Rigs.cyl(body, Vector3(0, 1.30, 0), 1.15, 2.0, robe, Vector3.ZERO, 0.42)
			for i in 12:
				var a := TAU * i / 12.0
				Rigs.limb(body, Vector3(cos(a) * 1.10, 0.36, sin(a) * 1.10), Vector3(cos(a) * 0.50, 2.05, sin(a) * 0.50), 0.055, brass if i % 2 else arc)
			Rigs.ball(body, Vector3(0, 2.45, 0), 0.48, robe)
			Rigs.ring(body, Vector3(0, 2.62, 0), 0.60, 0.07, brass)
			for i in 7:
				var a := TAU * i / 7.0
				Rigs.cyl(body, Vector3(cos(a) * 0.60, 2.90, sin(a) * 0.60), 0.06, 0.56, brass, Vector3.ZERO, 0.0)
			Rigs.ball(body, Vector3(0, 3.20, 0), 0.26, arc)
			for z in [-0.18, 0.18]:
				Rigs._eye(body, Vector3(0.44, 2.46, z), 0.10, Color(0.8, 0.95, 1.0))
			var halo := Rigs.pivot(root, Vector3(0, 1.75, 0))
			for i in 8:
				var a := TAU * i / 8.0
				Rigs.ball(halo, Vector3(cos(a) * 1.75, 0.2 * sin(i * 2.0), sin(a) * 1.75), 0.17, arc)
			legs.append([halo, 0.0, 1.2, true])
			for z in [-1.0, 1.0]:
				var a := Rigs.pivot(body, Vector3(0.10, 2.00, 0.55 * z))
				Rigs.limb(a, Vector3.ZERO, Vector3(0.55, 0.10, 0.50 * z), 0.16, robe)
				Rigs.limb(a, Vector3(0.55, 0.10, 0.50 * z), Vector3(1.0, 0.65, 0.55 * z), 0.10, brass)
				Rigs.ball(a, Vector3(1.05, 0.82, 0.55 * z), 0.20, arc)
				arms.append([a, PI if z > 0 else 0.0, 0.30])
		36:  # Левиафан: голова морского змея над кольцами тела
			var scale_ := _m(0.10, 0.42, 0.48, 0.05, true)
			var belly := _m(0.72, 0.92, 0.80, 0.05, true)
			var lit := _m(0.35, 1.0, 0.92, 2.0)
			for i in 9:
				var a := i * 0.62
				var h := 0.55 + 0.55 * maxf(0.0, sin(a * 1.6))
				Rigs.ball(body, Vector3(-0.35 - i * 0.22, h, sin(a) * 0.95), 0.60 - i * 0.045, scale_)
				Rigs.cyl(body, Vector3(-0.35 - i * 0.22, h + 0.62 - i * 0.045, sin(a) * 0.95), 0.11, 0.42, lit if i % 2 else scale_, Vector3(0, 0, 0.5), 0.0)
			Rigs.limb(body, Vector3(-0.25, 0.75, 0), Vector3(0.35, 1.95, 0), 0.52, scale_)
			Rigs.limb(body, Vector3(-0.02, 0.75, 0), Vector3(0.56, 1.80, 0), 0.42, belly)
			Rigs.ball(body, Vector3(0.72, 2.25, 0), 0.62, scale_, Vector3(1.35, 0.80, 1.0))
			Rigs.ball(body, Vector3(1.10, 1.92, 0), 0.46, _m(0.35, 0.04, 0.10), Vector3(1.1, 0.5, 0.95))
			for i in 7:
				var z := -0.42 + i * 0.14
				Rigs.cyl(body, Vector3(1.38 - absf(z) * 0.4, 2.02, z), 0.07, 0.36, bone, Vector3(0, 0, PI), 0.0)
			for z in [-1.0, 1.0]:
				Rigs._eye(body, Vector3(1.10, 2.52, 0.38 * z), 0.16, Color(1.0, 0.85, 0.3))
				var w := Rigs.pivot(body, Vector3(0.35, 2.15, 0.50 * z))
				Rigs.ball(w, Vector3(-0.15, 0.25, 0.45 * z), 0.58, lit, Vector3(0.40, 0.75, 0.10))
				Rigs.ball(w, Vector3(-0.15, 0.25, 0.42 * z), 0.66, scale_, Vector3(0.45, 0.80, 0.08))
				arms.append([w, 0.0, 0.18])
				Rigs.limb(body, Vector3(0.70, 2.70, 0.26 * z), Vector3(0.10, 3.25, 0.55 * z), 0.09, bone)
			Rigs._spikes(body, Vector3(0.45, 2.2, 0), 0.62, 10, 0.44, lit, 91, 0.4)
		37:  # Праматерь: клубок плоти с десятком глаз и руками
			var skin := _m(0.78, 0.22, 0.26, 0.08, true)
			var pale := _m(1.0, 0.66, 0.60, 0.05, true)
			var egg := _m(1.0, 0.72, 0.30, 1.5)
			Rigs.ball(body, Vector3(-0.35, 1.35, 0), 1.15, skin, Vector3(1.15, 0.95, 1.1))
			Rigs.ball(body, Vector3(0.70, 1.85, 0), 0.62, pale)
			for i in 9:
				var a := i * 2.4
				Rigs.ball(body, Vector3(-0.55 + cos(a) * 0.80, 1.55 + 0.55 * sin(i * 1.7), sin(a) * 0.95), 0.24 + 0.05 * (i % 3), egg if i % 2 else pale)
			for i in 9:
				Rigs._eye(body, Vector3(1.18 - 0.05 * absi(i % 3 - 1), 1.62 + (i / 3) * 0.22, -0.26 + (i % 3) * 0.26), 0.075 + 0.02 * (i % 2), Color(1.0, 0.95, 0.55))
			for i in 6:
				Rigs.cyl(body, Vector3(1.10, 1.32, -0.25 + i * 0.10), 0.05, 0.30, bone, Vector3(0, 0, PI), 0.0)
			Rigs._spikes(body, Vector3(-0.35, 1.45, 0), 1.10, 14, 0.42, bone, 93, 0.2)
			for i in 4:
				var z := -1.0 if i % 2 else 1.0
				var a := Rigs.pivot(body, Vector3(0.30 - (i / 2) * 0.55, 1.70, 0.90 * z))
				Rigs.limb(a, Vector3.ZERO, Vector3(0.40, 0.35, 0.45 * z), 0.15, skin)
				Rigs.limb(a, Vector3(0.40, 0.35, 0.45 * z), Vector3(1.05, -0.35, 0.40 * z), 0.10, pale)
				for k in 3:
					Rigs.cyl(a, Vector3(1.20, -0.45, (0.40 + (k - 1) * 0.10) * z), 0.04, 0.32, bone, Vector3(0, 0, -2.0), 0.0)
				arms.append([a, i * 1.6, 0.35])
			_spider(root, legs, 3, 0.45, 0.70, 0.75, 0.75, 0.95, 0.16, skin, bone)
		38:  # Кукловод: маска, плащ и руки с нитями
			var cloak := _m(0.20, 0.10, 0.24, 0.0, true)
			var mask := _m(0.98, 0.92, 0.80, 0.25)
			var gold := _m(1.0, 0.78, 0.28, 0.6)
			var thread := _m(1.0, 0.90, 0.60, 1.6)
			Rigs.cyl(body, Vector3(0, 1.25, 0), 0.92, 2.1, cloak, Vector3.ZERO, 0.30)
			Rigs.ball(body, Vector3(0, 2.25, 0), 0.62, cloak, Vector3(0.9, 0.7, 1.35))
			Rigs.ball(body, Vector3(0.26, 2.72, 0), 0.46, mask, Vector3(0.55, 1.15, 0.90))
			for z in [-0.16, 0.16]:
				Rigs.ball(body, Vector3(0.50, 2.80, z), 0.11, dark, Vector3(0.6, 1.0, 1.2))
				Rigs.ball(body, Vector3(0.55, 2.80, z), 0.045, _m(1.0, 0.3, 0.2, 2.5))
			Rigs.box(body, Vector3(0.50, 2.48, 0), Vector3(0.06, 0.05, 0.30), dark)
			for i in 5:
				Rigs.cyl(body, Vector3(0.10, 3.24 + 0.08 * (2 - absi(i - 2)), -0.32 + i * 0.16), 0.07, 0.46, gold, Vector3((i - 2) * 0.25, 0, 0), 0.0)
			for i in 4:
				var z := -1.0 if i % 2 else 1.0
				var up := 1.0 if i < 2 else 0.0
				var a := Rigs.pivot(body, Vector3(0.05, 2.15 - 0.45 * (i / 2), 0.55 * z))
				Rigs.limb(a, Vector3.ZERO, Vector3(0.20, 0.25 * up, 0.75 * z), 0.10, cloak)
				Rigs.limb(a, Vector3(0.20, 0.25 * up, 0.75 * z), Vector3(0.75, 0.55 * up + 0.05, 0.95 * z), 0.07, mask)
				Rigs.box(a, Vector3(0.82, 0.55 * up + 0.10, 0.95 * z), Vector3(0.40, 0.05, 0.05), gold)
				Rigs.box(a, Vector3(0.82, 0.55 * up + 0.10, 0.95 * z), Vector3(0.05, 0.05, 0.40), gold)
				for k in 3:
					Rigs.limb(a, Vector3(0.68 + k * 0.14, 0.55 * up + 0.08, 0.95 * z), Vector3(0.68 + k * 0.14, -1.0, 0.95 * z), 0.012, thread)
				arms.append([a, i * 1.5, 0.22])
			for i in 9:
				var a := TAU * i / 9.0
				Rigs.cyl(body, Vector3(cos(a) * 0.86, 0.22, sin(a) * 0.86), 0.16, 0.36, cloak, Vector3(PI, 0, 0), 0.0)
		39:  # Спящая катушка: огромный трансформатор
			var brass := _m(0.86, 0.60, 0.24, 0.05)
			var arc := _m(0.60, 0.95, 1.0, 2.7)
			var stone := _m(0.22, 0.25, 0.36)
			Rigs.cyl(body, Vector3(0, 0.30, 0), 1.25, 0.60, stone, Vector3.ZERO, 1.0)
			Rigs.cyl(body, Vector3(0, 1.45, 0), 0.52, 1.9, dark, Vector3.ZERO, 0.34)
			for i in 9:
				Rigs.ring(body, Vector3(0, 0.70 + i * 0.19, 0), 0.62 - i * 0.022, 0.07, brass if i % 3 else arc)
			Rigs.ring(body, Vector3(0, 2.62, 0), 0.72, 0.22, brass)
			Rigs.ball(body, Vector3(0, 2.72, 0), 0.44, arc)
			for i in 6:
				var a := TAU * i / 6.0
				Rigs.limb(body, Vector3(cos(a) * 1.05, 0.5, sin(a) * 1.05), Vector3(cos(a) * 1.35, 1.35, sin(a) * 1.35), 0.09, stone)
				Rigs.ball(body, Vector3(cos(a) * 1.35, 1.48, sin(a) * 1.35), 0.17, arc)
			for z in [-0.30, 0.0, 0.30]:
				Rigs._eye(body, Vector3(0.66 - absf(z) * 0.3, 1.45, z), 0.13, Color(1.0, 0.8, 0.3))
		40:  # Кракен: купол и восемь щупалец
			var skin := _m(0.52, 0.18, 0.46, 0.08, true)
			var cup := _m(1.0, 0.66, 0.80, 0.4)
			Rigs.ball(body, Vector3(-0.15, 1.50, 0), 0.92, skin, Vector3(0.95, 1.25, 0.95))
			for i in 10:
				var a := i * 2.4
				Rigs.ball(body, Vector3(-0.20 + cos(a) * 0.72, 1.75 + 0.7 * sin(i * 1.3) * 0.8, sin(a) * 0.76), 0.15, cup)
			for z in [-1.0, 1.0]:
				Rigs.ball(body, Vector3(0.55, 1.12, 0.46 * z), 0.28, skin)
				Rigs._eye(body, Vector3(0.70, 1.16, 0.48 * z), 0.20, Color(1.0, 0.85, 0.35))
			Rigs.cyl(body, Vector3(0.80, 0.70, 0), 0.22, 0.46, dark, Vector3(0, 0, -2.0), 0.0)
			_tent(root, legs, 9, 0.60, 0.55, 1.75, 0.24, skin, cup)
		41:  # Сердцеед: сердце с пастью на бегу
			var meat := _m(0.86, 0.10, 0.16, 0.25, true)
			var vein := _m(0.45, 0.10, 0.45, 0.1, true)
			for z in [-0.34, 0.34]:
				Rigs.ball(body, Vector3(-0.10, 1.65, z), 0.62, meat)
			Rigs.ball(body, Vector3(0.0, 1.12, 0), 0.72, meat, Vector3(1.0, 1.05, 1.0))
			Rigs.box(body, Vector3(0.58, 1.05, 0), Vector3(0.36, 0.40, 0.86), Rigs.mat(Color(0.16, 0.0, 0.03)))
			for i in 7:
				var z := -0.36 + i * 0.12
				Rigs.cyl(body, Vector3(0.80, 1.18, z), 0.055, 0.30, bone, Vector3(0, 0, PI), 0.0)
				Rigs.cyl(body, Vector3(0.80, 0.90, z), 0.055, 0.28, bone, Vector3.ZERO, 0.0)
			for q in [[-0.25, 2.15, 0.22, -0.35, 2.75, 0.45], [-0.10, 2.15, -0.20, 0.05, 2.70, -0.45], [-0.45, 2.0, 0.0, -0.95, 2.45, 0.0]]:
				Rigs.limb(body, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), 0.16, vein)
			for z in [-0.30, 0.30]:
				Rigs._eye(body, Vector3(0.48, 1.62, z), 0.13, Color(1.0, 0.9, 0.4))
			for i in 6:
				Rigs.limb(body, Vector3(-0.5, 1.9 - i * 0.22, -0.4 + i * 0.16), Vector3(0.35, 1.7 - i * 0.2, -0.62 + i * 0.24), 0.045, vein)
			_spider(root, legs, 3, 0.35, 0.40, 0.65, 0.45, 0.65, 0.12, meat, bone)
		42:  # Тотем: столб с тремя лицами
			var wood := _m(0.56, 0.36, 0.20, 0.0, true)
			var gold := _m(1.0, 0.80, 0.30, 1.4)
			for i in 3:
				Rigs.cyl(body, Vector3(0, 0.28 + i * 0.46, 0), 0.30 - i * 0.03, 0.42, wood, Vector3.ZERO, 0.26 - i * 0.03)
				Rigs.ring(body, Vector3(0, 0.50 + i * 0.46, 0), 0.28 - i * 0.03, 0.045, gold)
				for sd in [1.0, -1.0]:
					for z in [-0.09, 0.09]:
						Rigs.ball(body, Vector3((0.27 - i * 0.03) * sd, 0.34 + i * 0.46, z), 0.05, gold)
			Rigs.ball(body, Vector3(0, 1.62, 0), 0.17, gold)
			for z in [-1.0, 1.0]:
				Rigs.limb(body, Vector3(0, 1.20, 0.20 * z), Vector3(0, 1.55, 0.52 * z), 0.05, wood)
		43:  # Железа: набухший мешок в корнях плоти
			var skin := _m(0.80, 0.24, 0.26, 0.15, true)
			var pus := _m(1.0, 0.85, 0.40, 1.5)
			Rigs.ball(body, Vector3(0, 0.62, 0), 0.68, skin, Vector3(1.0, 0.92, 1.0))
			for i in 9:
				var a := i * 2.4
				Rigs.ball(body, Vector3(cos(a) * 0.50, 0.62 + 0.42 * sin(i * 1.9), sin(a) * 0.52), 0.20, pus if i % 2 else skin)
			Rigs.cyl(body, Vector3(0, 1.28, 0), 0.24, 0.34, skin, Vector3.ZERO, 0.32)
			Rigs.ball(body, Vector3(0, 1.42, 0), 0.22, pus)
			_tent(root, legs, 7, 0.45, 0.22, 0.85, 0.11, skin, bone)


## Наросты, по которым видно, с какой планеты обычный зверь: лёд, лава, грибы, искры, плавники, кости
static func adorn(type: int, planet: int, body: Node3D) -> void:
	var at: Vector3 = [Vector3(-0.12, 0.36, 0), Vector3(-0.2, 1.5, 0), Vector3(-0.05, 0.95, 0), Vector3(0, 0.62, 0), Vector3(-0.1, 0.40, 0), Vector3(-0.05, 0.52, 0)][type]
	var r: float = [0.22, 0.55, 0.28, 0.38, 0.28, 0.18][type]
	match planet:
		0:
			# лоза и листья
			var leaf := _m(0.34, 0.66, 0.24, 0.05)
			for i in 5:
				var a := i * 2.4
				Rigs.ball(body, at + Vector3(cos(a) * r * 0.8, r * 0.75, sin(a) * r * 0.8), r * 0.30, leaf, Vector3(1.3, 0.35, 0.8))
		1:
			Rigs._spikes(body, at, r, 9, r * 1.1, _m(0.66, 0.95, 1.0, 1.0), 101 + type, 0.25)
			Rigs.ball(body, at + Vector3(0, r * 0.55, 0), r * 0.8, _m(0.94, 0.98, 1.0, 0.1), Vector3(1.0, 0.4, 1.0))
		2:
			for i in 8:
				var a := i * 2.4
				Rigs.ball(body, at + Vector3(cos(a), 0.55 * sin(i * 1.7) + 0.3, sin(a)).normalized() * r * 1.02, r * 0.22, _m(1.0, 0.50, 0.12, 2.4))
		3:
			for i in 5:
				var a := i * 2.4
				var p := at + Vector3(cos(a) * r * 0.6, r * 0.75, sin(a) * r * 0.6)
				Rigs.cyl(body, p + Vector3(0, r * 0.2, 0), r * 0.10, r * 0.5, _m(0.80, 0.74, 0.86))
				Rigs.ball(body, p + Vector3(0, r * 0.5, 0), r * 0.32, _m(0.40, 0.95, 0.80, 0.8) if i % 2 else _m(0.90, 0.36, 0.80, 0.4), Vector3(1, 0.55, 1))
		4:
			for z in [-1.0, 1.0]:
				Rigs.limb(body, at + Vector3(0, r * 0.7, r * 0.4 * z), at + Vector3(-r * 0.4, r * 2.0, r * 0.8 * z), r * 0.09, _m(0.92, 0.72, 0.34))
				Rigs.ball(body, at + Vector3(-r * 0.4, r * 2.1, r * 0.8 * z), r * 0.26, _m(0.65, 0.95, 1.0, 2.6))
			Rigs.ring(body, at, r * 1.08, r * 0.10, _m(0.92, 0.72, 0.34), Vector3(0, 0, PI / 2))
		5:
			var finm := _m(0.35, 0.95, 0.88, 0.9)
			for i in 4:
				Rigs.ball(body, at + Vector3(r * 0.6 - i * r * 0.5, r * (1.2 - 0.12 * i), 0), r * 0.5, finm, Vector3(0.55, 1.0, 0.12))
			for z in [-1.0, 1.0]:
				Rigs.ball(body, at + Vector3(0, 0, r * 1.15 * z), r * 0.6, finm, Vector3(0.8, 0.5, 0.15))
		6:
			var bone := _m(0.96, 0.90, 0.78, 0.1)
			for i in 4:
				Rigs.ring(body, at + Vector3(r * 0.7 - i * r * 0.48, 0, 0), r * (1.05 - 0.05 * i), r * 0.10, bone, Vector3(0, 0, PI / 2))
			Rigs.cyl(body, at + Vector3(r * 0.9, r * 1.0, 0), r * 0.16, r * 0.9, bone, Vector3(0, 0, -0.6), 0.0)


## Большие постройки дальних планет: катушка, раковина, сердце
static func big(n: Node3D, kind: String) -> void:
	var dark := _m(0.12, 0.13, 0.18)
	match kind:
		"coil", "mast_off", "mast_on":
			var on := kind != "mast_off"
			var brass := _m(0.88, 0.64, 0.28)
			var arc := _m(0.55, 0.90, 1.0, 2.8) if on else _m(0.22, 0.32, 0.42, 0.3)
			if kind == "coil":
				Rigs.cyl(n, Vector3(0, 0.25, 0), 1.45, 0.50, dark, Vector3.ZERO, 1.25)
				Rigs.cyl(n, Vector3(0, 1.80, 0), 0.55, 2.7, _m(0.26, 0.28, 0.40), Vector3.ZERO, 0.36)
				for i in 11:
					Rigs.ring(n, Vector3(0, 0.80 + i * 0.22, 0), 0.68 - i * 0.02, 0.075, brass if i % 4 else arc)
				Rigs.ring(n, Vector3(0, 3.40, 0), 0.92, 0.26, brass)
				Rigs.ball(n, Vector3(0, 3.55, 0), 0.52, arc)
				for i in 6:
					var a := TAU * i / 6.0
					Rigs.limb(n, Vector3(cos(a) * 1.25, 0.4, sin(a) * 1.25), Vector3(cos(a) * 1.15, 1.35, sin(a) * 1.15), 0.09, brass)
					Rigs.ball(n, Vector3(cos(a) * 1.15, 1.50, sin(a) * 1.15), 0.17, arc)
			else:
				Rigs.cyl(n, Vector3(0, 0.20, 0), 0.75, 0.40, dark, Vector3.ZERO, 0.55)
				Rigs.cyl(n, Vector3(0, 2.6, 0), 0.13, 4.8, _m(0.40, 0.45, 0.56), Vector3.ZERO, 0.07)
				for i in 7:
					Rigs.ring(n, Vector3(0, 0.75 + i * 0.55, 0), 0.34 - i * 0.03, 0.07, brass if i % 2 else arc)
				for i in 4:
					var a := TAU * i / 4.0 + PI / 4
					Rigs.limb(n, Vector3(cos(a) * 0.70, 0.3, sin(a) * 0.70), Vector3(0, 2.6, 0), 0.04, brass)
				Rigs.ball(n, Vector3(0, 5.1, 0), 0.30, arc)
				for i in 5:
					var a := TAU * i / 5.0
					Rigs.cyl(n, Vector3(cos(a) * 0.36, 5.25, sin(a) * 0.36), 0.04, 0.50, brass, Vector3(sin(a) * 0.8, 0, -cos(a) * 0.8), 0.0)
		"shell":
			var out := _m(0.86, 0.62, 0.66, 0.05, true)
			var pearl := _m(0.95, 0.90, 1.0, 0.5)
			Rigs.ball(n, Vector3(0, 0.10, 0), 1.75, _m(0.50, 0.44, 0.34), Vector3(1, 0.22, 0.85))
			Rigs.ball(n, Vector3(0, 0.55, 0.10), 1.60, out, Vector3(1, 0.36, 0.82))
			Rigs.ball(n, Vector3(0, 0.80, 0.15), 1.38, pearl, Vector3(1, 0.24, 0.76))
			# верхняя створка веером
			for i in 11:
				var a := -1.15 + i * 0.23
				Rigs.limb(n, Vector3(sin(a) * 0.35, 0.80, -0.55), Vector3(sin(a) * 2.0, 0.90 + cos(a) * 2.35, -0.85), 0.24, out if i % 2 else pearl)
			for q in [[-0.55, 1.10, 0.50, 0.24], [0.50, 1.08, 0.55, 0.22], [0.0, 1.20, 0.30, 0.34]]:
				Rigs.ball(n, Vector3(q[0], q[1], q[2]), q[3], _m(0.55, 1.0, 0.92, 1.8))
			for i in 7:
				var x := -1.7 + i * 0.57
				Rigs.limb(n, Vector3(x, 0.05, 1.0), Vector3(x + 0.12, 0.45 + 0.2 * (i % 3), 1.05), 0.07, _m(1.0, 0.45, 0.40, 0.2))
		"heart":
			var meat := _m(0.82, 0.12, 0.16, 0.25, true)
			var vein := _m(0.42, 0.10, 0.42, 0.1, true)
			var lit := _m(1.0, 0.62, 0.30, 1.8)
			for x in [-0.55, 0.55]:
				Rigs.ball(n, Vector3(x, 2.45, 0), 0.98, meat)
			Rigs.ball(n, Vector3(0, 1.60, 0.05), 1.22, meat, Vector3(1.05, 1.05, 0.9))
			Rigs.cyl(n, Vector3(0, 0.62, 0), 0.72, 1.0, meat, Vector3(PI, 0, 0), 0.30)
			for q in [[-0.45, 3.2, -0.75, 4.35], [0.30, 3.25, 0.35, 4.60], [0.85, 3.1, 1.45, 4.0]]:
				Rigs.limb(n, Vector3(q[0], q[1], 0), Vector3(q[2], q[3], -0.1), 0.24, vein)
				Rigs.ball(n, Vector3(q[2], q[3] + 0.2, -0.1), 0.18, lit)
			for i in 9:
				var a := i * 0.7
				Rigs.limb(n, Vector3(-1.0 + i * 0.24, 2.9 - 0.12 * (i % 4), 0.75), Vector3(-0.75 + i * 0.18, 1.1 + 0.2 * sin(a), 1.02), 0.05, vein if i % 2 else lit)
			for i in 9:
				var a := TAU * i / 9.0
				Rigs.limb(n, Vector3(cos(a) * 0.5, 0.35, sin(a) * 0.4), Vector3(cos(a) * 1.75, 0.02, sin(a) * 1.2), 0.17, vein)
