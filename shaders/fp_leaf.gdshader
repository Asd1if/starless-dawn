shader_type spatial;
render_mode cull_disabled;
#include "fp_mat.gdshaderinc"
// Деревья: ствол — как у остальных моделей, листва — карточки с вырезанными листьями (у них есть развёртка).
uniform sampler2D card : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_tint = vec3(1.0);
uniform vec3 heart = vec3(0.0, 1.7, 0.0);
varying vec3 wp;
varying vec3 wn;
varying float leaf;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	leaf = step(0.001, UV.x);
	float k = VERTEX.y * VERTEX.y * 0.006;
	vec3 v = VERTEX;
	VERTEX.x += sin(TIME * 1.1 + o.x * 0.5 + o.z * 0.3) * k + leaf * sin(TIME * 2.6 + v.x * 5.0 + v.y * 3.0) * 0.012;
	VERTEX.z += cos(TIME * 0.9 + o.z * 0.6) * k * 0.6;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// листва освещается как один пышный ком, а не как отдельные листы бумаги
	wn = normalize(MODEL_NORMAL_MATRIX * mix(NORMAL, normalize(v - heart + vec3(0.0, 0.35, 0.0)), leaf));
}
void fragment() {
	float g = max(0.0, COLOR.a - 0.5) * 2.0;
	if (leaf > 0.5) {
		vec4 t = texture(card, UV);
		if (t.a < 0.42) { discard; }
		ALBEDO = COLOR.rgb * leaf_tint * t.rgb * 2.1;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
		ROUGHNESS = 0.72;
		SPECULAR = 0.25;
		BACKLIGHT = COLOR.rgb * leaf_tint * 0.35;
	} else {
		int k = COLOR.a < 0.49 ? int(COLOR.a * 32.0 + 0.5) : 0;
		vec4 c; vec3 n; float ao;
		tri(k, wp, normalize(wn), 1.0, c, n, ao);
		if (!FRONT_FACING) { n = -n; }
		ALBEDO = COLOR.rgb * c.rgb * mix(ao, 1.0, 0.4);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ROUGHNESS = c.a;
		SPECULAR = 0.4;
		EMISSION = COLOR.rgb * g * 2.6;
	}
}
