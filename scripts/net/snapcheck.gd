class_name SnapCheck
extends RefCounted
## Проверка снимка мира, пришедшего по сети. Номер оружия, врага или зоны вне таблиц уронил бы игру,
## поэтому кривой снимок отбрасываем целиком: через 1/30 секунды придёт следующий.


static func ok(s, zones: int) -> bool:
	if not (s is Dictionary and s.get("pl") is Array and s.get("tm") is Array and s.get("cp") is Dictionary and s.get("fx") is Array):
		return false
	if s.tm.size() != 10 or not s.tm.all(_num) or s.pl.is_empty() or s.pl.size() > 4 or s.fx.size() > 2000 or not _num(s.get("dk")):
		return false
	for p in s.pl:
		if not _player(p, zones):
			return false
	if not _list(s.get("en"), 8, 3000, 0, Defs.ENEMIES.size(), zones) or not _list(s.get("bu"), 6, 6000, 0, 64, zones):
		return false
	if s.has("it") and not _list(s.it, 4, 6000, 0, Defs.ITEM_NAMES.size(), zones):
		return false
	if s.has("st") and not _list(s.st, 7, 3000, 0, 3, zones):
		return false
	if s.has("ev") and not _list(s.ev, 6, 400, 0, Happen.NAMES.size(), zones):
		return false
	if s.has("fg") and not _forges(s.fg, zones):
		return false
	if s.has("gr") and not (s.gr is PackedByteArray and s.gr.size() % 3 == 0 and s.gr.size() <= 3000):
		return false
	if s.has("me") and not (s.me is Array and s.me.size() == 3 and s.me.all(_num)):
		return false
	var c: Dictionary = s.cp
	for k in ["st", "pa", "fu", "pr", "hp", "cd", "pl", "we"]:
		if not _num(c.get(k)):
			return false
	if int(c.pl) < 0 or int(c.pl) >= Defs.PLANETS.size() or not (c.get("q") is Dictionary) or not (c.get("mk") is PackedFloat32Array) or c.mk.size() % 3 != 0 or c.mk.size() > 600:
		return false
	if not (c.q.get("tx") is String) or c.q.tx.length() > 200 or not _plain(c.q, 0):
		return false
	if c.has("sh") and not (c.sh is PackedFloat32Array and c.sh.size() == Ship.S_SIZE and _finite(c.sh) and int(c.sh[Ship.S_BI]) < 7):
		return false
	for k in ["ob", "wk"]:
		if c.q.has(k) and not (c.q[k] is PackedFloat32Array and c.q[k].size() % (4 if k == "ob" else 2) == 0 and _finite(c.q[k])):
			return false
	for e in s.fx:
		if not (e is Dictionary and e.get("type") is String) or not _plain(e, 0):
			return false
		for k in ["x", "y", "z", "x1", "y1", "r", "l", "a", "k", "t", "w", "by", "pid"]:
			if e.has(k) and not _num(e[k]):
				return false
		if e.type == "loot" and (not _num(e.get("k")) or int(e.k) < 0 or int(e.k) >= Defs.ITEM_NAMES.size()):
			return false
		if e.type == "ping" and not (_num(e.get("by")) and _num(e.get("x")) and _num(e.get("y")) and _num(e.get("z"))):
			return false
		# лужу гость закрашивает по клеточке: огромный радиус подвесил бы игру
		if e.type == "acid" and not (_num(e.get("r")) and _num(e.get("l")) and _num(e.get("x")) and _num(e.get("y")) and e.r > 0.0 and e.r <= 12.0 and e.l <= 60.0):
			return false
		if e.type == "forge" and not (e.get("s") is String and _num(e.get("x")) and _num(e.get("y"))):
			return false
		if e.type == "zap" and not (e.get("p") is PackedFloat32Array and _finite(e.p)):
			return false
	return true


static func _forges(a, zones: int) -> bool:
	if not (a is PackedFloat32Array) or a.size() % Forge.N != 0 or a.size() > 64 * Forge.N or not _finite(a):
		return false
	for i in range(0, a.size(), Forge.N):
		if int(a[i]) < 1 or int(a[i]) >= zones or int(a[i + 1]) < 0 or int(a[i + 1]) > Forge.DONE or int(a[i + 2]) < -1 or int(a[i + 2]) >= Defs.WEAPONS.size() or int(a[i + 9]) < 0 or int(a[i + 9]) > 16:
			return false
		var work := int(a[i + 1]) == Forge.WORK
		if int(a[i + 6]) < (0 if work else -1) or int(a[i + 6]) > 2 or (int(a[i + 1]) != Forge.IDLE and int(a[i + 2]) < 0) or a[i + 3] < 0.0 or a[i + 3] > 255.0:
			return false
	return true


static func _num(v) -> bool:
	return v is int or v is bool or (v is float and is_finite(v))


static func _finite(a: PackedFloat32Array) -> bool:
	for v in a:
		if not is_finite(v):
			return false
	return true


## Только простые значения: числа, короткие строки, упакованные массивы, неглубокая вложенность
static func _plain(v, depth: int) -> bool:
	if v is String or v is StringName:
		return v.length() <= 400
	if v is PackedFloat32Array or v is PackedInt32Array or v is PackedByteArray:
		return v.size() <= 4000
	if v is Vector2 or v is Vector2i or v is Color:
		return true
	if depth > 4:
		return false
	if v is Array:
		return v.size() <= 500 and v.all(func(x): return _plain(x, depth + 1))
	if v is Dictionary:
		return v.size() <= 60 and v.values().all(func(x): return _plain(x, depth + 1))
	return _num(v)


static func _list(a, n: int, top: int, kind_at: int, kinds: int, zones: int) -> bool:
	if not (a is PackedFloat32Array) or a.size() % n != 0 or a.size() > top * n or not _finite(a):
		return false
	for i in range(0, a.size(), n):
		if int(a[i + kind_at]) < 0 or int(a[i + kind_at]) >= kinds or int(a[i + 3]) < 0 or int(a[i + 3]) >= zones or absf(a[i + 1]) > 2000.0 or absf(a[i + 2]) > 2000.0:
			return false
	return true


static func _player(p, zones: int) -> bool:
	if not (p is Array) or p.size() != Defs.P_SIZE:
		return false
	for i in p.size():
		if i == Defs.P_NAME:
			if not (p[i] is String) or p[i].length() > 24:
				return false
		elif i == Defs.P_SK or i == Defs.P_FX:
			if not (p[i] is PackedByteArray) or p[i].size() != (Defs.SKILLS.size() if i == Defs.P_SK else Defs.STATUS.size()):
				return false
		elif i == Defs.P_BAG:
			var b = p[i]
			if not (b is PackedInt32Array) or b.size() % 3 != 0 or b.size() > Defs.BAG_MAX * 3:
				return false
			for k in range(0, b.size(), 3):
				if b[k] < -1 or b[k] >= Defs.ITEM_NAMES.size():
					return false
		elif i == Defs.P_UP:
			if not (p[i] is PackedByteArray) or p[i].size() != Defs.WEAPONS.size():
				return false
		elif not _num(p[i]):
			return false
	for i in Defs.SLOTS:
		if Defs.slot_weapon(int(p[Defs.P_WM]), i) >= Defs.WEAPONS.size():
			return false
	return int(p[Defs.P_Z]) >= 0 and int(p[Defs.P_Z]) < zones and int(p[Defs.P_W]) >= 0 and int(p[Defs.P_W]) < Defs.WEAPONS.size() \
		and int(p[Defs.P_CUR]) >= 0 and int(p[Defs.P_CUR]) < Defs.SLOTS and int(p[Defs.P_ST]) >= 0 and int(p[Defs.P_ST]) <= 2 \
		and int(p[Defs.P_LVL]) >= 0 and int(p[Defs.P_LVL]) < 10000 and absf(p[Defs.P_X]) < 2000.0 and absf(p[Defs.P_Y]) < 2000.0 and float(p[Defs.P_MHP]) > 0.0 and float(p[Defs.P_MBAT]) > 0.0 \
		and int(p[Defs.P_HELM]) >= 0 and int(p[Defs.P_HELM]) < Defs.HELMETS.size()
