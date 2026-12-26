shader_type spatial;
#include "fp_mat.gdshaderinc"
// Стены, камни, стволы. Цвет лежит в вершинах, в альфе — материал (до 0.5) или свечение (выше 0.5).
uniform float sway = 0.0;
uniform float glow = 2.6;
varying vec3 wp;
varying vec3 wn;
varying float low;
void vertex() {
	low = 1.0;
	if (sway > 0.0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float k = VERTEX.y * VERTEX.y * sway;
		low = mix(0.30, 1.25, clamp(VERTEX.y * 2.6, 0.0, 1.0));
		VERTEX.x += sin(TIME * 1.5 + o.x * 0.5 + o.z * 0.3) * k;
		VERTEX.z += cos(TIME * 1.2 + o.z * 0.6) * k * 0.6;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float g = max(0.0, COLOR.a - 0.5) * 2.0;
	int k = COLOR.a < 0.49 ? int(COLOR.a * 32.0 + 0.5) : 0;
	vec4 c; vec3 n; float ao;
	if (sway > 0.0) { c = vec4(1.0, 1.0, 1.0, 0.8); n = normalize(mix(wn, vec3(0.0, 1.0, 0.0), 0.65)); ao = 1.0; }
	else { tri(k, wp, normalize(wn), 1.0, c, n, ao); }
	ALBEDO = COLOR.rgb * c.rgb * low * mix(ao, 1.0, 0.4);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = c.a;
	METALLIC = k == 3 ? 0.55 * (1.0 - smoothstep(0.4, 0.8, c.a)) : 0.0;
	SPECULAR = 0.45;
	EMISSION = COLOR.rgb * g * glow * (sway > 0.0 ? 0.0 : 1.0);
}
