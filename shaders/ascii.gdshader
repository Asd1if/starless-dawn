shader_type canvas_item;
// Превращает сцену в символы: яркость -> глиф, цвет берётся из картинки. Здесь же свет и виньетка.

uniform sampler2D scene : filter_nearest;
uniform sampler2D atlas : filter_linear_mipmap;
uniform float glyph_lod = 0.0;
uniform float grain = 0.7;  // насколько заметны символы поверх картинки
uniform vec2 scene_size;
uniform vec2 screen;
uniform vec2 ofs_px;       // левый верх экрана в арт-пикселях
uniform float px = 2.0;    // размер арт-пикселя на экране
uniform float time;
uniform float outdoor = 1.0;
uniform int planet = 0;
uniform float storm = 0.0;
uniform vec2 eye;          // игрок, тайлы
uniform vec3 ambient = vec3(1.0);
uniform int nl = 0;
uniform vec4 la[48]; // x, y, радиус, конус (0 = круг)
uniform vec4 lc[48]; // r, g, b, угол

const vec2 CELL = vec2(2.0, 3.0);  // символ = 2x3 арт-пикселя
const float VARIANTS = 6.0;
const float LEVELS = 8.0;

float hash(ivec2 c) {
	uint x = uint(c.x + 9000) * 73856093u ^ uint(c.y + 9000) * 19349663u;
	x ^= x >> 15u; x *= 0x846ca68bu; x ^= x >> 13u;
	return float(x & 0xffffu) / 65536.0;
}

float vn(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + ivec2(1, 0)), f.x), mix(hash(i + ivec2(0, 1)), hash(i + ivec2(1, 1)), f.x), f.y);
}

vec3 sc(vec2 p) { return texture(scene, (floor(p) + 0.5) / scene_size).rgb; }

void fragment() {
	vec2 sp = UV * screen / px;          // арт-пиксель на экране
	vec2 wp = sp + ofs_px;               // арт-пиксель в мире
	vec2 cell = floor(wp / CELL);
	vec2 local = fract(wp / CELL);
	vec2 o = cell * CELL - ofs_px;
	vec3 a = sc(o + vec2(0.5, 0.5));
	vec3 b = sc(o + vec2(1.5, 1.5));
	vec3 d = sc(o + vec2(0.5, 2.5));
	float lum = dot((a + b + d) / 3.0, vec3(0.35, 0.50, 0.15));
	float lv = clamp(floor(pow(lum, 0.62) * LEVELS * 1.15), 0.0, LEVELS - 1.0);
	float v = floor(hash(ivec2(cell)) * VARIANTS);
	float g = textureLod(atlas, (vec2(v, lv) + local) / vec2(VARIANTS, LEVELS), glyph_lod).a;
	vec3 col = sc(sp);
	// на ярких местах (скафандр, глаза) символы мягче, чтобы не терялись детали
	float bright = smoothstep(0.18, 0.55, dot(col, vec3(0.35, 0.50, 0.15)));
	vec2 gm = mix(vec2(1.0, 0.0), mix(vec2(0.50, 1.75), vec2(0.72, 0.70), bright), clamp(grain * 1.25, 0.0, 1.25));
	col = col * max(0.25, gm.x + g * gm.y);

	vec2 w = wp / 15.0;
	vec3 L = ambient;
	for (int i = 0; i < nl; i++) {
		vec2 dv = w - la[i].xy;
		float dist = length(dv);
		if (dist < la[i].z) {
			float f = 1.0 - dist / la[i].z;
			f *= f;
			if (la[i].w > 0.0 && dist > 0.6) {
				vec2 dir = vec2(cos(lc[i].w), sin(lc[i].w));
				f = (1.0 - dist / la[i].z) * smoothstep(la[i].w - 0.10, la[i].w + 0.06, dot(dv / dist, dir));
			}
			L += lc[i].rgb * f;
		}
	}
	// тени облаков плывут по земле
	float cloud = vn(w * 0.09 + vec2(time * 0.05, time * 0.02)) * 0.7 + vn(w * 0.21 - vec2(time * 0.04, 0.0)) * 0.3;
	L *= mix(1.0, 0.74 + 0.42 * smoothstep(0.35, 0.65, cloud), outdoor);
	col *= min(L, vec3(1.7));
	// свечение вокруг ярких точек: визоры, лампы, глаза, огонь
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float an = float(i) * 0.5236 * 2.0;
		float rd = i < 6 ? 2.0 : 5.0;
		vec3 q = sc(sp + vec2(cos(an + float(i / 6) * 0.5), sin(an + float(i / 6) * 0.5)) * rd);
		glow += max(q - 0.66, 0.0) * (i < 6 ? 0.16 : 0.09);
	}
	col += glow * (0.45 + 0.55 * min(L, vec3(1.0)));
	// лёгкая дымка ночью
	col += vec3(0.006, 0.016, 0.024) * outdoor * (0.4 + cloud) * clamp(1.2 - ambient.r, 0.0, 1.0);
	if (outdoor > 0.5 && planet == 0) {
		// Вердана: косые лучи солнца днём, туман в низинах на рассвете и ночью
		float day = smoothstep(0.75, 1.05, ambient.r);
		float ray0 = vn(vec2((w.x + w.y * 0.7) * 0.22 + time * 0.03, 2.0)) * vn(vec2((w.x + w.y * 0.7) * 0.7 - time * 0.02, 9.0));
		col += vec3(0.14, 0.12, 0.05) * smoothstep(0.28, 0.55, ray0) * day;
		col = mix(col, vec3(0.20, 0.30, 0.32) * clamp(ambient.r, 0.3, 1.0), (1.0 - day) * 0.22 * smoothstep(0.45, 0.8, vn(w * 0.16 + vec2(time * 0.06, 0.0))));
	}
	if (outdoor > 0.5 && planet > 0) {
		float d = length((w - eye) * vec2(1.0, 1.35));
		float amb = clamp(dot(ambient, vec3(0.34)), 0.25, 1.0);
		if (planet == 1) {
			float snow = vn(vec2(w.x * 0.5 + time * 3.2, w.y * 1.6 + time * 1.1)) * 0.6 + vn(vec2(w.x * 1.3 + time * 6.0, w.y * 3.0)) * 0.4;
			// ночью над снегом горит сияние
			float nb = 1.0 - smoothstep(0.45, 0.85, ambient.r);
			float au = vn(vec2(w.x * 0.10 + time * 0.05, w.y * 0.05)) * vn(vec2(w.x * 0.45 - time * 0.12, w.y * 0.08 + 5.0));
			col += mix(vec3(0.05, 0.42, 0.30), vec3(0.32, 0.14, 0.48), vn(vec2(w.x * 0.07, time * 0.06))) * smoothstep(0.24, 0.55, au) * nb * 0.8;
			col = mix(col, vec3(0.62, 0.71, 0.80) * amb, storm * (0.18 + 0.40 * snow + 0.42 * smoothstep(5.0, 15.0, d)));
		} else if (planet == 2) {
			float ash = vn(vec2(w.x * 0.35 - time * 0.4, w.y * 0.6 + time * 0.5));
			col = mix(col, vec3(0.34, 0.13, 0.07) * amb, (0.10 + 0.30 * storm) * ash + 0.18 * storm * smoothstep(6.0, 18.0, d));
		} else if (planet == 4) {
			// Вольтара: косой дождь, вспышки по всему небу
			float rain = vn(vec2(w.x * 3.2 + w.y * 1.1 + time * 3.0, w.y * 0.42 - time * 13.0));
			col += vec3(0.16, 0.24, 0.36) * smoothstep(0.80 - 0.14 * storm, 1.0, rain) * amb;
			float fl = pow(max(0.0, sin(time * 0.71) * sin(time * 1.13 + 1.0) * sin(time * 0.37 + 2.0)), 9.0) * step(0.5, fract(time * 9.0));
			col *= 1.0 + (2.2 + 2.0 * storm) * fl;
			col = mix(col, vec3(0.10, 0.14, 0.25) * amb, (0.10 + 0.28 * storm) * vn(w * 0.2 - vec2(time * 0.5, 0.0)) + (0.20 + 0.25 * storm) * smoothstep(7.0, 19.0, d));
		} else if (planet == 5) {
			// Абиссаль: толща невидимой воды, лучи сверху
			float ray = vn(vec2((w.x + w.y * 0.45) * 0.34 + time * 0.05, 3.0)) * vn(vec2((w.x + w.y * 0.45) * 0.9 - time * 0.04, 8.0));
			col += vec3(0.05, 0.16, 0.16) * smoothstep(0.26, 0.55, ray) * amb;
			col = mix(col, vec3(0.02, 0.17, 0.21) * amb, clamp(0.14 + 0.20 * storm + (0.48 + 0.3 * storm) * smoothstep(5.0, 18.0, d), 0.0, 0.92));
		} else if (planet == 6) {
			// Сангвина: воздух тёплый и красный, пульсирует
			float bt = pow(0.5 + 0.5 * sin(time * 3.4), 6.0);
			float mist = vn(w * 0.25 + vec2(time * 0.10, -time * 0.08));
			col = mix(col, vec3(0.40, 0.09, 0.09) * amb, clamp((0.10 + 0.24 * storm) * mist + (0.26 + 0.06 * bt + 0.34 * storm) * smoothstep(6.0, 18.0, d), 0.0, 0.9));
			col *= 1.0 + 0.06 * bt * (1.0 + 2.0 * storm);
		} else {
			float fog = vn(w * 0.22 + vec2(time * 0.12, time * 0.05)) * 0.65 + vn(w * 0.6 - vec2(time * 0.1, 0.0)) * 0.35;
			col = mix(col, vec3(0.27, 0.17, 0.36) * amb, clamp((0.16 + 0.34 * storm) * fog + (0.38 + 0.4 * storm) * smoothstep(6.0, 19.0, d) * (0.6 + fog * 0.6), 0.0, 0.93));
		}
	}
	vec2 u = UV - 0.5;
	col *= 1.0 - dot(u, u) * 0.75;
	COLOR = vec4(col, 1.0);
}
