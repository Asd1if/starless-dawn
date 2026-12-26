class_name FpSkin
## Материалы 3D-вида: текстуры и превращение гладких игрушечных материалов в настоящие.

const NAMES := ["plain", "concrete", "paint", "steel", "rock", "bark", "leaf", "cloth", "flesh", "dirt", "grass", "gravel", "snow", "floor", "wood", "ice"]
const PLAIN := 0
const CONCRETE := 1
const PAINT := 2
const STEEL := 3
const FLESH := 8
# материалы моделей из Blender -> какая это поверхность: [номер, частота рисунка, металл, блеск]
const BY_NAME := {"cream": [7, 1.0, 0.0, 1.0], "cream_d": [7, 1.0, 0.0, 1.0], "navy": [7, 1.4, 0.0, 0.8], "suit": [7, 1.2, 0.0, 0.9], "white": [2, 1.6, 0.0, 0.9],
	"skin": [8, 1.0, 0.0, 1.0], "deep": [8, 1.6, 0.0, 0.7], "bone": [1, 1.8, 0.0, 0.7], "mouth": [8, 2.0, 0.0, 0.5], "membrane": [8, 1.5, 0.0, 0.8],
	"metal": [2, 2.2, 0.35, 0.75], "steel": [3, 2.6, 0.75, 0.8], "black": [0, 2.5, 0.2, 0.9], "accent": [2, 2.4, 0.1, 0.9], "wood": [14, 2.0, 0.0, 0.8], "brass": [3, 3.0, 0.8, 0.7]}

static var det: Texture2DArray
static var nrm: Texture2DArray
static var cache := {}


static func _load() -> void:
	var a: Array[Image] = []
	var b: Array[Image] = []
	for i in NAMES.size():
		for q in [[a, ""], [b, "_n"]]:
			var im: Image = (load("res://textures/%02d_%s%s.png" % [i, NAMES[i], q[1]]) as Texture2D).get_image()
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			if not im.has_mipmaps():
				im.generate_mipmaps()
			q[0].append(im)
	det = Texture2DArray.new()
	det.create_from_images(a)
	nrm = Texture2DArray.new()
	nrm.create_from_images(b)


static func shader(path: String) -> ShaderMaterial:
	if det == null:
		_load()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path)
	m.set_shader_parameter("fp_det", det)
	m.set_shader_parameter("fp_nrm", nrm)
	return m


## Готовый материал: цвет + поверхность
static func make(c: Color, kind: int, size := 1.0, metal := 0.0, shine := 1.0) -> ShaderMaterial:
	var key := "%s|%d|%.2f|%.2f|%.2f" % [c.to_html(), kind, size, metal, shine]
	if not cache.has(key):
		var m := shader("fp_skin")
		m.set_shader_parameter("albedo", c)
		m.set_shader_parameter("kind", kind)
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("shine", shine)
		cache[key] = m
	return cache[key]


static func _turn(m: Material, beast: bool, dense: float) -> Material:
	if not (m is StandardMaterial3D) or m.emission_enabled or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return m
	var c: Color = m.albedo_color
	if BY_NAME.has(m.resource_name):
		var q: Array = BY_NAME[m.resource_name]
		return make(c, q[0], q[1] * dense, q[2], q[3])
	if ["visor", "visor_low", "glint", "amber", "eye", "pupil"].has(m.resource_name):
		return m
	# модели из вида сверху раскрашены ярко, как игрушки: гасим цвет и даём поверхность
	var l := c.get_luminance()
	c = Color(l, l, l).lerp(c, 0.72)
	c = Color(c.r * 0.74, c.g * 0.74, c.b * 0.74)
	if beast:
		return make(c, STEEL if m.metallic > 0.25 else FLESH, 1.2 * dense, m.metallic * 0.8, 1.0)
	if m.metallic > 0.25:
		return make(c, STEEL, 1.4 * dense, 0.7, 0.9)
	return make(c, PAINT, 1.2 * dense, 0.0, 1.0 if m.roughness < 0.85 else 1.3)


## Меняет материалы во всей модели; тени включаются заодно
static func dress(root: Node, beast := false, dense := 1.0) -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for mi: MeshInstance3D in list:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.material_override:
			mi.material_override = _turn(mi.material_override, beast, dense)
			continue
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m:
				mi.set_surface_override_material(i, _turn(m, beast, dense))
