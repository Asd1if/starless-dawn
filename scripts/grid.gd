class_name Grid
extends RefCounted
## Прямоугольная карта тайлов.

var w: int
var h: int
var t: PackedByteArray


func _init(w_: int, h_: int, fill: int = 0) -> void:
	w = w_
	h = h_
	t = PackedByteArray()
	t.resize(w * h)
	t.fill(fill)


func inb(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return Defs.T.ROCK
	return t[y * w + x]


func put(x: int, y: int, v: int) -> void:
	if inb(x, y):
		t[y * w + x] = v


func flags(x: int, y: int) -> int:
	return Defs.TILES[at(x, y)][3]


## Клетки, куда можно дойти пешком от s: 1 — можно
func reach(s: Vector2i) -> PackedByteArray:
	var ok := PackedByteArray()
	ok.resize(w * h)
	var st := PackedInt32Array([s.y * w + s.x])
	ok[st[0]] = 1
	var i := 0
	while i < st.size():
		var c := st[i]
		i += 1
		for d in [1, -1, w, -w]:
			var n: int = c + d
			if n >= 0 and n < ok.size() and ok[n] == 0 and walkable(n % w, n / w):
				ok[n] = 1
				st.append(n)
	return ok


func walkable(x: int, y: int) -> bool:
	return inb(x, y) and (Defs.TILES[t[y * w + x]][3] & Defs.F_SOLID) == 0
