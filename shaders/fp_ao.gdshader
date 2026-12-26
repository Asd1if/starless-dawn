shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
// Затенение в углах и у пола: считается по глубине кадра и умножается на картинку.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float power = 1.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
vec3 at(vec2 uv, mat4 ip) {
	float z = texture(depth_tex, uv).r;
	vec4 p = ip * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	return p.xyz / p.w;
}
void fragment() {
	vec3 p = at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = -p.z;
	float o = 0.0;
	if (far < 22.0) {
		vec3 n = normalize(cross(dFdx(p), dFdy(p)));
		if (dot(n, p) > 0.0) { n = -n; }
		float rot = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.785;   // поворот на один шаг круга: почти без зерна
		float asp = VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		float rad = clamp(0.42 / far, 0.004, 0.22);
		for (int i = 0; i < 8; i++) {
			float a = rot + float(i) * 0.7854;
			float r = rad * sqrt((float((i * 3) % 8) + 0.6) / 8.0);
			vec3 q = at(SCREEN_UV + vec2(cos(a) * asp, sin(a)) * r, INV_PROJECTION_MATRIX) - p;
			float l = length(q);
			o += max(0.0, dot(q, n) / (l + 0.001) - 0.22) * smoothstep(1.1, 0.25, l);
		}
		o = clamp(o / 8.0 * 2.1 * power, 0.0, 0.85) * smoothstep(22.0, 7.0, far);
	}
	ALBEDO = vec3(1.0 - o);
}
