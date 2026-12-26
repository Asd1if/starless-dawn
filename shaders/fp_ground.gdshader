shader_type spatial;
#include "fp_mat.gdshaderinc"
// Земля: оттенок берётся с той же карты, что и вид сверху, а сам материал (трава, грязь, снег, плиты) — из текстур.
uniform sampler2D near_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D far_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D kind_tex : filter_nearest, repeat_disable;
uniform vec2 near_o;
uniform float near_n = 48.0;
uniform vec2 map_size = vec2(200.0);
uniform vec3 far_tint = vec3(1.0);
uniform float jitter = 1.0;
uniform vec3 sky_col = vec3(0.1);
uniform vec3 tint = vec3(1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
int kind_at(vec2 w) { return int(texelFetch(kind_tex, ivec2(clamp(w, vec2(0.0), map_size - 1.0)), 0).r * 255.0 + 0.5); }
void fragment() {
	vec2 w = wp.xz;
	float d = distance(w, near_o + near_n * 0.5);
	// мягкое пятно цвета вместо пикселей
	vec3 a = vec3(0.0);
	float r = jitter > 0.5 ? 0.62 : 0.22;
	float calm = 1.0 - smoothstep(4.0, 11.0, distance(wp, CAMERA_POSITION_WORLD));
	float turn = h2(floor(w * 9.0)) * 1.5 * calm;
	for (int i = 0; i < 5; i++) {
		float an = turn + float(i) * 1.2566;
		vec2 o = vec2(cos(an), sin(an)) * r * (0.55 + 0.45 * float(i % 2));
		a += min(texture(near_tex, (w + o - near_o) / near_n).rgb, vec3(0.7));
	}
	a /= 5.0;
	vec3 b = texture(far_tex, w / map_size).rgb * far_tint;
	vec3 base = mix(a, b * 0.75, smoothstep(near_n * 0.34, near_n * 0.49, d)) * tint;
	base = mix(vec3(dot(base, vec3(0.3, 0.55, 0.15))), base, 0.80);
	vec2 jw = w + jitter * ((vec2(vn(w * 1.3), vn(w * 1.3 + 9.0)) - 0.5) * 0.95 + (vec2(vn(w * 6.0), vn(w * 6.0 + 5.0)) - 0.5) * 0.30 * calm);
	int k = kind_at(jw);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (k >= 20) {
		vec2 f = w * 0.55;
		float t = TIME * 0.35;
		vec2 g = vec2(vn(f * 2.0 + t) - vn(f * 2.0 + vec2(0.35, 0.0) + t), vn(f * 2.0 + t) - vn(f * 2.0 + vec2(0.0, 0.35) + t)) + 0.6 * vec2(vn(f * 6.0 - t * 1.6) - vn(f * 6.0 + vec2(0.4, 0.0) - t * 1.6), vn(f * 6.0 - t * 1.6) - vn(f * 6.0 + vec2(0.0, 0.4) - t * 1.6));
		vec3 n = normalize(vec3(g.x * 0.55, 1.0, g.y * 0.55));
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		if (k == 21) {
			// лава: корка с раскалёнными трещинами
			float c = vn(w * 1.1 + t * 0.25) * 0.55 + vn(w * 2.7 - t * 0.2) * 0.3 + vn(w * 7.0) * 0.15;
			float hot = smoothstep(0.14, 0.0, abs(c - 0.5)) + smoothstep(0.62, 0.8, c) * 0.6;
			ALBEDO = vec3(0.03, 0.018, 0.015);
			ROUGHNESS = 0.85;
			EMISSION = mix(vec3(0.9, 0.09, 0.005), vec3(1.0, 0.42, 0.06), hot) * hot * 2.4;
		} else {
			float fr = pow(1.0 - clamp(dot(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), VIEW), 0.0, 1.0), 4.0);
			ALBEDO = base * 0.30;
			ROUGHNESS = 0.07;
			SPECULAR = 0.75;
			EMISSION = sky_col * (0.06 + 0.75 * fr);
		}
	} else {
		vec4 c; vec3 n; float ao;
		tri(k, wp, up, 1.0, c, n, ao);
		// крупные пятна прячут повтор текстуры
		float big = vn(w * 0.23) * 0.6 + vn(w * 0.9 + 4.0) * 0.4;
		ALBEDO = base * c.rgb * mix(ao, 1.0, 0.3) * (0.62 + 0.76 * big);
		float wet = jitter > 0.5 ? 0.0 : smoothstep(0.62, 0.78, vn(w * 0.42 + 11.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, up, wet * 0.85)), 0.0)).xyz);
		ROUGHNESS = mix(c.a, 0.10, wet);
		ALBEDO *= 1.0 - wet * 0.45;
		SPECULAR = 0.4;
		float hot = max(a.r, max(a.g, a.b));
		EMISSION = d < near_n * 0.45 ? a * smoothstep(0.30, 0.6, hot - min(a.r, min(a.g, a.b))) * 0.9 : vec3(0.0);
	}
}
