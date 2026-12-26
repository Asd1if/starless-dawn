extends CanvasLayer
## Своя заставка при запуске: звёзды гаснут, над планетой встаёт солнце, загорается название.
## Картинка собирается из символов тем же шейдером, что и мир в игре.
## Первый её кадр лежит в art/boot.png и показывается, пока игра ещё грузится (снять заново: --intro --bootshot=файл).

const W := 320
const H := 180
const LEN := 4.2
const GLYPH := {
	"S": [14, 17, 16, 14, 1, 17, 14], "T": [31, 4, 4, 4, 4, 4, 4], "A": [14, 17, 17, 31, 17, 17, 17], "R": [30, 17, 17, 30, 20, 18, 17],
	"L": [16, 16, 16, 16, 16, 16, 31], "E": [31, 16, 16, 30, 16, 16, 31], "D": [30, 17, 17, 17, 17, 17, 30], "W": [17, 17, 17, 21, 21, 27, 17], "N": [17, 25, 25, 21, 19, 19, 17]}
const SKY := """shader_type canvas_item;
uniform float sun = 0.0;
const vec2 R = vec2(320.0, 180.0);
void fragment() {
	vec2 p = floor(UV * R);
	float dith = mod(p.x + 2.0 * mod(p.y, 2.0), 4.0) / 4.0 - 0.375;
	float hz = 138.01 + (p.x - 160.0) * (p.x - 160.0) * 0.00042;
	vec2 c = vec2(160.0, 170.0 - sun * 54.0);
	float d = distance(p, c);
	float up = clamp((hz - p.y) / 138.0, 0.0, 1.0);
	vec3 night = mix(vec3(0.030, 0.050, 0.100), vec3(0.012, 0.020, 0.045), up);
	vec3 dawn = mix(vec3(0.95, 0.42, 0.20), vec3(0.10, 0.06, 0.20), pow(up, 0.55));
	float k = clamp(sun * 1.15 - d / 330.0, 0.0, 1.0);
	k = floor(k * 9.0 + dith + 0.5) / 9.0;
	vec3 col = mix(night, dawn, k);
	float gl = floor(clamp(1.0 - d / 74.0, 0.0, 1.0) * 6.0 + dith + 0.5) / 6.0;
	col += vec3(0.55, 0.26, 0.08) * gl * sun;
	if (d < 25.0) col = d < 19.0 ? vec3(1.0, 0.93, 0.66) : vec3(1.0, 0.76, 0.34);
	if (p.y >= hz) {
		float dep = p.y - hz;
		vec3 g = mix(vec3(0.020, 0.030, 0.050), vec3(0.008, 0.012, 0.024), clamp(dep / 30.0, 0.0, 1.0));
		float rim = clamp(1.0 - abs(p.x - 160.0) / (20.0 + 170.0 * sun), 0.0, 1.0) * sun;
		if (dep < 1.0) g = mix(vec3(0.05, 0.09, 0.14), vec3(1.0, 0.72, 0.36), rim);
		else if (dep < 3.0 + 3.0 * rim) g += vec3(0.42, 0.17, 0.07) * rim * (dith + 0.7);
		col = g;
	}
	COLOR = vec4(col, 1.0);
}"""

var t := 0.0
var out := 0.0
var sky: ColorRect
var ink: Control
var pic: ColorRect
var mat: ShaderMaterial
var atlas: SubViewport
var frames := 0


func _ready() -> void:
	layer = 100
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	sky = ColorRect.new()
	sky.size = Vector2(W, H)
	var sh := Shader.new()
	sh.code = SKY
	sky.material = ShaderMaterial.new()
	sky.material.shader = sh
	vp.add_child(sky)
	ink = Control.new()
	ink.draw.connect(_ink)
	vp.add_child(ink)
	atlas = SubViewport.new()
	atlas.size = Vector2i(6 * 24, 8 * 36)
	atlas.transparent_bg = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var painter := Control.new()
	painter.size = Vector2(atlas.size)
	painter.draw.connect(load("res://scripts/view/view.gd").paint_atlas.bind(painter, Defs.font))
	atlas.add_child(painter)
	add_child(atlas)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/ascii.gdshader")
	mat.set_shader_parameter("scene", vp.get_texture())
	mat.set_shader_parameter("atlas", atlas.get_texture())
	mat.set_shader_parameter("scene_size", Vector2(W, H))
	mat.set_shader_parameter("ofs_px", Vector2.ZERO)
	mat.set_shader_parameter("outdoor", 0.0)
	mat.set_shader_parameter("grain", 1.0)
	mat.set_shader_parameter("ambient", Vector3(1.15, 1.15, 1.15))
	pic = ColorRect.new()
	pic.material = mat
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pic)
	_fit()
	if Net.debug.has("bootshot"):
		for i in 12:
			t = 0.0
			await get_tree().process_frame
		t = 0.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(Net.debug.bootshot)
		get_tree().quit()


## Во весь экран с сохранением пропорций; лишнее уходит за край
func _fit() -> void:
	var vs := get_viewport().get_visible_rect().size
	var k := maxf(vs.x / W, vs.y / H)
	pic.size = Vector2(W, H) * k
	pic.position = (vs - pic.size) * 0.5
	mat.set_shader_parameter("screen", pic.size)
	mat.set_shader_parameter("px", k)
	mat.set_shader_parameter("glyph_lod", maxf(0.0, log(24.0 / (2.0 * k * get_window().content_scale_factor)) / log(2.0) - 0.6) if frames > 3 else 0.0)


func _process(dt: float) -> void:
	frames += 1
	if frames == 3:
		var ai := atlas.get_texture().get_image()
		if ai:
			ai.generate_mipmaps()
			mat.set_shader_parameter("atlas", ImageTexture.create_from_image(ai))
	_fit()
	# первые кадры тяжёлые: время не должно проскочить
	t += minf(dt, 0.05)
	sky.material.set_shader_parameter("sun", smoothstep(0.7, 2.9, t))
	ink.queue_redraw()
	if t > LEN or out > 0.0:
		out += dt * 2.0
		pic.modulate.a = 1.0 - out
		if out >= 1.0:
			queue_free()


func _input(ev: InputEvent) -> void:
	if (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
		if out == 0.0 and t > 0.3:
			out = 0.01
		get_viewport().set_input_as_handled()


func _ink() -> void:
	# звёзды гаснут одна за другой
	for i in 90:
		var h := Defs.hash2(i, 77)
		var off := 0.5 + float((h >> 20) & 255) / 255.0 * 1.5
		var a := clampf((off - t) * 3.0, 0.0, 1.0) * (0.35 + 0.65 * float((h >> 5) & 7) / 7.0)
		if a > 0.0:
			ink.draw_rect(Rect2(h % W, (h >> 9) % 128, 1, 1), Color(0.75, 0.88, 1.0, a))
	# космонавт на краю: смотрит на рассвет
	var o := Vector2(206, 139)
	var dk := Color(0.010, 0.014, 0.026)
	for r in [[0, -9, 4, 4], [-1, -6, 6, 5], [-3, -6, 2, 4], [0, -1, 1, 3], [3, -1, 1, 3]]:
		ink.draw_rect(Rect2(o + Vector2(r[0], r[1]), Vector2(r[2], r[3])), dk)
	var s := smoothstep(1.2, 2.6, t)
	if s > 0.0:
		for r in [[-1, -6, 1, 4], [0, -9, 1, 4]]:
			ink.draw_rect(Rect2(o + Vector2(r[0], r[1]), Vector2(r[2], r[3])), Color(1.0, 0.72, 0.36, s))
	_word("STARLESS", 34, 3, 1.5, Color(0.93, 0.97, 1.0))
	_word("DAWN", 62, 3, 2.3, Color(1.0, 0.80, 0.36))


func _word(w: String, y: int, sz: int, from: float, col: Color) -> void:
	var step := 6 * sz + 3
	var x := (W - w.length() * step + 3 + sz) / 2
	for i in w.length():
		var k := clampf((t - from - i * 0.07) * 4.0, 0.0, 1.0)
		if k <= 0.0:
			return
		var rows: Array = GLYPH[w[i]]
		for pass_ in 2:
			for r in 7:
				for b in 5:
					if rows[r] & (16 >> b):
						var p := Vector2(x + i * step + b * sz, y + r * sz + roundi((1.0 - k) * 6.0))
						if pass_ == 0:
							ink.draw_rect(Rect2(p + Vector2(1, 2), Vector2(sz, sz)), Color(0.02, 0.01, 0.04, 0.7 * k))
						else:
							ink.draw_rect(Rect2(p, Vector2(sz, sz)), Color(col.lerp(Color.WHITE, 0.5 * (1.0 - k)), k).darkened(0.05 * r))
