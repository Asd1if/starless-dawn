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


func walkable(x: int, y: int) -> bool:
	return inb(x, y) and (Defs.TILES[t[y * w + x]][3] & Defs.F_SOLID) == 0
