extends RefCounted
## Синтез всех звуков: эффекты, голоса инструментов, такты ударных, воздух планет.
## Работает в фоновом потоке, узлов сцены не трогает. make(имя) отдаёт готовый поток.

const Score := preload("res://scripts/audio/sfx_score.gd")
const RATE := 22050
const LOW := 11025       # глухие звуки: вдвое меньше счёта и памяти
const PRE := 0.16        # тишина в начале нот: деку нужен запас, чтобы попасть точно в долю
const TAB := 2048

const UI := ["hover", "click", "back", "pick", "level", "grow", "alarm", "dawn", "note0", "note1", "note2", "note3"]
const GAME := ["step0", "step1", "step2", "blaster", "rifle", "shotgun", "flame", "zap", "saw", "laser", "rail", "hit", "die", "boom", "dash", "wave", "fall", "dust", "heart",
	"chop", "treefall", "repair", "bolt", "bubble", "gnaw", "wallbreak", "totem", "split", "dive", "emerge", "tug", "roar0", "roar1", "roar2", "roar3",
	"beat", "jelly", "module", "door", "terminal", "lever", "vent", "lift"]
const AIR := ["air0", "air1", "air2", "air3", "air4", "air5", "air6", "airb", "air_ship", "rocket"]
## Редкие звуки поверх фона
const EXTRA := ["chirp", "gust", "lavapop", "spore", "thunder", "whalefar", "gulp", "drip", "creak"]
const OLD := ["pad", "bell", "bass"]
## Громкость (пик) эффектов; у прочих 0.6
const PEAK := {"hover": 0.09, "click": 0.22, "back": 0.20, "pick": 0.24, "level": 0.32, "grow": 0.29, "alarm": 0.34, "dawn": 0.31,
	"step0": 0.24, "step1": 0.25, "step2": 0.26, "blaster": 0.36, "rifle": 0.40, "shotgun": 0.62, "flame": 0.30, "zap": 0.30, "saw": 0.30, "laser": 0.20,
	"rail": 0.60, "hit": 0.32, "die": 0.42, "boom": 0.90, "dash": 0.36, "wave": 0.42, "fall": 0.36, "dust": 0.40, "heart": 0.55, "lift": 0.50,
	"note0": 0.45, "note1": 0.45, "note2": 0.45, "note3": 0.45,
	"treefall": 0.80, "bolt": 0.90, "wallbreak": 0.85, "split": 0.75, "dive": 0.75, "emerge": 0.85, "roar0": 0.80, "roar1": 0.80, "roar2": 0.80, "roar3": 0.80,
	"beat": 0.80, "jelly": 0.35, "terminal": 0.30, "thunder": 0.80, "chirp": 0.25, "spore": 0.22, "drip": 0.30, "gust": 0.40, "bubble": 0.50}

var white := PackedFloat32Array()   # общий шум: брать из массива быстрее, чем бросать кость
var tabs := {}                      # формы волны
var hits := {}                      # удары барабанов


func _init() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	white.resize(65536)
	for i in 65536:
		white[i] = r.randf_range(-1.0, 1.0)


static func names() -> Array:
	var out := UI + GAME + AIR + EXTRA + OLD + Score.VOICE.keys()
	for k in Score.DRUMS:
		out.append("dr_" + k)
		out.append("dr_" + k + "_f")
	return out


func make(id: String) -> AudioStreamWAV:
	if id.begins_with("dr_"):
		return _drums(id)
	if id.begins_with("v_"):
		var v := _voice(id)
		return _wav(v[0], v[1], 0.7, false, PRE)
	if id.begins_with("p_"):
		return _wav(_pad(id), RATE if id == "p_ice" else LOW, 0.7, true)
	if AIR.has(id):
		var a := _air(id)
		return _wav(a[0], a[1], a[2], true)
	if id == "pad":
		return _wav(_old_pad(), LOW, 0.7)
	if id == "bell" or id == "bass":
		return _wav(_voice("v_" + id)[0], RATE if id == "bell" else LOW, 0.5)
	var d := _extra(id) if EXTRA.has(id) else _effect(id)
	return _wav(d, RATE, PEAK.get(id, 0.6)) if not d.is_empty() else null


## В 16 бит: пик ровно peak, у петель убран сдвиг нуля, у остальных сглажены края
static func _wav(d: PackedFloat32Array, rate: int, peak: float, loop := false, pre := 0.0) -> AudioStreamWAV:
	var n := d.size()
	var top := 0.0001
	var mid := 0.0
	if loop:
		for v in d:
			mid += v
		mid /= n
	for v in d:
		top = maxf(top, absf(v - mid))
	var g := peak / top * 32000.0
	var skip := int(pre * rate)
	var out := PackedByteArray()
	out.resize((n + skip) * 2)
	var tail := mini(rate / 60, n / 4)
	for i in n:
		var v := (d[i] - mid) * g
		if not loop:
			if i < 20:
				v *= i / 20.0
			if i >= n - tail:
				v *= float(n - 1 - i) / tail
		out.encode_s16((i + skip) * 2, int(v))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = out
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


# ------------------------------------------------------------------ кирпичики

## Подмешать src в dst со сдвигом; wrap — по кругу, для петель
static func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, at: float, gain := 1.0, rate := RATE, wrap := false) -> PackedFloat32Array:
	var o := int(at * rate)
	var n := dst.size()
	if wrap:
		for i in src.size():
			dst[(o + i) % n] += src[i] * gain
	else:
		for i in mini(src.size(), n - o):
			dst[o + i] += src[i] * gain
	return dst


static func _blank(dur: float, rate := RATE) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(int(dur * rate))
	return d


## Один период волны по громкостям гармоник
func _tab(id: String) -> PackedFloat32Array:
	if tabs.has(id):
		return tabs[id]
	var h := []
	match id:
		"sine": h = [1.0]
		"soft": h = [1.0, 0.28, 0.10, 0.04]
		"warm": h = [1.0, 0.45, 0.30, 0.16, 0.10, 0.06, 0.04]
		"reed": h = [1.0, 0.10, 0.45, 0.06, 0.22, 0.03, 0.10]
		"saw":
			for i in 14:
				h.append(1.0 / (i + 1))
		"bright":
			for i in 24:
				h.append(1.0 / pow(i + 1, 0.8))
		"square":
			for i in 12:
				h.append(1.0 / (i + 1) if i % 2 == 0 else 0.0)
		"string":
			h = [0.6, 1.0, 0.75, 0.5, 0.55, 0.3, 0.35, 0.18, 0.2, 0.1, 0.12, 0.06]
		"brass":
			h = [0.7, 1.0, 0.9, 0.7, 0.5, 0.35, 0.22, 0.14, 0.08, 0.05]
		"ah", "oo":
			# гласная: гармоники от 220 Гц громче у формант
			var fm: Array = [[700.0, 1.0, 130.0], [1150.0, 0.6, 160.0], [2600.0, 0.18, 250.0]] if id == "ah" else [[320.0, 1.0, 110.0], [820.0, 0.30, 140.0], [2300.0, 0.05, 250.0]]
			for i in 14:
				var f := 220.0 * (i + 1)
				var a := 0.05 / (i + 1)
				for q in fm:
					a += q[1] * exp(-pow((f - q[0]) / (q[2] * 1.6), 2.0))
				h.append(a)
	var t := PackedFloat32Array()
	t.resize(TAB)
	var top := 0.0
	for i in TAB:
		var v := 0.0
		for k in h.size():
			v += sin(TAU * (k + 1) * i / TAB) * h[k]
		t[i] = v
		top = maxf(top, absf(v))
	for i in TAB:
		t[i] /= top
	tabs[id] = t
	return t


## Нота: яркая волна гаснет в глухую. o: a атака, d спад, s остаток, bd спад яркости, det расстройка, vib [Гц, глубина, задержка],
## gl [начальная высота, время], drive перегруз, trem [Гц, глубина], hiss шум, rate
func _note(dur: float, f: float, bright: String, dull: String, o := {}) -> PackedFloat32Array:
	var rate: int = o.get("rate", RATE)
	var n := int(dur * rate)
	var d := PackedFloat32Array()
	d.resize(n)
	var tb := _tab(bright)
	var td := _tab(dull)
	var a: float = o.get("a", 0.006)
	var dec: float = o.get("d", 0.5)
	var sus: float = o.get("s", 0.0)
	var bd: float = o.get("bd", 0.15)
	var det: Array = o.get("det", [1.0])
	var vib: Array = o.get("vib", [0.0, 0.0, 1.0])
	var gl: Array = o.get("gl", [1.0, 1.0])
	var tr: Array = o.get("trem", [0.0, 0.0])
	var drive: float = o.get("drive", 0.0)
	var hiss: float = o.get("hiss", 0.0)
	var vr: float = TAU * vib[0]
	var vd: float = vib[1]
	var vw: float = vib[2]
	var g0: float = gl[0] - 1.0
	var g1: float = gl[1]
	var nu := det.size()
	var ph := PackedFloat64Array()
	var dt := PackedFloat64Array()
	for u in nu:
		ph.append(TAB * u * 0.37)
		dt.append(det[u])
	var rel := minf(0.12, dur * 0.25)
	var amp := 1.0 / nu
	var step := f * TAB / rate
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var inc := step
		if g0 != 0.0:
			inc *= 1.0 + g0 * exp(-t / g1)
		if vd > 0.0:
			inc *= 1.0 + vd * sin(vr * t) * minf(1.0, t / vw)
		var k := exp(-t / bd)
		var v := 0.0
		for u in nu:
			var p := ph[u] + inc * dt[u]
			if p >= TAB:
				p -= TAB
			ph[u] = p
			var x := int(p) & 2047
			v += td[x] + (tb[x] - td[x]) * k
		v *= amp
		if hiss > 0.0:
			lp += (white[i & 65535] - lp) * 0.35
			v += lp * hiss
		if drive > 0.0:
			v = tanh(v * drive)
		if tr[1] > 0.0:
			v *= 1.0 - tr[1] * (0.5 + 0.5 * sin(TAU * tr[0] * t))
		d[i] = v * (1.0 - exp(-t / a)) * (sus + (1.0 - sus) * exp(-t / dec)) * minf(1.0, (dur - t) / rel)
	return d


## Сумма затухающих синусов: колокол, дерево, железо. parts — [частота, громкость, спад]
static func _ring(dur: float, parts: Array, rate := RATE, attack := 0.001) -> PackedFloat32Array:
	var d := _blank(dur, rate)
	for p in parts:
		var w: float = TAU * p[0] / rate
		var g: float = p[1]
		var k := exp(-1.0 / (rate * float(p[2])))
		for i in mini(d.size(), int(float(p[2]) * 8.0 * rate)):
			d[i] += sin(w * i) * g
			g *= k
	for i in mini(d.size(), int(attack * 6.0 * rate)):
		d[i] *= 1.0 - exp(-i / (attack * rate))
	return d


## Хлопок: падающий тон + шум через двойной фильтр низких частот
func _shot(dur: float, f0: float, f1: float, noise: float, cut: float, amp := 1.0, sharp := 5.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var o := int(f0 * 7.0 + dur * 1000.0)
	var ph := 0.0
	var a := 0.0
	var b := 0.0
	for i in n:
		var k := float(i) / n
		ph += TAU * (f1 + (f0 - f1) * exp(-k * 5.0)) / RATE
		var c := 1.0 - exp(-TAU * cut * (1.0 - 0.75 * k) / RATE)
		a += (white[(o + i) & 65535] - a) * c
		b += (a - b) * c
		d[i] = (sin(ph) * (1.0 - noise * 0.5) + b * 2.2 * noise) * minf(1.0, i / 60.0) * exp(-k * sharp) * amp
	return d


## Шорох с плавающей окраской; swell — где вершина (меньше 1 — раньше)
func _whoosh(dur: float, c0: float, c1: float, swell := 0.7, amp := 1.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var o := int(c0 * 3.0 + c1)
	var a := 0.0
	var b := 0.0
	for i in n:
		var k := float(i) / n
		var c := 1.0 - exp(-TAU * lerpf(c0, c1, k) / RATE)
		a += (white[(o + i) & 65535] - a) * c
		b += (a - b) * c
		d[i] = b * 2.6 * sin(PI * pow(k, swell)) * amp
	return d


## Крошево: много коротких щелчков, густо в начале и редко к концу
func _grains(dur: float, count: int, f0: float, f1: float, seed_: int, amp := 1.0) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var d := _blank(dur + 0.08)
	for q in count:
		var at := pow(r.randf(), 1.8)
		var f := r.randf_range(f0, f1)
		var len_ := int(r.randf_range(0.010, 0.040) * RATE)
		var o := int(at * dur * RATE)
		var g := r.randf_range(0.3, 1.0) * (1.0 - at * 0.75) * amp
		var x := r.randi() & 65535
		for i in len_:
			var e := 1.0 - float(i) / len_
			d[o + i] += (sin(TAU * f * i / RATE) * 0.6 + white[(x + i) & 65535] * 0.4) * e * e * g
	return d


## Полосовой фильтр с плавающей серединой: f — откуда и куда (Гц), q — узость
static func _band(src: PackedFloat32Array, f0: float, f1: float, q: float, rate := RATE) -> PackedFloat32Array:
	var n := src.size()
	var d := PackedFloat32Array()
	d.resize(n)
	var lo := 0.0
	var ba := 0.0
	var damp := 1.0 / q
	# на высоких частотах фильтр идёт двойным шагом, иначе он расходится
	var twice := maxf(f0, f1) > rate * 0.08
	var w := PI / (rate * (2.0 if twice else 1.0))
	for i in n:
		var c := 2.0 * sin(w * lerpf(f0, f1, float(i) / n))
		lo += c * ba
		ba += c * (src[i] - lo - damp * ba)
		if twice:
			lo += c * ba
			ba += c * (src[i] - lo - damp * ba)
		d[i] = ba * damp
	return d


## Рык: пила с расстройкой через две форманты, хриплая дрожь и дыхание
func _roar(dur: float, f0: float, f1: float, m0: float, m1: float, rough: float, breath: float, seed_: int) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var src := PackedFloat32Array()
	src.resize(n)
	var tb := _tab("bright")
	var p0 := 0.0
	var p1 := 0.0
	var jit := 0.0
	for i in n:
		var k := float(i) / n
		jit += (white[(seed_ + i / 90) & 65535] - jit) * 0.02
		var f := lerpf(f0, f1, k) * (1.0 + 0.25 * sin(PI * minf(1.0, k * 2.5))) * (1.0 + jit * 0.35)
		p0 = fmod(p0 + f * TAB / RATE, TAB)
		p1 = fmod(p1 + f * 0.507 * TAB / RATE, TAB)
		var am := 1.0 - rough * (0.5 + 0.5 * sin(TAU * (27.0 + 9.0 * jit) * i / RATE))
		var env := smoothstep(0.0, 0.10, k) * pow(1.0 - k, 0.8)
		src[i] = ((tb[int(p0) & 2047] * 0.7 + tb[int(p1) & 2047]) * am + white[(seed_ * 3 + i) & 65535] * breath) * env
	var a := _band(src, m0, m1, 2.2)
	var b := _band(src, m0 * 2.6, m1 * 2.4, 3.0)
	for i in n:
		a[i] = tanh((a[i] * 1.6 + b[i] * 0.9 + src[i] * 0.25) * 2.2)
	return a


## Эхо: повторы с затуханием, хвост нужно заложить в длину
static func _echo(d: PackedFloat32Array, gap: float, k: float) -> PackedFloat32Array:
	var o := int(gap * RATE)
	for i in range(o, d.size()):
		d[i] += d[i - o] * k
	return d


## Мелодичный сигнал: [частота, начало], с мягким призвуком и эхом
func _seq(notes: Array, dur: float, tail := 0.0) -> PackedFloat32Array:
	var d := _blank(dur + notes[-1][1] + tail)
	for nt in notes:
		var f: float = nt[0]
		_mix(d, _ring(dur, [[f, 0.8, dur * 0.30], [f * 2.0, 0.16, dur * 0.22], [f * 3.0, 0.06, dur * 0.10], [f * 1.004, 0.22, dur * 0.34]], RATE, 0.006), nt[1])
	return _echo(d, 0.17, 0.22) if tail > 0.0 else d


# ------------------------------------------------------------------ эффекты

func _effect(id: String) -> PackedFloat32Array:
	var d: PackedFloat32Array
	match id:
		# интерфейс
		"hover": return _ring(0.10, [[523.0, 0.5, 0.05], [784.0, 0.15, 0.04]], RATE, 0.010)
		"click": return _seq([[392.0, 0.0], [587.0, 0.06]], 0.22)
		"back": return _seq([[440.0, 0.0], [330.0, 0.07]], 0.22)
		"pick": return _mix(_seq([[587.0, 0.0], [880.0, 0.07]], 0.34, 0.15), _ring(0.10, [[2637.0, 0.10, 0.03]]), 0.07)
		"level": return _seq([[392.0, 0.0], [494.0, 0.10], [587.0, 0.20], [784.0, 0.32], [1175.0, 0.46]], 0.9, 0.5)
		"grow": return _seq([[294.0, 0.0], [440.0, 0.08], [587.0, 0.17]], 0.7, 0.35)
		"dawn":
			d = _seq([[294.0, 0.0], [370.0, 0.18], [440.0, 0.36], [587.0, 0.58]], 1.8, 0.5)
			return _mix(d, _note(2.4, 146.8, "warm", "soft", {"a": 0.35, "d": 1.2, "det": [1.0, 1.004]}), 0.0, 0.5)
		"alarm":
			d = _seq([[196.0, 0.0], [185.0, 0.45]], 1.5)
			for i in 2:
				_mix(d, _note(0.9, [98.0, 92.5][i], "brass", "warm", {"a": 0.05, "d": 0.5, "bd": 0.4, "det": [1.0, 1.007], "trem": [9.0, 0.3]}), i * 0.45, 0.7)
			return d
		"note0", "note1", "note2", "note3":
			var f: float = [262.0, 330.0, 392.0, 523.0][int(id[4])]
			return _ring(1.1, [[f, 0.7, 0.35], [f * 2.0, 0.25, 0.28], [f * 3.01, 0.08, 0.15], [f * 1.005, 0.25, 0.40]], RATE, 0.010)
		# шаги: глухой удар и крошки под подошвой
		"step0", "step1", "step2":
			var i := int(id[4])
			d = _mix(_blank(0.12), _shot(0.085, 105.0 + i * 14.0, 60.0, 0.75, 750.0 + i * 120.0), 0.0)
			return _mix(d, _grains(0.05, 5, 700.0, 1900.0, 40 + i, 0.16), 0.012)
		# оружие
		"blaster":
			d = _shot(0.18, 560.0, 190.0, 0.18, 2400.0)
			_mix(d, _shot(0.09, 1120.0, 300.0, 0.3, 4000.0), 0.0, 0.30)
			return _mix(d, _shot(0.12, 130.0, 70.0, 0.1, 500.0), 0.0, 0.45)
		"rifle":
			d = _shot(0.15, 260.0, 95.0, 0.55, 2000.0)
			return _mix(d, _shot(0.03, 900.0, 300.0, 0.9, 6000.0), 0.0, 0.5)
		"shotgun":
			d = _mix(_blank(0.46), _shot(0.34, 170.0, 48.0, 0.85, 1500.0), 0.0)
			_mix(d, _shot(0.06, 700.0, 200.0, 1.0, 6500.0), 0.0, 0.5)
			_mix(d, _ring(0.05, [[620.0, 0.5, 0.012], [1430.0, 0.3, 0.008]]), 0.27, 0.22)
			return _mix(d, _ring(0.05, [[480.0, 0.5, 0.014], [1130.0, 0.3, 0.008]]), 0.36, 0.22)
		"flame":
			d = _shot(0.30, 90.0, 70.0, 1.0, 900.0, 1.0, 4.0)
			for i in d.size():
				d[i] *= 0.65 + 0.35 * white[(i / 160) & 65535]
			return _mix(d, _grains(0.24, 14, 900.0, 2600.0, 21, 0.18), 0.0)
		"zap":
			d = _shot(0.24, 1250.0, 210.0, 0.55, 5200.0)
			for i in d.size():
				d[i] *= 0.35 + 0.65 * absf(white[(i / 70 + 300) & 65535])
			return _mix(d, _shot(0.10, 180.0, 90.0, 0.2, 900.0), 0.0, 0.35)
		"saw":
			d = _shot(0.20, 330.0, 520.0, 0.30, 2600.0)
			return _mix(d, _note(0.18, 165.0, "bright", "saw", {"d": 0.10, "trem": [52.0, 0.7]}), 0.0, 0.35)
		"laser":
			d = _shot(0.13, 420.0, 330.0, 0.05, 1800.0)
			return _mix(d, _ring(0.08, [[1260.0, 0.3, 0.02], [842.0, 0.3, 0.03]]), 0.0, 0.5)
		"rail":
			d = _shot(0.85, 330.0, 44.0, 0.30, 1700.0)
			_mix(d, _shot(0.05, 2400.0, 500.0, 0.8, 8000.0), 0.0, 0.5)
			return _mix(d, _ring(0.7, [[1510.0, 0.4, 0.16], [2270.0, 0.2, 0.10], [756.0, 0.4, 0.20]]), 0.02, 0.18)
		"hit":
			d = _shot(0.09, 230.0, 110.0, 0.6, 1600.0)
			return _mix(d, _shot(0.02, 1400.0, 500.0, 0.8, 7000.0), 0.0, 0.35)
		"die":
			d = _mix(_blank(0.34), _shot(0.26, 200.0, 55.0, 0.55, 900.0), 0.0)
			_mix(d, _band(_whoosh(0.22, 2600.0, 700.0, 0.4), 900.0, 300.0, 2.0), 0.02, 0.7)
			return _mix(d, _grains(0.16, 7, 200.0, 620.0, 33, 0.25), 0.05)
		"boom":
			d = _mix(_blank(1.5), _shot(1.1, 95.0, 30.0, 0.95, 620.0), 0.0)
			_mix(d, _shot(0.10, 400.0, 90.0, 1.0, 5000.0), 0.0, 0.7)
			_mix(d, _shot(1.4, 58.0, 26.0, 0.0, 200.0, 1.0, 4.0), 0.0, 0.6)
			_mix(d, _grains(1.0, 46, 250.0, 1500.0, 5, 0.16), 0.12)
			return _soft(d, 1.3)
		"dash": return _mix(_whoosh(0.34, 500.0, 2100.0, 0.55), _shot(0.12, 160.0, 80.0, 0.3, 700.0), 0.0, 0.35)
		"wave":
			d = _whoosh(0.75, 1300.0, 220.0, 0.45)
			return _mix(d, _shot(0.6, 150.0, 45.0, 0.1, 400.0), 0.0, 0.7)
		"fall":
			d = _whoosh(1.5, 1300.0, 200.0)
			return _mix(d, _note(1.4, 520.0, "sine", "sine", {"a": 0.2, "d": 3.0, "gl": [2.2, 0.9], "vib": [7.0, 0.01, 0.3]}), 0.0, 0.16)
		"dust": return _mix(_shot(0.34, 120.0, 60.0, 0.9, 700.0), _grains(0.22, 14, 500.0, 1700.0, 9, 0.14), 0.02)
		"heart": return _mix(_shot(0.34, 68.0, 42.0, 0.05, 300.0), _shot(0.10, 140.0, 80.0, 0.2, 500.0), 0.0, 0.35)
		"lift": return _lift(5.4)
		# дерево, стены, починка
		"chop":
			d = _mix(_blank(0.34), _ring(0.25, [[176.0, 0.9, 0.050], [412.0, 0.6, 0.030], [860.0, 0.4, 0.016], [1490.0, 0.2, 0.008]]), 0.0)
			_mix(d, _shot(0.05, 500.0, 160.0, 0.9, 4200.0), 0.0, 0.6)
			return _mix(d, _grains(0.18, 9, 900.0, 2600.0, 12, 0.16), 0.03)
		"treefall":
			d = _blank(2.2)
			var r := RandomNumberGenerator.new()
			r.seed = 77
			var at := 0.0
			while at < 0.95:
				# скрип: щелчки волокон всё чаще
				_mix(d, _ring(0.06, [[r.randf_range(240.0, 420.0), 0.8, 0.014], [r.randf_range(700.0, 1300.0), 0.4, 0.007]]), at, 0.12 + at * 0.22)
				at += lerpf(0.12, 0.022, at)
			_mix(d, _whoosh(1.0, 500.0, 3200.0, 1.6), 0.35, 0.45)
			_mix(d, _shot(0.8, 92.0, 36.0, 0.6, 520.0), 1.22, 1.0)
			_mix(d, _ring(0.3, [[131.0, 0.7, 0.07], [303.0, 0.4, 0.04]]), 1.22, 0.6)
			return _mix(d, _grains(0.75, 60, 1200.0, 3600.0, 14, 0.13), 1.24)
		"repair":
			d = _blank(0.85)
			for i in 2:
				_mix(d, _ring(0.4, [[740.0 + i * 130.0, 0.6, 0.06], [1985.0 + i * 220.0, 0.4, 0.04], [3310.0, 0.2, 0.025], [212.0, 0.5, 0.03]]), i * 0.17, 0.7)
			_mix(d, _shot(0.16, 300.0, 200.0, 0.8, 3800.0), 0.17, 0.25)
			return _mix(d, _ring(0.45, [[587.0, 0.5, 0.13], [880.0, 0.35, 0.12]], RATE, 0.02), 0.36, 0.5)
		"gnaw":
			d = _blank(0.42)
			for i in 3:
				_mix(d, _band(_shot(0.09, 240.0, 120.0, 1.0, 4500.0), 1500.0 - i * 260.0, 500.0, 1.6), [0.0, 0.10, 0.23][i], [0.8, 1.0, 0.7][i])
			_mix(d, _roar(0.40, 95.0, 70.0, 420.0, 300.0, 0.7, 0.1, 61), 0.0, 0.30)
			return _mix(d, _grains(0.28, 12, 500.0, 1700.0, 15, 0.2), 0.03)
		"wallbreak":
			d = _mix(_blank(1.25), _shot(0.6, 120.0, 38.0, 0.85, 1100.0), 0.0)
			_mix(d, _shot(0.07, 800.0, 200.0, 1.0, 7000.0), 0.0, 0.6)
			_mix(d, _ring(0.6, [[287.0, 0.5, 0.09], [431.0, 0.4, 0.07], [1022.0, 0.25, 0.05]]), 0.01, 0.35)
			return _mix(d, _grains(1.0, 60, 280.0, 1900.0, 16, 0.32), 0.04)
		# погода и природа
		"bolt":
			d = _blank(1.9)
			for q in [[0.0, 1.0, 0.16], [0.07, 0.6, 0.10], [0.13, 0.8, 0.22]]:
				_mix(d, _shot(q[2], 1900.0, 200.0, 1.0, 9500.0, 1.0, 4.0), q[0], q[1])
			_mix(d, _shot(1.7, 74.0, 30.0, 0.95, 420.0, 1.0, 4.0), 0.10, 1.0)
			_mix(d, _grains(0.5, 40, 1400.0, 5200.0, 17, 0.25), 0.02)
			return _soft(d, 1.4)
		"bubble":
			d = _blank(1.1)
			var r := RandomNumberGenerator.new()
			r.seed = 18
			for i in 13:
				_mix(d, _blip(r.randf_range(0.05, 0.12), r.randf_range(180.0, 620.0), r.randf_range(1.5, 2.4)), pow(r.randf(), 1.3) * 0.9, r.randf_range(0.3, 0.9))
			return _mix(d, _whoosh(1.0, 260.0, 500.0, 0.6), 0.0, 0.5)
		"vent":
			d = _band(_shot(1.4, 60.0, 50.0, 1.0, 9500.0, 1.0, 3.0), 2600.0, 1500.0, 0.8)
			return _mix(d, _shot(0.12, 180.0, 80.0, 0.5, 900.0), 0.0, 0.35)
		"jelly":
			d = _blank(2.6)
			for q in [[330.0, 0.5], [495.0, 0.3], [662.0, 0.16]]:
				_mix(d, _note(2.6, q[0], "sine", "sine", {"a": 0.5, "d": 1.4, "vib": [4.2, 0.012, 0.4], "det": [1.0, 1.006], "trem": [3.1, 0.35]}), 0.0, q[1])
			return d
		"beat":
			d = _mix(_blank(1.0), _shot(0.45, 74.0, 36.0, 0.15, 260.0), 0.0)
			_mix(d, _shot(0.40, 62.0, 32.0, 0.15, 220.0), 0.27, 0.75)
			return _mix(d, _band(_whoosh(0.7, 500.0, 260.0, 0.5), 300.0, 160.0, 2.0), 0.05, 0.6)
		# боссы
		"totem":
			d = _blank(1.4)
			_mix(d, _ring(1.2, [[930.0, 0.5, 0.25], [1417.0, 0.4, 0.20], [2210.0, 0.3, 0.12], [3130.0, 0.2, 0.08], [466.0, 0.4, 0.3]]), 0.0, 0.5)
			_mix(d, _shot(0.25, 260.0, 60.0, 0.8, 3600.0), 0.0, 0.8)
			_mix(d, _note(1.1, 180.0, "warm", "soft", {"gl": [3.0, 0.25], "d": 0.45}), 0.0, 0.45)
			return _mix(d, _grains(0.9, 38, 1800.0, 5200.0, 19, 0.22), 0.03)
		"split":
			d = _blank(1.4)
			var rip := _whoosh(0.75, 900.0, 3400.0, 1.5)
			for i in rip.size():
				rip[i] *= 0.3 + 0.7 * absf(white[(i / 220 + 900) & 65535])
			_mix(d, rip, 0.0, 0.9)
			_mix(d, _shot(0.6, 110.0, 34.0, 0.7, 700.0), 0.58, 1.0)
			for q in [[1.9, 0.7], [0.45, 0.7]]:
				# два голоса расходятся в стороны
				_mix(d, _note(1.2, 150.0 * q[0], "string", "warm", {"a": 0.06, "d": 0.6, "gl": [1.0 / q[0], 0.35], "vib": [6.0, 0.02, 0.2]}), 0.12, 0.42)
			return _mix(d, _grains(0.4, 16, 160.0, 520.0, 22, 0.3), 0.6)
		"dive":
			d = _mix(_blank(1.5), _whoosh(1.1, 2600.0, 160.0, 0.5), 0.0, 0.8)
			_mix(d, _shot(0.9, 140.0, 28.0, 0.5, 420.0, 1.0, 4.0), 0.12, 0.9)
			for i in 6:
				_mix(d, _blip(0.09, 300.0 - i * 24.0, 1.8), 0.65 + i * 0.11, 0.28 - i * 0.03)
			return _mix(d, _grains(0.6, 26, 300.0, 1200.0, 23, 0.2), 0.1)
		"emerge":
			d = _mix(_blank(1.8), _whoosh(0.8, 160.0, 2400.0, 1.9), 0.0, 0.7)
			_mix(d, _shot(1.0, 120.0, 32.0, 0.85, 900.0), 0.62, 1.0)
			_mix(d, _shot(0.10, 600.0, 120.0, 1.0, 5500.0), 0.62, 0.5)
			return _mix(d, _grains(0.9, 50, 300.0, 1800.0, 24, 0.26), 0.66)
		"tug":
			d = _mix(_blank(0.8), _whoosh(0.7, 300.0, 1500.0, 1.8), 0.0, 0.6)
			return _mix(d, _note(0.75, 105.0, "warm", "soft", {"a": 0.02, "d": 0.35, "gl": [2.1, 0.16], "vib": [13.0, 0.09, 0.05]}), 0.0, 0.8)
		"roar0": return _roar(1.7, 92.0, 58.0, 620.0, 330.0, 0.55, 0.35, 101)
		"roar1": return _mix(_roar(1.5, 178.0, 105.0, 1050.0, 520.0, 0.35, 0.7, 202), _shot(0.9, 80.0, 40.0, 0.3, 300.0), 0.0, 0.3)
		"roar2": return _mix(_roar(2.1, 54.0, 40.0, 360.0, 210.0, 0.75, 0.25, 303), _shot(1.8, 48.0, 28.0, 0.6, 240.0, 1.0, 3.0), 0.05, 0.6)
		"roar3":
			d = _roar(1.8, 130.0, 210.0, 700.0, 1500.0, 0.6, 0.25, 404)
			return _mix(d, _note(1.6, 311.0, "string", "warm", {"a": 0.2, "d": 0.8, "gl": [0.6, 0.4], "vib": [7.5, 0.05, 0.1], "det": [1.0, 1.06]}), 0.05, 0.35)
		# корабль и бункеры
		"module":
			d = _mix(_blank(2.1), _note(0.7, 150.0, "square", "warm", {"a": 0.08, "d": 1.2, "gl": [0.5, 0.25], "trem": [31.0, 0.3]}), 0.0, 0.22)
			_mix(d, _shot(0.3, 130.0, 48.0, 0.6, 900.0), 0.66, 1.0)
			_mix(d, _ring(0.5, [[412.0, 0.6, 0.09], [987.0, 0.4, 0.06], [1630.0, 0.2, 0.04]]), 0.66, 0.4)
			_mix(d, _band(_whoosh(0.5, 5000.0, 3000.0, 0.4), 3000.0, 2000.0, 0.8), 0.72, 0.35)
			return _mix(d, _seq([[349.0, 0.0], [440.0, 0.10], [523.0, 0.20], [698.0, 0.30]], 0.7, 0.1), 0.95, 0.42)
		"door":
			d = _mix(_blank(0.95), _band(_whoosh(0.6, 5000.0, 2500.0, 0.35), 2400.0, 1200.0, 0.8), 0.0, 0.8)
			_mix(d, _note(0.5, 98.0, "warm", "soft", {"a": 0.05, "d": 0.5, "gl": [0.6, 0.12]}), 0.05, 0.35)
			_mix(d, _shot(0.20, 130.0, 55.0, 0.5, 900.0), 0.55, 0.9)
			return _mix(d, _ring(0.2, [[330.0, 0.5, 0.04], [790.0, 0.3, 0.025]]), 0.55, 0.35)
		"terminal":
			d = _blank(0.62)
			for i in 5:
				_mix(d, _note(0.06, [880.0, 1175.0, 880.0, 1319.0, 1760.0][i], "square", "soft", {"d": 0.05, "bd": 0.02}), i * 0.075, 0.6)
			return _echo(d, 0.11, 0.25)
		"lever":
			d = _mix(_blank(0.42), _ring(0.12, [[350.0, 0.6, 0.02], [1240.0, 0.4, 0.010], [2300.0, 0.2, 0.006]]), 0.0, 0.6)
			_mix(d, _note(0.12, 210.0, "saw", "warm", {"d": 0.10, "trem": [60.0, 0.8]}), 0.03, 0.15)
			_mix(d, _ring(0.22, [[205.0, 0.9, 0.04], [640.0, 0.5, 0.025], [1710.0, 0.3, 0.012]]), 0.15, 1.0)
			return _mix(d, _shot(0.08, 150.0, 70.0, 0.6, 1800.0), 0.15, 0.6)
	return PackedFloat32Array()


## Мягкий перегруз: хвост ближе к удару, пики округлены
static func _soft(d: PackedFloat32Array, k: float) -> PackedFloat32Array:
	for i in d.size():
		d[i] = tanh(d[i] * k)
	return d


## Пузырь: короткий тон, бегущий вверх
static func _blip(dur: float, f: float, up: float) -> PackedFloat32Array:
	var d := _blank(dur)
	var n := d.size()
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		ph += TAU * f * (1.0 + (up - 1.0) * k * k) / RATE
		d[i] = sin(ph) * minf(1.0, k * 8.0) * (1.0 - k)
	return d


## Лифт: мягкий гул мотора, стук дверей в начале и в конце, тихий «динь» по приезде
static func _lift(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var a := 0.0
	for i in n:
		var t := float(i) / RATE
		a += (r.randf_range(-1, 1) - a) * 0.03
		var env := smoothstep(0.25, 0.7, t) * smoothstep(dur - 0.35, dur - 0.8, t)
		d[i] = (sin(TAU * 58.0 * t) * 0.5 + sin(TAU * 87.4 * t) * 0.25 + a * 1.4) * env * 0.42
	for q in [0.16, dur - 0.42]:
		for i in range(int(q * RATE), n):
			var t: float = float(i) / RATE - q
			d[i] += sin(TAU * (90.0 - 35.0 * minf(1.0, t * 6.0)) * t) * exp(-t * 16.0) * 0.55
	for i in range(int((dur - 0.34) * RATE), n):
		var t := float(i) / RATE - dur + 0.34
		d[i] += sin(TAU * 660.0 * t) * exp(-t * 9.0) * 0.16
	return d


# ------------------------------------------------------------------ инструменты

## [волна, частота дискретизации]
func _voice(id: String) -> Array:
	match id:
		"v_pluck": return [_note(0.85, 440.0, "saw", "sine", {"a": 0.003, "d": 0.24, "bd": 0.045, "det": [1.0, 1.003]}), RATE]
		"v_flute": return [_note(1.5, 440.0, "soft", "soft", {"a": 0.07, "d": 0.9, "s": 0.2, "vib": [5.0, 0.007, 0.5], "hiss": 0.10}), RATE]
		"v_bell": return [_ring(3.0, [[440.0, 1.0, 0.85], [881.5, 0.28, 0.45], [1323.0, 0.08, 0.18], [441.3, 0.3, 1.0]], RATE, 0.008), RATE]
		"v_glass": return [_ring(3.2, [[880.0, 0.8, 0.9], [883.0, 0.4, 1.0], [2429.0, 0.22, 0.35], [4760.0, 0.08, 0.12]], RATE, 0.004), RATE]
		"v_ting": return [_ring(0.8, [[880.0, 0.8, 0.16], [884.0, 0.4, 0.18], [2429.0, 0.25, 0.08], [4760.0, 0.10, 0.03]], RATE, 0.003), RATE]
		"v_bass": return [_note(1.9, 110.0, "warm", "soft", {"a": 0.02, "d": 0.7, "bd": 0.25, "rate": LOW}), LOW]
		"v_pulse": return [_note(0.55, 110.0, "saw", "warm", {"a": 0.008, "d": 0.20, "bd": 0.09, "det": [1.0, 1.005], "rate": LOW}), LOW]
		"v_sub": return [_note(2.6, 55.0, "warm", "soft", {"a": 0.05, "d": 1.1, "bd": 0.5, "rate": LOW}), LOW]
		"v_dist": return [_note(0.48, 55.0, "bright", "saw", {"a": 0.004, "d": 0.26, "bd": 0.10, "det": [1.0, 1.008], "drive": 2.6, "rate": LOW}), LOW]
		"v_sync": return [_note(0.42, 55.0, "bright", "warm", {"a": 0.004, "d": 0.20, "bd": 0.07, "det": [1.0, 2.004, 1.006], "drive": 1.6, "rate": LOW}), LOW]
		"v_horn": return [_note(1.7, 220.0, "brass", "warm", {"a": 0.06, "d": 0.9, "s": 0.15, "bd": 0.7, "det": [1.0, 1.006, 0.995], "vib": [4.6, 0.005, 0.7], "gl": [0.97, 0.05]}), RATE]
		"v_wob": return [_note(0.75, 440.0, "reed", "sine", {"a": 0.006, "d": 0.24, "bd": 0.09, "gl": [0.72, 0.045], "vib": [8.0, 0.025, 0.12]}), RATE]
		"v_ther": return [_note(2.0, 440.0, "oo", "sine", {"a": 0.12, "d": 1.3, "s": 0.2, "bd": 1.5, "vib": [5.6, 0.018, 0.4], "gl": [0.90, 0.09]}), RATE]
		"v_zap": return [_note(0.42, 440.0, "bright", "soft", {"a": 0.002, "d": 0.12, "bd": 0.05, "det": [1.0, 1.007]}), RATE]
		"v_lead": return [_note(1.4, 440.0, "square", "warm", {"a": 0.02, "d": 0.8, "s": 0.15, "bd": 0.4, "det": [1.0, 1.006], "vib": [5.5, 0.008, 0.4]}), RATE]
		"v_whale": return [_note(3.6, 220.0, "oo", "sine", {"a": 0.45, "d": 1.8, "bd": 1.4, "gl": [0.70, 0.45], "vib": [3.1, 0.022, 1.2], "det": [1.0, 1.004], "rate": LOW}), LOW]
		"v_sonar":
			var d := _mix(_blank(2.4), _ring(1.2, [[880.0, 1.0, 0.22], [1761.0, 0.12, 0.10]], RATE, 0.005), 0.0)
			return [_echo(d, 0.46, 0.42), RATE]
		"v_cello": return [_note(2.0, 220.0, "string", "warm", {"a": 0.10, "d": 1.2, "s": 0.2, "bd": 0.9, "det": [1.0, 1.005], "vib": [5.2, 0.010, 0.5], "hiss": 0.05}), RATE]
		"v_gulp": return [_note(0.9, 110.0, "warm", "sine", {"a": 0.012, "d": 0.24, "bd": 0.08, "gl": [1.9, 0.05], "rate": LOW}), LOW]
		"v_ep": return [_mix(_note(1.8, 220.0, "warm", "sine", {"a": 0.004, "d": 0.65, "bd": 0.22, "trem": [4.0, 0.15]}), _ring(0.3, [[3080.0, 0.10, 0.05]]), 0.0), RATE]
		"v_stab": return [_note(0.45, 220.0, "brass", "saw", {"a": 0.006, "d": 0.16, "bd": 0.12, "det": [1.0, 1.009, 0.992], "drive": 1.4}), RATE]
		"v_spic": return [_note(0.32, 220.0, "string", "warm", {"a": 0.008, "d": 0.10, "bd": 0.10, "det": [1.0, 1.008], "hiss": 0.10}), RATE]
		"v_clank": return [_ring(1.3, [[440.0, 0.5, 0.22], [1167.0, 0.4, 0.16], [1893.0, 0.25, 0.10], [2611.0, 0.15, 0.06], [157.0, 0.4, 0.10]]), RATE]
	push_error("нет голоса " + id)
	return [_blank(0.1), LOW]


## Подклад — петля в 4 секунды. Все волны укладываются в неё целое число раз, поэтому шва нет
func _pad(id: String) -> PackedFloat32Array:
	# [яркая, глухая, сдвиги в четвертях герца, дыхание, дрожь высоты (циклы, глубина), доп. голоса [кратность, громкость]]
	var q: Array = {
		"p_warm": ["warm", "soft", [0, 3, -2], 0.25, [3, 2.0], [[0.5, 0.35]]],
		"p_ice": ["reed", "sine", [0, 2, -3], 0.45, [2, 2.0], [[2.0, 0.40], [4.0, 0.16], [6.0, 0.06]]],
		"p_dark": ["brass", "warm", [0, 4, -5], 0.35, [2, 3.0], [[0.5, 0.60]]],
		"p_choir": ["ah", "oo", [0, 5, -4], 0.30, [21, 14.0], [[2.0, 0.12]]],
		"p_saw": ["bright", "saw", [0, 5, -6], 0.20, [4, 2.0], [[2.0, 0.20]]],
		"p_deep": ["warm", "sine", [0, 1, -2], 0.60, [1, 10.0], [[0.5, 0.80]]],
		"p_flesh": ["string", "warm", [0, 9, -7], 0.45, [25, 5.0], [[0.5, 0.30]]],
	}[id]
	var rate := RATE if id == "p_ice" else LOW
	var n := 4 * rate
	var d := PackedFloat32Array()
	d.resize(n)
	var tb := _tab(q[0])
	var td := _tab(q[1])
	var parts := []
	for s in q[2]:
		parts.append([880.0 + s, 1.0])
	for x in q[5]:
		parts.append([880.0 * x[0] + 1.0, x[1]])
	for u in parts.size():
		var cyc: float = parts[u][0] * TAB / n
		var g: float = parts[u][1]
		var vd: float = q[4][1] * TAB / TAU / 40.0
		var vw: float = TAU * q[4][0] / n
		var lw := TAU * (1 + u % 3) / n
		var bw := TAU / n
		var o := 377.0 * u + TAB
		for i in n:
			var x := int(cyc * i + o + vd * sin(vw * i + u)) & 2047
			var k := 0.5 + 0.5 * sin(bw * i + u * 1.7)
			d[i] += (td[x] + (tb[x] - td[x]) * k) * g * (1.0 - q[3] * (0.5 + 0.5 * sin(lw * i + u * 2.1)))
	return d


## Прежний долгий пэд с нарастанием и спадом
func _old_pad() -> PackedFloat32Array:
	return _note(7.5, 220.0, "warm", "soft", {"a": 0.9, "d": 5.0, "det": [1.0, 1.004, 0.996], "rate": LOW})


# ------------------------------------------------------------------ ударные

func _hit(id: String) -> PackedFloat32Array:
	if hits.has(id):
		return hits[id]
	var d: PackedFloat32Array
	match id:
		"kick": d = _mix(_shot(0.30, 150.0, 44.0, 0.05, 900.0, 1.0, 6.0), _shot(0.02, 900.0, 300.0, 0.8, 5000.0), 0.0, 0.35)
		"heavy": d = _soft(_mix(_shot(0.70, 105.0, 34.0, 0.35, 500.0), _shot(0.04, 500.0, 160.0, 0.9, 3000.0), 0.0, 0.4), 1.5)
		"soft": d = _shot(0.34, 92.0, 46.0, 0.12, 400.0, 0.8)
		"snare": d = _mix(_shot(0.22, 260.0, 165.0, 0.25, 2000.0, 0.7), _band(_shot(0.24, 100.0, 90.0, 1.0, 9500.0), 2600.0, 1900.0, 0.7), 0.0, 0.9)
		"clap":
			d = _blank(0.26)
			for i in 3:
				_mix(d, _band(_shot([0.03, 0.03, 0.20][i], 90.0, 80.0, 1.0, 9500.0), 1700.0, 1400.0, 1.0), i * 0.013, 0.9)
		"hat": d = _band(_shot(0.07, 90.0, 80.0, 1.0, 10000.0), 5000.0, 5200.0, 0.8)
		"shaker": d = _band(_whoosh(0.10, 9000.0, 9500.0, 0.6), 4300.0, 4700.0, 1.0)
		"tick": d = _ring(0.06, [[2350.0, 0.6, 0.010], [3900.0, 0.4, 0.006]])
		"wood": d = _ring(0.16, [[523.0, 0.9, 0.030], [1330.0, 0.4, 0.014], [2080.0, 0.2, 0.007]])
		"tomlo": d = _mix(_shot(0.42, 135.0, 72.0, 0.18, 900.0), _shot(0.03, 420.0, 200.0, 0.7, 3000.0), 0.0, 0.3)
		"tomhi": d = _mix(_shot(0.34, 215.0, 118.0, 0.18, 1100.0), _shot(0.03, 520.0, 240.0, 0.7, 3000.0), 0.0, 0.3)
		"clank": d = _ring(0.5, [[392.0, 0.5, 0.10], [1043.0, 0.4, 0.08], [1691.0, 0.3, 0.05], [2790.0, 0.2, 0.03]])
		"heart": d = _mix(_shot(0.40, 76.0, 40.0, 0.10, 260.0), _shot(0.09, 150.0, 80.0, 0.3, 600.0), 0.0, 0.3)
		"crash": d = _band(_shot(1.1, 90.0, 80.0, 1.0, 10000.0, 1.0, 4.0), 4600.0, 3400.0, 0.6)
	var top := 0.0001
	for v in d:
		top = maxf(top, absf(v))
	for i in d.size():
		d[i] /= top
	hits[id] = d
	return d


const LEVEL := {"kick": 0.85, "heavy": 1.0, "soft": 0.75, "snare": 0.60, "clap": 0.50, "hat": 0.20, "shaker": 0.24, "tick": 0.15, "wood": 0.32, "tomlo": 0.65, "tomhi": 0.55, "clank": 0.22, "heart": 1.0}

## Такт ударных одной записью, чтобы доли стояли ровно. _f — такт со сбивкой в конце части
func _drums(id: String) -> AudioStreamWAV:
	var fill := id.ends_with("_f")
	var sp: Dictionary = Score.DRUMS[id.trim_prefix("dr_").trim_suffix("_f")]
	var t: float = sp.t
	var n: int = sp.values()[1].length()
	var loud: bool = sp.has("snare") or sp.has("clap")
	var d := _blank(n * t + 0.7)
	for p in sp:
		if p == "t":
			continue
		for i in n:
			var g: float = {"x": 1.0, "o": 0.6, "i": 0.35}.get(sp[p][i], 0.0)
			if g > 0.0 and not (fill and i >= n - 4 and p != "kick"):
				_mix(d, _hit(p), i * t, g * LEVEL[p])
	if fill:
		var roll: Array = [["tomhi", 0.7], ["tomhi", 0.8], ["tomlo", 0.85], ["tomlo", 1.0]] if loud or sp.has("tomlo") else [["wood", 0.3], ["wood", 0.2], ["soft", 0.5], ["soft", 0.4]]
		for i in 4:
			_mix(d, _hit(roll[i][0]), (n - 4 + i) * t, roll[i][1] * 0.8)
		if loud:
			_mix(d, _hit("crash"), 0.0, 0.22)
	return _wav(_soft(d, 1.1), RATE, 0.8, false, PRE)


# ------------------------------------------------------------------ воздух

## Петля шума: две ступени низких частот, минус совсем низ, концы сведены внахлёст
func _hum(dur: float, cut: float, low: float, o: int, rate: int) -> PackedFloat32Array:
	var n := int(dur * rate)
	var x := int(0.8 * rate)
	var a := 0.0
	var b := 0.0
	var l := 0.0
	var c := 1.0 - exp(-TAU * cut / rate)
	var cl := 1.0 - exp(-TAU * low / rate)
	var raw := PackedFloat32Array()
	raw.resize(n + x)
	# шаг 3 по таблице шума: длинные петли не повторяют один и тот же кусок
	for i in n + x:
		a += (white[(o + i * 3 + i / 65536) & 65535] - a) * c
		b += (a - b) * c
		l += (b - l) * cl
		raw[i] = b - l
	return _seam(raw, x)


## Свести конец петли с началом: лишние x отсчётов уходят внахлёст
static func _seam(raw: PackedFloat32Array, x: int) -> PackedFloat32Array:
	var n := raw.size() - x
	for i in x:
		var k := float(i) / x
		raw[i] = raw[i] * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
	raw.resize(n)
	return raw


## Средняя громкость к единице, чтобы слои складывались предсказуемо
static func _level(d: PackedFloat32Array, to := 1.0) -> PackedFloat32Array:
	var s := 0.0
	for v in d:
		s += v * v
	var g := to / sqrt(maxf(1e-9, s / d.size()))
	for i in d.size():
		d[i] *= g
	return d


## Дыхание: громкость ходит целыми волнами за петлю. waves — [циклы, глубина, сдвиг]
static func _sway(d: PackedFloat32Array, waves: Array) -> PackedFloat32Array:
	var n := d.size()
	for i in n:
		var g := 1.0
		for w in waves:
			g *= 1.0 - w[1] * (0.5 + 0.5 * sin(TAU * w[0] * i / n + w[2]))
		d[i] *= g
	return d


## Свист ветра: узкая полоса, середина плывёт (целое число волн за петлю)
func _whistle(dur: float, f: float, spread: float, cyc: int, q: float, o: int, rate: int) -> PackedFloat32Array:
	var n := int(dur * rate)
	var x := int(0.8 * rate)
	var raw := PackedFloat32Array()
	raw.resize(n + x)
	var lo := 0.0
	var ba := 0.0
	for i in n + x:
		var c := 2.0 * sin(PI * (f + spread * sin(TAU * cyc * i / n) + spread * 0.4 * sin(TAU * (cyc * 2 + 1) * i / n + 1.0)) / rate)
		lo += c * ba
		ba += c * (white[(o + i * 3) & 65535] - lo - ba / q)
		raw[i] = ba
	return _level(_seam(raw, x))


## Ровный гул: частоты подогнаны под целое число волн за петлю. parts — [частота, громкость]
static func _drone(dur: float, parts: Array, rate: int) -> PackedFloat32Array:
	var d := _blank(dur, rate)
	var n := d.size()
	for p in parts:
		var w := TAU * roundf(p[0] * dur) / n
		var lw := TAU * (1 + int(p[0]) % 3) / n
		for i in n:
			d[i] += sin(w * i) * p[1] * (0.8 + 0.2 * sin(lw * i))
	return d


## [волна, частота дискретизации, пик]
func _air(id: String) -> Array:
	var d: PackedFloat32Array
	var r := RandomNumberGenerator.new()
	r.seed = id.hash()
	match id:
		"air0":
			# лес: ветер в кронах, листва, далёкие сверчки
			d = _sway(_level(_hum(10.0, 520.0, 60.0, 11, RATE)), [[1, 0.45, 0.0], [3, 0.25, 1.0]])
			_mix(d, _sway(_level(_hum(10.0, 6000.0, 1800.0, 500, RATE)), [[2, 0.8, 2.0], [5, 0.5, 0.0]]), 0.0, 0.22)
			for q in 9:
				var f := r.randf_range(3300.0, 3900.0)
				var at := r.randf() * 10.0
				for i in 5:
					_mix(d, _ring(0.05, [[f, 0.16, 0.012]], RATE, 0.004), fmod(at + i * 0.055, 10.0), r.randf_range(0.5, 1.0), RATE, true)
			return [d, RATE, 0.42]
		"air1":
			# лёд: широкий ветер и два тонких свиста
			d = _sway(_level(_hum(10.0, 900.0, 120.0, 21, RATE)), [[1, 0.55, 0.0], [3, 0.35, 0.7]])
			_mix(d, _sway(_whistle(10.0, 760.0, 210.0, 1, 16.0, 40, RATE), [[1, 0.8, 1.0], [2, 0.4, 0.0]]), 0.0, 0.40)
			return [_mix(d, _sway(_whistle(10.0, 1480.0, 330.0, 2, 22.0, 900, RATE), [[2, 0.95, 3.0]]), 0.0, 0.16), RATE, 0.50]
		"air2":
			# вулкан: гул недр и треск
			d = _sway(_level(_hum(9.0, 150.0, 22.0, 31, RATE)), [[1, 0.35, 0.0], [4, 0.2, 0.5]])
			_mix(d, _level(_drone(9.0, [[41.0, 1.0], [55.3, 0.6], [82.0, 0.3]], RATE)), 0.0, 0.45)
			for q in 40:
				_mix(d, _ring(0.03, [[r.randf_range(700.0, 2600.0), 1.0, 0.004]]), r.randf() * 9.0, r.randf_range(0.2, 0.9), RATE, true)
			return [d, RATE, 0.62]
		"air3":
			# споры: тёплый гул, шёпот, поющие шляпки
			d = _sway(_level(_hum(10.0, 330.0, 50.0, 41, RATE)), [[2, 0.6, 0.0]])
			_mix(d, _sway(_whistle(10.0, 540.0, 90.0, 3, 9.0, 77, RATE), [[3, 0.9, 0.0]]), 0.0, 0.28)
			for q in 7:
				var f: float = [349.0, 392.0, 440.0, 494.0, 523.0][r.randi() % 5]
				_mix(d, _note(1.6, f, "oo", "sine", {"a": 0.35, "d": 0.7, "vib": [5.0, 0.02, 0.3]}), r.randf() * 10.0, 0.28, RATE, true)
			return [d, RATE, 0.45]
		"air4":
			# гроза: ливень по стеклу, порывы, далёкий гром
			d = _sway(_level(_hum(10.0, 7500.0, 900.0, 51, RATE)), [[1, 0.35, 0.0], [3, 0.2, 2.0]])
			_mix(d, _sway(_level(_hum(10.0, 420.0, 50.0, 700, RATE)), [[2, 0.6, 1.0]]), 0.0, 0.9)
			for q in 130:
				_mix(d, _ring(0.02, [[r.randf_range(1500.0, 4200.0), 1.0, 0.003]]), r.randf() * 10.0, r.randf_range(0.3, 1.1), RATE, true)
			_mix(d, _shot(3.4, 60.0, 36.0, 1.0, 190.0, 1.0, 3.0), 2.5, 5.0, RATE, true)
			return [d, RATE, 0.50]
		"air5":
			# глубина: давление воды, стон, пузыри
			d = _sway(_level(_hum(10.0, 140.0, 20.0, 61, LOW)), [[1, 0.5, 0.0], [2, 0.3, 1.0]])
			_mix(d, _sway(_level(_drone(10.0, [[48.0, 1.0], [72.4, 0.5], [97.0, 0.3], [145.0, 0.12]], LOW)), [[2, 0.6, 0.0]]), 0.0, 0.55)
			for q in 14:
				# пузыри считаны на полной частоте, поэтому здесь они вдвое ниже
				_mix(d, _blip(r.randf_range(0.04, 0.10), r.randf_range(500.0, 1500.0), 1.9), r.randf() * 10.0, r.randf_range(0.2, 0.7), LOW, true)
			return [d, LOW, 0.62]
		"air6":
			# живая планета: четыре вдоха и выдоха за петлю, под ними сердце
			d = _hum(9.6, 520.0, 90.0, 71, LOW)
			var n := d.size()
			_level(d)
			for i in n:
				var k := fmod(4.0 * i / n, 1.0)
				d[i] *= 0.12 + (pow(sin(PI * k / 0.45), 2.0) * 0.55 if k < 0.45 else pow(sin(PI * (k - 0.45) / 0.55), 2.0))
			_mix(d, _level(_hum(9.6, 110.0, 20.0, 300, LOW)), 0.0, 0.5)
			var thump := _drone(0.5, [[50.0, 1.0]], LOW)
			for i in thump.size():
				thump[i] *= exp(-i / (0.09 * LOW)) * minf(1.0, i / 60.0)
			for q in 8:
				_mix(d, thump, q * 1.2, 2.2, LOW, true)
				_mix(d, thump, q * 1.2 + 0.30, 1.5, LOW, true)
			return [d, LOW, 0.62]
		"airb":
			# бункер: вентиляция и лампы
			d = _sway(_level(_hum(9.0, 130.0, 25.0, 81, LOW)), [[1, 0.2, 0.0]])
			_mix(d, _level(_drone(9.0, [[50.0, 1.0], [100.0, 0.5], [150.0, 0.15], [300.0, 0.06]], LOW)), 0.0, 0.40)
			return [_mix(d, _sway(_whistle(9.0, 420.0, 60.0, 2, 10.0, 90, LOW), [[1, 0.9, 0.0]]), 0.0, 0.14), LOW, 0.50]
		"air_ship":
			# корабль: ровный двигатель, воздух в трубах
			d = _level(_drone(8.0, [[55.0, 1.0], [55.5, 0.6], [110.0, 0.45], [164.8, 0.18], [220.3, 0.08]], LOW))
			_mix(d, _sway(_level(_hum(8.0, 260.0, 40.0, 95, LOW)), [[2, 0.3, 0.0]]), 0.0, 0.55)
			return [_mix(d, _level(_hum(8.0, 3200.0, 900.0, 99, LOW)), 0.0, 0.07), LOW, 0.42]
		"rocket":
			d = _level(_hum(4.0, 260.0, 25.0, 101, RATE))
			_mix(d, _sway(_level(_hum(4.0, 3000.0, 500.0, 333, RATE)), [[7, 0.5, 0.0], [11, 0.4, 1.0]]), 0.0, 0.35)
			_mix(d, _level(_drone(4.0, [[34.0, 1.0], [47.0, 0.7], [68.0, 0.4]], RATE)), 0.0, 0.6)
			for q in 50:
				_mix(d, _ring(0.03, [[r.randf_range(250.0, 1100.0), 1.0, 0.006]]), r.randf() * 4.0, r.randf_range(0.3, 1.3), RATE, true)
			return [d, RATE, 0.85]
	return [_blank(1.0, LOW), LOW, 0.1]


func _extra(id: String) -> PackedFloat32Array:
	var d: PackedFloat32Array
	match id:
		"chirp":
			d = _blank(1.0)
			for i in 4:
				_mix(d, _blip(0.09, 1700.0 + 260.0 * (i % 2), 1.35), i * 0.14, 0.8 - i * 0.12)
			return _echo(d, 0.21, 0.25)
		"gust": return _band(_whoosh(3.2, 500.0, 1100.0, 0.8), 420.0, 900.0, 3.0)
		"lavapop":
			d = _mix(_blank(0.7), _shot(0.4, 130.0, 50.0, 0.5, 600.0), 0.0)
			_mix(d, _blip(0.10, 120.0, 2.2), 0.02, 0.8)
			return _mix(d, _grains(0.4, 14, 500.0, 1700.0, 27, 0.2), 0.08)
		"spore": return _echo(_mix(_blank(1.6), _note(0.9, 523.0, "oo", "sine", {"a": 0.06, "d": 0.35, "gl": [0.8, 0.10], "vib": [7.0, 0.03, 0.1]}), 0.0), 0.33, 0.35)
		"thunder":
			d = _mix(_blank(4.2), _shot(3.8, 62.0, 30.0, 1.0, 260.0, 1.0, 3.5), 0.1)
			for q in [[0.0, 0.5], [0.55, 0.8], [1.3, 0.5]]:
				_mix(d, _shot(1.2, 80.0, 34.0, 1.0, 420.0), q[0], q[1])
			return d
		"whalefar":
			d = _mix(_blank(4.6), _note(2.8, 150.0, "oo", "sine", {"a": 0.4, "d": 1.5, "bd": 1.0, "gl": [1.7, 0.6], "vib": [2.6, 0.03, 0.6]}), 0.0)
			return _echo(d, 0.7, 0.35)
		"gulp":
			d = _mix(_blank(0.8), _note(0.6, 70.0, "warm", "sine", {"a": 0.02, "d": 0.2, "gl": [2.6, 0.07]}), 0.0)
			return _mix(d, _band(_whoosh(0.35, 700.0, 260.0, 0.5), 380.0, 180.0, 2.5), 0.10, 0.8)
		"drip": return _echo(_mix(_blank(1.0), _blip(0.045, 900.0, 1.6), 0.0), 0.19, 0.4)
		"creak":
			d = _band(_note(1.3, 74.0, "bright", "saw", {"a": 0.15, "d": 0.6, "bd": 0.6, "gl": [0.8, 0.4], "trem": [23.0, 0.8]}), 520.0, 760.0, 4.0)
			return _mix(d, _ring(0.4, [[233.0, 0.5, 0.08]]), 0.9, 0.15)
	return PackedFloat32Array()
