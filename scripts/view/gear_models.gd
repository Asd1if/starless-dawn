class_name GearModels
extends RefCounted
## Модели приборов бункера и корабля. Перед смотрит на камеру (+Z), высота в клетках.

const W := 64           # кадр прибора бункера, арт-пиксели
const WS := 104         # кадр прибора корабля
const H := 112
const LOOK := 1.35
const LIST := ["vent", "locker", "locker_open", "sentry", "sentry_foe", "sentry_ally", "synth", "synth_off", "holo", "holo_read", "cryo", "cryo_open",
	"bud", "bud_off", "floe", "floe_off", "steam", "steam_off", "spore", "spore_off", "arc", "arc_off", "pump", "pump_off", "knot", "knot_off",
	"decor0", "decor1", "decor2", "decor3", "decor4", "decor5", "decor6"]
const SHIP := ["nav", "capsule", "capsule_open", "dock", "m0", "m1", "m2", "m3", "m4", "m5", "m6", "bunk", "trophy", "vera"]


static func _m(r: float, g: float, b: float, glow := 0.0) -> Material:
	return Rigs.mat(Color(r, g, b), glow)


static func build(n: Node3D, kind: String) -> void:
	var dark := _m(0.10, 0.11, 0.13)
	var steel := Rigs.mat(Color(0.46, 0.50, 0.54), 0.0, 0.5, 0.3)
	var pale := _m(0.74, 0.78, 0.80)
	var yellow := _m(0.92, 0.68, 0.18)
	var off := kind.ends_with("_off")
	var up := PI / 2
	match kind:
		"vent":
			Rigs.box(n, Vector3(0, 0.62, 0), Vector3(1.10, 1.05, 0.50), steel)
			Rigs.box(n, Vector3(0, 0.62, 0.24), Vector3(0.90, 0.82, 0.06), dark)
			for i in 5:
				Rigs.box(n, Vector3(0, 0.32 + i * 0.15, 0.29), Vector3(0.90, 0.05, 0.05), pale, Vector3(0.6, 0, 0))
			for x in [-0.48, 0.48]:
				for y in [0.18, 1.06]:
					Rigs.ball(n, Vector3(x, y, 0.27), 0.05, yellow)
			Rigs.cyl(n, Vector3(0, 1.35, -0.05), 0.24, 0.6, steel)
		"locker", "locker_open":
			Rigs.box(n, Vector3(0, 0.90, 0), Vector3(0.96, 1.78, 0.52), _m(0.30, 0.42, 0.46))
			if kind == "locker":
				for x in [-0.23, 0.23]:
					Rigs.box(n, Vector3(x, 0.92, 0.27), Vector3(0.43, 1.62, 0.05), _m(0.38, 0.54, 0.58))
					for i in 3:
						Rigs.box(n, Vector3(x, 1.42 + i * 0.09, 0.31), Vector3(0.26, 0.035, 0.02), dark)
					Rigs.box(n, Vector3(x * 0.35, 0.90, 0.32), Vector3(0.05, 0.18, 0.05), yellow)
			else:
				Rigs.box(n, Vector3(0, 0.92, 0.25), Vector3(0.84, 1.60, 0.04), dark)
				Rigs.box(n, Vector3(0, 1.05, 0.28), Vector3(0.84, 0.05, 0.06), steel)
				Rigs.box(n, Vector3(-0.62, 0.92, 0.42), Vector3(0.05, 1.62, 0.42), _m(0.38, 0.54, 0.58), Vector3(0, -0.4, 0))
				Rigs.box(n, Vector3(0.62, 0.92, 0.42), Vector3(0.05, 1.62, 0.42), _m(0.38, 0.54, 0.58), Vector3(0, 0.4, 0))
		"sentry", "sentry_foe", "sentry_ally":
			var eye := _m(0.30, 0.32, 0.34) if kind == "sentry" else (_m(1.0, 0.16, 0.10, 2.4) if kind == "sentry_foe" else _m(0.25, 1.0, 0.45, 2.2))
			Rigs.cyl(n, Vector3(0, 0.10, 0), 0.52, 0.20, dark)
			Rigs.cyl(n, Vector3(0, 0.55, 0), 0.17, 0.85, steel)
			Rigs.ball(n, Vector3(0, 1.10, 0), 0.40, pale, Vector3(1, 0.85, 1))
			Rigs.box(n, Vector3(0, 1.12, 0.33), Vector3(0.46, 0.16, 0.14), dark)
			Rigs.ball(n, Vector3(0, 1.13, 0.41), 0.10, eye)
			for x in [-0.42, 0.42]:
				Rigs.cyl(n, Vector3(x, 1.02, 0.30), 0.075, 0.75, dark, Vector3(up, 0, 0))
				Rigs.box(n, Vector3(x, 1.06, 0.02), Vector3(0.20, 0.30, 0.42), steel)
			Rigs.limb(n, Vector3(0.10, 1.38, -0.1), Vector3(0.22, 1.72, -0.15), 0.025, steel)
			Rigs.ball(n, Vector3(0.22, 1.75, -0.15), 0.055, eye)
		"synth", "synth_off":
			var juice := _m(0.20, 0.30, 0.28) if off else _m(0.35, 1.0, 0.75, 1.8)
			Rigs.box(n, Vector3(0, 0.75, 0), Vector3(1.10, 1.50, 0.60), _m(0.26, 0.34, 0.38))
			Rigs.box(n, Vector3(0, 1.56, 0), Vector3(1.20, 0.14, 0.68), pale)
			for i in 3:
				Rigs.cyl(n, Vector3(-0.32 + i * 0.32, 1.02, 0.32), 0.11, 0.62, juice)
				Rigs.cyl(n, Vector3(-0.32 + i * 0.32, 1.36, 0.32), 0.13, 0.07, steel)
			Rigs.box(n, Vector3(0, 0.36, 0.30), Vector3(0.62, 0.34, 0.06), dark)
			Rigs.box(n, Vector3(0, 0.20, 0.42), Vector3(0.70, 0.06, 0.28), steel)
		"holo", "holo_read":
			var ray := _m(0.40, 0.80, 1.0, 1.9) if kind == "holo" else _m(0.18, 0.38, 0.50, 0.5)
			Rigs.cyl(n, Vector3(0, 0.12, 0), 0.50, 0.24, dark)
			Rigs.cyl(n, Vector3(0, 0.32, 0), 0.34, 0.20, steel, Vector3.ZERO, 0.24)
			Rigs.ring(n, Vector3(0, 0.45, 0), 0.30, 0.035, ray)
			# силуэт человека, набранный светом
			Rigs.ball(n, Vector3(0, 1.62, 0), 0.17, ray)
			for i in 6:
				Rigs.box(n, Vector3(0, 0.66 + i * 0.145, 0), Vector3(0.20 + 0.055 * i, 0.055, 0.14), ray)
		"cryo", "cryo_open":
			Rigs.cyl(n, Vector3(0, 0.12, 0), 0.62, 0.24, dark)
			Rigs.cyl(n, Vector3(0, 2.02, 0), 0.56, 0.22, pale)
			Rigs.box(n, Vector3(0, 1.08, -0.34), Vector3(1.00, 1.80, 0.22), steel)
			if kind == "cryo":
				Rigs.cyl(n, Vector3(0, 1.07, 0.04), 0.43, 1.66, _m(0.42, 0.78, 0.92, 0.55))
				Rigs.ball(n, Vector3(0, 1.50, 0.40), 0.16, _m(0.10, 0.20, 0.28))
				Rigs.box(n, Vector3(0, 1.02, 0.42), Vector3(0.30, 0.62, 0.08), _m(0.12, 0.24, 0.32))
				for i in 5:
					Rigs.cyl(n, Vector3(-0.40 + i * 0.2, 1.82 - 0.07 * (i % 2), 0.36), 0.05, 0.30, _m(0.88, 0.97, 1.0), Vector3(PI, 0, 0), 0.0)
			else:
				Rigs.box(n, Vector3(0, 1.06, -0.20), Vector3(0.74, 1.60, 0.05), dark)
				Rigs.limb(n, Vector3(-0.2, 1.7, -0.1), Vector3(-0.32, 1.1, 0.2), 0.035, yellow)
				Rigs.limb(n, Vector3(0.22, 1.7, -0.1), Vector3(0.15, 0.9, 0.2), 0.035, steel)
				Rigs.cyl(n, Vector3(0, 0.26, 0.30), 0.50, 0.05, _m(0.60, 0.85, 0.95))
		"bud", "bud_off":
			var stem := _m(0.20, 0.46, 0.18)
			for i in 6:
				var a := TAU * i / 6.0
				Rigs.limb(n, Vector3(0, 0.10, 0), Vector3(cos(a) * 0.62, 0.16 + 0.12 * (i % 2), sin(a) * 0.45), 0.09, stem)
			Rigs.limb(n, Vector3(0, 0.1, 0), Vector3(0.06, 0.85, 0), 0.10, stem)
			if off:
				Rigs.ball(n, Vector3(0.06, 1.02, 0), 0.24, _m(0.30, 0.52, 0.22), Vector3(0.8, 1.25, 0.8))
			else:
				for i in 7:
					var a := TAU * i / 7.0
					Rigs.ball(n, Vector3(0.06 + cos(a) * 0.40, 1.08 + sin(a) * 0.14, sin(a) * 0.32 + 0.02), 0.25, _m(1.0, 0.55, 0.72, 0.4), Vector3(1.0, 0.55, 0.8))
				Rigs.ball(n, Vector3(0.06, 1.20, 0.08), 0.24, _m(0.75, 1.0, 0.45, 2.2))
		"floe", "floe_off":
			var ice := _m(0.55, 0.80, 0.96, 0.30)
			var lit := _m(0.86, 0.96, 1.0, 0.7)
			if off:
				for i in 9:
					var a := TAU * i / 9.0
					Rigs.box(n, Vector3(cos(a) * 0.55, 0.12, sin(a) * 0.38), Vector3(0.24, 0.20, 0.20), ice if i % 2 else lit, Vector3(a, a * 2.0, 0.4))
			else:
				Rigs.box(n, Vector3(0, 0.62, 0), Vector3(1.05, 1.20, 0.80), ice, Vector3(0.05, 0.35, 0.05))
				Rigs.box(n, Vector3(0.18, 1.20, -0.05), Vector3(0.62, 0.72, 0.55), lit, Vector3(0.1, 0.9, 0.22))
				Rigs.box(n, Vector3(-0.36, 1.05, 0.05), Vector3(0.38, 0.66, 0.40), ice, Vector3(0, 0.5, -0.25))
				Rigs.box(n, Vector3(0.02, 0.72, 0.40), Vector3(0.42, 0.52, 0.12), _m(0.16, 0.26, 0.36), Vector3(0, 0, 0.2))
		"steam", "steam_off":
			var hot := _m(0.28, 0.12, 0.08) if off else _m(1.0, 0.42, 0.10, 2.2)
			Rigs.cyl(n, Vector3(0, 0.75, 0), 0.52, 1.30, _m(0.36, 0.22, 0.17))
			Rigs.ball(n, Vector3(0, 1.42, 0), 0.51, _m(0.42, 0.26, 0.19), Vector3(1, 0.55, 1))
			for y in [0.28, 1.18]:
				Rigs.ring(n, Vector3(0, y, 0), 0.54, 0.05, yellow)
			Rigs.ball(n, Vector3(0, 0.72, 0.42), 0.21, hot, Vector3(1, 1, 0.5))
			Rigs.ring(n, Vector3(0, 0.72, 0.50), 0.23, 0.045, steel, Vector3(up, 0, 0))
			Rigs.cyl(n, Vector3(0.0, 1.85, 0), 0.09, 0.5, steel)
			Rigs.ring(n, Vector3(0, 2.08, 0.05), 0.24, 0.05, _m(0.85, 0.16, 0.10), Vector3(0.9, 0, 0))
			for x in [-1.0, 1.0]:
				Rigs.limb(n, Vector3(0.48 * x, 1.0, 0), Vector3(0.78 * x, 0.1, -0.05), 0.08, steel)
		"spore", "spore_off":
			var cap := _m(0.36, 0.20, 0.44) if off else _m(0.72, 0.30, 0.95, 0.5)
			Rigs.cyl(n, Vector3(0, 0.45, 0), 0.26, 0.9, _m(0.80, 0.74, 0.86), Vector3.ZERO, 0.18)
			Rigs.ball(n, Vector3(0, 1.08, 0), 0.62, cap, Vector3(1, 0.62 if off else 0.92, 1))
			for i in 8:
				var a := TAU * i / 8.0
				Rigs.ball(n, Vector3(cos(a) * 0.42, 1.24 + 0.14 * (i % 2), absf(sin(a)) * 0.42 + 0.08), 0.09, _m(0.60, 1.0, 0.60, 0.2 if off else 2.0))
			for q in [[-0.60, 0.42], [0.62, 0.34]]:
				Rigs.cyl(n, Vector3(q[0], q[1] * 0.5, 0.15), 0.08, q[1], _m(0.80, 0.74, 0.86))
				Rigs.ball(n, Vector3(q[0], q[1], 0.15), 0.21, cap, Vector3(1, 0.65, 1))
		"arc", "arc_off":
			var spark := _m(0.22, 0.28, 0.42) if off else _m(0.62, 0.82, 1.0, 2.6)
			Rigs.cyl(n, Vector3(0, 0.14, 0), 0.56, 0.28, dark)
			Rigs.cyl(n, Vector3(0, 0.95, 0), 0.24, 1.40, _m(0.26, 0.28, 0.42))
			for i in 7:
				Rigs.ring(n, Vector3(0, 0.42 + i * 0.18, 0), 0.30, 0.05, _m(0.86, 0.60, 0.26) if i % 2 else spark)
			Rigs.ring(n, Vector3(0, 1.78, 0), 0.40, 0.12, _m(0.86, 0.60, 0.26))
			Rigs.ball(n, Vector3(0, 1.90, 0), 0.24, spark)
		"pump", "pump_off":
			var sea := _m(0.10, 0.26, 0.32) if off else _m(0.20, 0.90, 0.95, 1.5)
			Rigs.box(n, Vector3(0, 0.30, 0), Vector3(1.20, 0.55, 0.72), _m(0.18, 0.34, 0.42))
			Rigs.cyl(n, Vector3(0, 1.02, 0), 0.40, 1.0, sea)
			Rigs.cyl(n, Vector3(0, 1.58, 0), 0.46, 0.18, _m(0.92, 0.56, 0.40))
			Rigs.cyl(n, Vector3(0, 0.62, 0), 0.46, 0.14, _m(0.92, 0.56, 0.40))
			Rigs.ring(n, Vector3(0, 0.34, 0.40), 0.20, 0.05, yellow, Vector3(up, 0, 0))
			for x in [-1.0, 1.0]:
				Rigs.limb(n, Vector3(0.52 * x, 1.55, -0.1), Vector3(0.55 * x, 0.4, -0.1), 0.07, steel)
			for i in 5:
				Rigs.ball(n, Vector3(-0.5 + i * 0.27, 0.62, 0.32), 0.09, _m(1.0, 0.55, 0.50, 0.2))
		"knot", "knot_off":
			var meat := _m(0.34, 0.12, 0.14) if off else _m(0.66, 0.13, 0.18)
			var lit := _m(0.40, 0.14, 0.14) if off else _m(1.0, 0.36, 0.30, 2.0)
			for i in 7:
				var a := TAU * i / 7.0
				Rigs.limb(n, Vector3(cos(a) * 0.25, 0.4, sin(a) * 0.2), Vector3(cos(a) * 0.80, 0.03, sin(a) * 0.52), 0.10, meat)
			Rigs.ball(n, Vector3(0, 0.75, 0), 0.54, meat, Vector3(1, 1.12, 0.9))
			Rigs.ball(n, Vector3(-0.20, 1.18, 0), 0.30, meat)
			Rigs.ball(n, Vector3(0.24, 1.10, 0.05), 0.26, meat)
			Rigs.ball(n, Vector3(0.02, 0.78, 0.44), 0.22, lit)
			Rigs.ball(n, Vector3(0.02, 0.80, 0.60), 0.10, dark)
			for q in [[-0.30, 1.42], [0.30, 1.32], [0.0, 1.36]]:
				Rigs.limb(n, Vector3(q[0] * 0.7, 1.1, 0), Vector3(q[0] * 1.4, q[1] + 0.25, 0), 0.05, _m(0.90, 0.82, 0.70))
		"decor0":
			# кадка, которую разорвали корни
			Rigs.box(n, Vector3(0, 0.26, 0), Vector3(0.95, 0.50, 0.62), _m(0.42, 0.32, 0.22))
			for i in 11:
				var a := -1.1 + 2.2 * i / 10.0
				Rigs.limb(n, Vector3(sin(a) * 0.3, 0.45, 0), Vector3(sin(a) * 0.95, 0.75 + cos(a) * 0.85, 0.12 * (i % 3) - 0.1), 0.045, _m(0.18, 0.40, 0.18))
				Rigs.ball(n, Vector3(sin(a) * 0.95, 0.80 + cos(a) * 0.85, 0.12 * (i % 3) - 0.1), 0.16, _m(0.26, 0.60 - 0.05 * (i % 3), 0.22), Vector3(1.2, 0.7, 1))
			Rigs.ball(n, Vector3(0.2, 1.35, 0.2), 0.10, _m(1.0, 0.85, 0.35, 0.8))
			Rigs.ball(n, Vector3(-0.45, 1.10, 0.2), 0.09, _m(1.0, 0.55, 0.75, 0.8))
		"decor1":
			for q in [[0.0, 1.75, 0.26], [-0.42, 1.10, 0.20], [0.45, 1.28, 0.21], [-0.12, 0.80, 0.18], [0.24, 0.62, 0.16]]:
				Rigs.cyl(n, Vector3(q[0], q[1] * 0.5, 0.25 if q[1] < 1.0 else 0.0), q[2], q[1], _m(0.62, 0.84, 0.98, 0.25) if q[1] > 1.2 else _m(0.88, 0.96, 1.0, 0.35), Vector3(0, 0, -q[0] * 0.35), 0.0)
			Rigs.ball(n, Vector3(0, 0.05, 0.05), 0.85, _m(0.86, 0.92, 0.98), Vector3(1, 0.20, 0.6))
		"decor2":
			for q in [[0.0, 0.0, 0.62, 0.70], [-0.48, 0.12, 0.40, 0.42], [0.50, 0.10, 0.42, 0.50]]:
				Rigs.cyl(n, Vector3(q[0], q[3] * 0.5, q[1]), q[2], q[3], _m(0.17, 0.13, 0.13), Vector3.ZERO, q[2] * 0.55)
			Rigs.cyl(n, Vector3(0, 0.71, 0), 0.30, 0.06, _m(1.0, 0.50, 0.12, 2.6))
			for i in 5:
				Rigs.limb(n, Vector3(-0.1 + i * 0.07, 0.66, 0.24), Vector3(-0.42 + i * 0.22, 0.05, 0.56), 0.045, _m(1.0, 0.38, 0.06, 2.0))
			Rigs.cyl(n, Vector3(0.06, 0.95, 0), 0.05, 0.4, _m(1.0, 0.75, 0.3, 2.4), Vector3(0.1, 0, 0.15), 0.0)
		"decor3":
			for q in [[0.0, 1.25, 0.52, 0], [-0.50, 0.72, 0.34, 1], [0.48, 0.90, 0.38, 2], [0.18, 0.42, 0.24, 1]]:
				var z := 0.0 if q[1] > 1.0 else 0.28
				Rigs.cyl(n, Vector3(q[0], q[1] * 0.5, z), 0.10, q[1], _m(0.86, 0.80, 0.90))
				Rigs.ball(n, Vector3(q[0], q[1], z), q[2], [_m(0.30, 0.34, 0.86, 0.25), _m(0.86, 0.26, 0.40, 0.25), _m(0.20, 0.58, 0.58, 0.25)][q[3]], Vector3(1, 0.62, 1))
				for i in 3:
					Rigs.ball(n, Vector3(q[0] - q[2] * 0.5 + i * q[2] * 0.5, q[1] + q[2] * 0.38, z + q[2] * 0.6), 0.055, _m(1.0, 0.80, 1.0, 1.4))
		"decor4":
			# стеклянные шипы, выросшие из удара молнии
			for i in 7:
				var a := -0.9 + 1.8 * i / 6.0
				var h := 1.7 - 0.9 * absf(a)
				Rigs.box(n, Vector3(sin(a) * 0.55, h * 0.5, 0.10 * (i % 2)), Vector3(0.17, h, 0.17), _m(0.34, 0.40, 0.72, 0.25) if i % 2 else _m(0.66, 0.76, 1.0, 0.8), Vector3(0, 0.7, -a * 0.5))
			Rigs.cyl(n, Vector3(0, 0.05, 0.05), 0.75, 0.10, _m(0.16, 0.17, 0.26))
		"decor5":
			Rigs.ball(n, Vector3(0, 0.10, 0), 0.85, _m(0.58, 0.52, 0.40), Vector3(1, 0.30, 0.65))
			for i in 9:
				var a := -1.2 + 2.4 * i / 8.0
				var c: Material = [_m(1.0, 0.42, 0.46, 0.3), _m(1.0, 0.72, 0.42, 0.3), _m(0.40, 0.90, 0.86, 0.6)][i % 3]
				Rigs.limb(n, Vector3(sin(a) * 0.25, 0.15, 0), Vector3(sin(a) * 0.80, 0.60 + cos(a) * 0.80, 0.10 * (i % 3) - 0.1), 0.075, c)
				Rigs.ball(n, Vector3(sin(a) * 0.80, 0.68 + cos(a) * 0.80, 0.10 * (i % 3) - 0.1), 0.12, c)
		"decor6":
			for x in [-1.0, 1.0]:
				for i in 3:
					Rigs.limb(n, Vector3(x * 0.16, 0.25 + i * 0.42, -0.1), Vector3(x * 0.62, 0.55 + i * 0.42, 0.12), 0.06, _m(0.90, 0.84, 0.72))
					Rigs.limb(n, Vector3(x * 0.62, 0.55 + i * 0.42, 0.12), Vector3(x * 0.34, 0.90 + i * 0.36, 0.38), 0.05, _m(0.90, 0.84, 0.72))
			Rigs.limb(n, Vector3(0, 0.1, -0.12), Vector3(0, 1.75, -0.12), 0.13, _m(0.62, 0.14, 0.18))
			Rigs.ball(n, Vector3(0, 0.85, 0.05), 0.27, _m(0.95, 0.24, 0.26, 1.0))
			Rigs.ball(n, Vector3(0, 0.06, 0), 0.75, _m(0.42, 0.10, 0.13), Vector3(1, 0.22, 0.7))
		_:
			_ship(n, kind, dark, steel, pale, yellow)


# ------------------------------------------------------------------ корабль

static func _ship(n: Node3D, kind: String, dark: Material, steel: Material, pale: Material, yellow: Material) -> void:
	var up := PI / 2
	var glass := _m(0.35, 0.80, 1.0, 1.6)
	match kind:
		"nav":
			# стол со звёздной картой: шар планеты и семь огней вокруг
			Rigs.cyl(n, Vector3(0, 0.30, 0), 1.10, 0.60, _m(0.20, 0.24, 0.30), Vector3.ZERO, 1.35)
			Rigs.cyl(n, Vector3(0, 0.62, 0), 1.38, 0.08, pale)
			Rigs.cyl(n, Vector3(0, 0.67, 0), 1.20, 0.04, _m(0.05, 0.16, 0.24, 0.6))
			Rigs.ball(n, Vector3(0, 1.35, 0), 0.42, glass)
			Rigs.ring(n, Vector3(0, 1.35, 0), 0.85, 0.025, glass, Vector3(0.25, 0, 0.18))
			Rigs.ring(n, Vector3(0, 1.35, 0), 1.18, 0.02, glass, Vector3(-0.12, 0, -0.10))
			for i in 7:
				var a := TAU * i / 7.0
				Rigs.ball(n, Vector3(cos(a) * 1.05, 1.30 + sin(a * 2.0) * 0.12, sin(a) * 0.95), 0.10, Rigs.mat(Defs.PLANETS[i].col, 1.6))
		"capsule", "capsule_open":
			# посадочная капсула в стартовой шахте
			Rigs.cyl(n, Vector3(0, 0.10, 0), 1.45, 0.20, dark)
			Rigs.ring(n, Vector3(0, 0.20, 0), 1.38, 0.07, yellow)
			Rigs.cyl(n, Vector3(0, 0.85, 0), 1.05, 1.25, pale, Vector3.ZERO, 0.88)
			Rigs.cyl(n, Vector3(0, 1.95, 0), 0.88, 0.95, _m(0.95, 0.46, 0.16), Vector3.ZERO, 0.30)
			Rigs.ball(n, Vector3(0, 2.45, 0), 0.30, _m(0.95, 0.46, 0.16))
			Rigs.box(n, Vector3(0, 0.82, 0.98), Vector3(0.80, 1.10, 0.10), dark if kind == "capsule_open" else steel)
			Rigs.ball(n, Vector3(0, 1.10, 1.02), 0.20, _m(1.0, 0.85, 0.45, 1.8), Vector3(1, 1, 0.4))
			for x in [-1.0, 1.0]:
				Rigs.box(n, Vector3(x * 1.05, 0.50, 0.30), Vector3(0.14, 1.0, 0.50), _m(0.95, 0.46, 0.16), Vector3(0, 0, -x * 0.25))
				Rigs.limb(n, Vector3(x * 1.32, 0.1, -0.2), Vector3(x * 1.32, 2.2, -0.2), 0.07, steel)
			if kind == "capsule_open":
				Rigs.box(n, Vector3(0, 0.30, 1.30), Vector3(0.70, 0.06, 0.60), yellow, Vector3(0.35, 0, 0))
		"dock":
			# пустой стыковочный узел
			Rigs.box(n, Vector3(0, 0.95, -0.1), Vector3(1.90, 1.90, 0.30), _m(0.20, 0.22, 0.25))
			Rigs.ring(n, Vector3(0, 0.95, 0.10), 0.72, 0.10, steel, Vector3(up, 0, 0))
			for i in 8:
				var a := TAU * i / 8.0
				Rigs.box(n, Vector3(cos(a) * 0.72, 0.95 + sin(a) * 0.72, 0.16), Vector3(0.16, 0.16, 0.10), yellow if i % 2 else dark, Vector3(0, 0, a))
			Rigs.cyl(n, Vector3(0, 0.95, 0.04), 0.60, 0.05, dark, Vector3(up, 0, 0))
			Rigs.ball(n, Vector3(0, 0.95, 0.12), 0.08, _m(1.0, 0.25, 0.15, 2.0))
		"m0":
			# основа: стойка связи с тарелкой
			Rigs.box(n, Vector3(0, 0.60, 0), Vector3(1.60, 1.20, 0.60), _m(0.24, 0.38, 0.34))
			for i in 3:
				Rigs.box(n, Vector3(-0.50 + i * 0.50, 0.78, 0.32), Vector3(0.40, 0.46, 0.05), _m(0.35, 1.0, 0.60, 1.4))
			Rigs.box(n, Vector3(0, 0.30, 0.34), Vector3(1.40, 0.14, 0.18), steel)
			Rigs.limb(n, Vector3(0, 1.2, 0), Vector3(0, 1.8, 0), 0.07, steel)
			Rigs.ball(n, Vector3(0, 2.0, 0.05), 0.50, pale, Vector3(1, 1, 0.35))
			Rigs.ball(n, Vector3(0, 2.0, 0.30), 0.10, yellow)
		"m1":
			for x in [-0.62, 0.62]:
				Rigs.cyl(n, Vector3(x, 1.0, 0), 0.44, 1.70, _m(0.50, 0.84, 0.98, 0.7))
				Rigs.cyl(n, Vector3(x, 1.92, 0), 0.50, 0.18, pale)
				Rigs.cyl(n, Vector3(x, 0.10, 0), 0.52, 0.20, dark)
				Rigs.box(n, Vector3(x, 0.95, 0.42), Vector3(0.26, 0.80, 0.08), _m(0.14, 0.28, 0.38))
				Rigs.ball(n, Vector3(x, 1.48, 0.40), 0.15, _m(0.14, 0.28, 0.38))
			Rigs.limb(n, Vector3(-0.6, 2.1, 0), Vector3(0.6, 2.1, 0), 0.07, steel)
		"m2":
			# реактор: огненное сердце в клетке
			Rigs.cyl(n, Vector3(0, 0.15, 0), 1.00, 0.30, dark)
			Rigs.cyl(n, Vector3(0, 2.15, 0), 0.80, 0.30, dark)
			Rigs.ball(n, Vector3(0, 1.15, 0), 0.52, _m(1.0, 0.48, 0.12, 2.6))
			for i in 8:
				var a := TAU * i / 8.0
				Rigs.limb(n, Vector3(cos(a) * 0.85, 0.3, sin(a) * 0.85), Vector3(cos(a) * 0.72, 2.0, sin(a) * 0.72), 0.06, _m(0.55, 0.30, 0.20))
			Rigs.ring(n, Vector3(0, 1.15, 0), 0.80, 0.05, yellow)
		"m3":
			Rigs.box(n, Vector3(0, 0.30, 0), Vector3(1.90, 0.56, 0.80), _m(0.36, 0.26, 0.40))
			for i in 9:
				var x := -0.80 + i * 0.20
				var h := 0.55 + 0.35 * ((i * 5) % 4) * 0.5
				Rigs.cyl(n, Vector3(x, 0.55 + h * 0.5, 0.15 * (i % 2)), 0.05, h, _m(0.40, 0.70, 0.34))
				Rigs.ball(n, Vector3(x, 0.58 + h, 0.15 * (i % 2)), 0.19, [_m(0.72, 0.34, 0.95, 0.6), _m(1.0, 0.40, 0.45, 0.3), _m(0.40, 0.90, 0.50, 0.3)][i % 3], Vector3(1, 0.7, 1))
			Rigs.box(n, Vector3(0, 2.05, 0), Vector3(1.90, 0.10, 0.50), _m(1.0, 0.75, 1.0, 1.6))
			for x in [-0.92, 0.92]:
				Rigs.limb(n, Vector3(x, 0.5, 0), Vector3(x, 2.0, 0), 0.05, steel)
		"m4":
			for x in [-0.60, 0.0, 0.60]:
				Rigs.cyl(n, Vector3(x, 0.85, 0), 0.25, 1.50, _m(0.22, 0.26, 0.42))
				for i in 4:
					Rigs.ring(n, Vector3(x, 0.45 + i * 0.30, 0), 0.28, 0.045, _m(0.62, 0.82, 1.0, 2.2) if (i + int(x * 2.0)) % 2 else _m(0.86, 0.60, 0.26))
				Rigs.ball(n, Vector3(x, 1.78, 0), 0.20, _m(0.70, 0.88, 1.0, 2.4))
			Rigs.box(n, Vector3(0, 0.10, 0), Vector3(1.80, 0.20, 0.80), dark)
		"m5":
			Rigs.box(n, Vector3(0, 0.22, 0), Vector3(1.80, 0.44, 0.80), _m(0.18, 0.34, 0.42))
			Rigs.box(n, Vector3(0, 1.15, 0), Vector3(1.60, 1.40, 0.60), _m(0.10, 0.55, 0.65, 0.7))
			Rigs.box(n, Vector3(0, 1.92, 0), Vector3(1.80, 0.16, 0.76), pale)
			for q in [[-0.45, 1.3], [0.10, 0.95], [0.50, 1.45]]:
				Rigs.ball(n, Vector3(q[0], q[1], 0.34), 0.14, _m(1.0, 0.60, 0.70, 1.6), Vector3(1, 0.75, 0.6))
				for k in 3:
					Rigs.limb(n, Vector3(q[0] - 0.07 + k * 0.07, q[1] - 0.08, 0.34), Vector3(q[0] - 0.10 + k * 0.10, q[1] - 0.32, 0.34), 0.018, _m(1.0, 0.70, 0.80, 1.0))
		"m6":
			for i in 6:
				var a := TAU * i / 6.0
				Rigs.limb(n, Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.2), Vector3(cos(a) * 0.95, 0.04, sin(a) * 0.55), 0.13, _m(0.58, 0.12, 0.16))
			Rigs.ball(n, Vector3(0, 1.10, 0), 0.72, _m(0.70, 0.14, 0.19), Vector3(1, 1.15, 0.85))
			Rigs.ball(n, Vector3(0, 1.15, 0.46), 0.34, _m(1.0, 0.40, 0.32, 2.0))
			for x in [-1.0, 1.0]:
				Rigs.limb(n, Vector3(x * 0.30, 1.7, 0), Vector3(x * 0.55, 2.3, -0.1), 0.10, _m(0.58, 0.12, 0.16))
				Rigs.limb(n, Vector3(x * 0.85, 0.2, 0.1), Vector3(x * 0.95, 1.9, 0.0), 0.06, _m(0.90, 0.84, 0.72))
		"bunk":
			for y in [0.42, 1.30]:
				Rigs.box(n, Vector3(0, y, 0), Vector3(1.80, 0.12, 0.90), steel)
				Rigs.box(n, Vector3(0.08, y + 0.12, 0.02), Vector3(1.60, 0.16, 0.80), _m(0.24, 0.42, 0.52))
				Rigs.box(n, Vector3(-0.66, y + 0.22, 0.02), Vector3(0.34, 0.12, 0.60), pale)
			for x in [-0.90, 0.90]:
				Rigs.limb(n, Vector3(x, 0.0, 0.42), Vector3(x, 1.75, 0.42), 0.05, steel)
		"vera":
			# рыжие волосы, бирюзовый комбинезон, планшет в руках
			var suit := _m(0.20, 0.72, 0.72)
			var hair := _m(1.0, 0.42, 0.16)
			for x in [-0.13, 0.13]:
				Rigs.limb(n, Vector3(x, 0.05, 0), Vector3(x * 0.8, 0.62, 0), 0.11, _m(0.12, 0.34, 0.38))
				Rigs.ball(n, Vector3(x, 0.07, 0.06), 0.13, dark, Vector3(1, 0.7, 1.3))
				Rigs.limb(n, Vector3(x * 1.9, 1.10, 0), Vector3(x * 1.5, 0.82, 0.26), 0.08, suit)
				Rigs.ball(n, Vector3(x * 0.7, 1.47, 0.29), 0.045, dark)
			Rigs.cyl(n, Vector3(0, 0.88, 0), 0.24, 0.62, suit, Vector3.ZERO, 0.19)
			Rigs.box(n, Vector3(0, 0.98, 0.21), Vector3(0.10, 0.32, 0.04), yellow)
			Rigs.box(n, Vector3(0, 0.86, 0.36), Vector3(0.44, 0.28, 0.05), glass, Vector3(-0.7, 0, 0))
			Rigs.ball(n, Vector3(0, 1.46, 0.04), 0.27, _m(1.0, 0.82, 0.68))
			Rigs.ball(n, Vector3(0, 1.57, -0.06), 0.30, hair)
			Rigs.ball(n, Vector3(0.16, 1.68, 0.12), 0.13, hair)
			Rigs.limb(n, Vector3(0.0, 1.45, -0.28), Vector3(0.12, 1.00, -0.32), 0.10, hair)
		"trophy":
			# полка с сувенирами планет
			Rigs.box(n, Vector3(0, 0.90, -0.1), Vector3(1.70, 1.80, 0.36), _m(0.34, 0.25, 0.18))
			for y in 3:
				Rigs.box(n, Vector3(0, 0.36 + y * 0.56, 0.12), Vector3(1.60, 0.46, 0.05), dark)
				for i in 3:
					Rigs.ball(n, Vector3(-0.52 + i * 0.52, 0.30 + y * 0.56, 0.22), 0.13, Rigs.mat(Defs.PLANETS[(y * 3 + i) % 7].col, 0.7))
