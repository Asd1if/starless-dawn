shader_type spatial;
#include "fp_mat.gdshaderinc"
// Подвижные вещи: космонавты, звери, оружие, приборы. Текстура держится за саму модель.
uniform vec3 albedo : source_color = vec3(1.0);
uniform int kind = 0;
uniform float size = 1.0;
uniform float metal = 0.0;
uniform float shine = 1.0;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec4 c; vec3 n; float ao;
	tri(kind, op, normalize(on), size, c, n, ao);
	ALBEDO = albedo * COLOR.rgb * c.rgb * mix(ao, 1.0, 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	ROUGHNESS = clamp(c.a * shine, 0.05, 1.0);
	METALLIC = metal * (1.0 - smoothstep(0.45, 0.85, c.a));
	SPECULAR = 0.5;
	if (kind == 8) { RIM = 0.35; RIM_TINT = 0.6; }
}
