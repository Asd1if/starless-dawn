shader_type canvas_item;
// Разрез породы и шахты во время спуска. Рисуется в арт-пикселях, символы поверх кладёт ascii.gdshader.

uniform vec2 screen;
uniform float cx;
uniform float top;        // строка мира у верхнего края кадра
uniform float time;
uniform float bottom;     // глубина бункера
uniform int kind;         // 0 лифт, 1 круглая яма, 2 люк, 3 пролом, 4 подводная шахта
uniform vec3 soil[4];
uniform vec3 sky;
uniform vec3 gem;
uniform vec3 band;
uniform float night;

float h1(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 20000);
	uint x = q.x * 73856093u ^ q.y * 19349663u;
	x ^= x >> 15u; x *= 0x846ca68bu; x ^= x >> 13u;
	return float(x & 0xffffu) / 65536.0;
}
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
float halfw(float y) {
	if (kind == 1) { return 74.0; }
	if (kind == 2) { return 30.0; }
	if (kind == 3) { return 46.0 + floor(26.0 * vn(vec2(y * 0.045, 3.0)) + 6.0 * h1(vec2(floor(y / 3.0), 8.0))); }
	return 48.0;
}
// камни: ближайшая точка сетки, край темнее, левый верх светлее
vec3 stones(vec2 p, float sz, vec3 c) {
	vec2 i = floor(p / sz);
	float d1 = 9.0, d2 = 9.0; vec2 at = vec2(0.0); vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 n = i + vec2(float(x), float(y));
		vec2 q = n + vec2(h1(n), h1(n + 31.0));
		float d = length((p / sz - q) * vec2(1.0, 1.25));
		if (d < d1) { d2 = d1; d1 = d; at = p / sz - q; id = n; } else if (d < d2) { d2 = d; }
	}
	float e = d2 - d1;
	float s = 0.86 + 0.34 * h1(id + 5.0);
	if (e < 0.12) { s = 0.50; } else if (at.x + at.y < -0.32) { s += 0.28; } else if (at.x + at.y > 0.34) { s -= 0.16; }
	return c * s;
}

vec3 rock(vec2 p) {
	float wob = floor((vn(vec2(p.x * 0.03, 1.0)) - 0.5) * 34.0);
	float y = p.y + wob;
	int l = y < 26.0 ? 0 : (y < bottom * 0.33 ? 1 : (y < bottom * 0.68 ? 2 : 3));
	vec3 c = soil[l] * 1.75;
	vec3 r = stones(p, l < 2 ? 9.0 : (l == 2 ? 15.0 : 21.0), c);
	r *= 0.90 + 0.2 * floor(vn(p * 0.05) * 4.0) / 3.0;
	if (l == 0) { r = c * (0.8 + 0.5 * h1(p)); }
	// жилы
	float v = abs(vn(p * vec2(0.021, 0.034) + 40.0) - 0.5);
	if (l > 1 && v < 0.012) { r = mix(r, gem, 0.55); }
	// пустоты
	float cave = vn(p * vec2(0.022, 0.038) + 9.0);
	if (p.y > 70.0 && p.y < bottom - 40.0 && cave > 0.74) {
		r = soil[3] * (cave > 0.765 ? 0.22 : 0.65);
		vec2 g = floor(p / 5.0);
		if (cave > 0.78 && h1(g) > 0.90 && fract(time * 0.23 + h1(g + 3.0)) > 0.08) {
			vec2 f = mod(p, 5.0);
			if (f.y == 2.0 && (f.x == 1.0 || f.x == 3.0)) { r = vec3(1.0, 0.78, 0.25); }
		}
	}
	return r;
}

vec3 water(vec2 p) {
	float k = clamp(p.y / bottom, 0.0, 1.0);
	vec3 c = mix(vec3(0.10, 0.44, 0.52), vec3(0.015, 0.07, 0.14), sqrt(k));
	float w = vn(vec2(p.x * 0.03 + time * 0.3, p.y * 0.10 - time * 0.2));
	c *= 0.82 + 0.4 * floor(w * 4.0) / 3.0;
	c += vec3(0.10, 0.16, 0.13) * step(0.60, vn(vec2((p.x + p.y * 0.5) * 0.03 + time * 0.08, 2.0))) * (1.0 - k);
	// пузыри и рыбы
	vec2 b = vec2(p.x + 3.0 * sin(time * 2.0 + floor(p.y / 40.0)), p.y + time * 34.0);
	vec2 bi = floor(b / 11.0);
	if (h1(bi) > 0.93 && length(mod(b, 11.0) - 5.0) < 1.8) { c += 0.35; }
	float row = floor(p.y / 26.0);
	float dir = h1(vec2(row, 4.0)) > 0.5 ? 1.0 : -1.0;
	float fx = p.x * dir - time * (14.0 + 26.0 * h1(vec2(row, 5.0)));
	float ci = floor(fx / 46.0);
	vec2 f = vec2(mod(fx, 46.0) - 20.0, mod(p.y, 26.0) - 13.0);
	if (h1(vec2(ci, row)) > 0.55 && p.y > 20.0) {
		bool body = length(f * vec2(0.55, 1.2)) < 3.6;
		bool tail = f.x < -5.0 && f.x > -10.0 && abs(f.y) < (-f.x - 4.0) * 0.7;
		vec3 fc = k > 0.5 ? vec3(0.35, 1.0, 0.85) : (h1(vec2(row, 6.0)) > 0.5 ? vec3(1.0, 0.60, 0.28) : vec3(0.85, 0.92, 0.95));
		if (body || tail) { c = fc * (f.y > 1.0 ? 0.55 : 0.85); }
		if (f == vec2(3.0, -1.0)) { c = vec3(0.02); }
	}
	return c;
}

vec3 tube(vec2 p, float hw) {
	float u = p.x / hw;
	float rnd = sqrt(max(0.0, 1.0 - u * u));      // круглая шахта: к краям темнее
	vec3 c;
	if (kind == 1) {
		// кладка по кругу и карниз-спираль
		float y = p.y - floor(rnd * 9.0);
		float row = floor(y / 8.0);
		float a = asin(clamp(u, -1.0, 1.0)) * 9.0 + mod(row, 2.0) * 0.5;
		float s = 0.75 + 0.45 * h1(vec2(floor(a), row));
		if (mod(y, 8.0) < 1.0 || fract(a) < 0.10) { s = 0.38; } else if (mod(y, 8.0) < 2.0) { s += 0.22; }
		c = mix(soil[2], vec3(0.30, 0.29, 0.27), 0.65) * s * (0.35 + 0.75 * rnd);
		if (h1(vec2(floor(a), row + 50.0)) > 0.88) { c = mix(c, soil[0] * 1.6, 0.55); }
		float sp = mod(p.y - floor(asin(clamp(u, -1.0, 1.0)) * 26.0), 84.0);
		if (sp < 7.0) { c = vec3(0.46, 0.43, 0.38) * (sp < 2.0 ? 1.15 : 0.62) * (0.5 + 0.5 * rnd) * (mod(floor(a * 1.5), 2.0) < 1.0 ? 1.0 : 0.8); }
		else if (sp < 13.0) { c *= 0.45; }
	} else if (kind == 2) {
		// бетонные кольца
		float s = 0.55 + 0.6 * rnd + 0.10 * h1(floor(p / 2.0));
		float r = mod(p.y, 48.0);
		if (r < 2.0) { s *= 0.45; } else if (r < 4.0) { s *= 1.25; }
		c = vec3(0.27, 0.285, 0.29) * s;
		if (vn(vec2(p.x * 0.35, p.y * 0.02)) > 0.72) { c = mix(c, vec3(0.30, 0.17, 0.08), 0.6); }
		if (r > 20.0 && r < 26.0 && mod(floor(p.y / 48.0), 4.0) == 1.0) { c = mod(p.x + r, 10.0) < 5.0 ? vec3(0.72, 0.54, 0.12) * s : vec3(0.05); }
	} else if (kind == 3) {
		c = stones(p + 300.0, 13.0, mix(soil[2], soil[3], 0.6) * 1.05) * (0.45 + 0.55 * rnd);
	} else {
		// стальные панели, балки крест-накрест
		vec2 q = vec2(p.x + 48.0, p.y);
		vec2 m = mod(q, vec2(24.0, 40.0));
		float s = 0.80 + 0.25 * h1(floor(q / vec2(24.0, 40.0)));
		if (m.x < 1.0 || m.y < 1.0) { s = 0.45; } else if (m.x < 2.0 || m.y < 2.0) { s += 0.25; }
		if ((m.x == 4.0 || m.x == 20.0) && (m.y == 5.0 || m.y == 35.0)) { s = 1.7; }
		c = vec3(0.125, 0.150, 0.165) * s;
		float yy = mod(p.y, 80.0);
		if (abs(abs(p.x) - abs(yy - 40.0)) < 2.0) { c = vec3(0.17, 0.195, 0.205); }
		if (yy < 6.0) { c = vec3(0.30, 0.33, 0.34) * (yy < 1.5 ? 1.35 : (yy > 4.0 ? 0.6 : 1.0)); }
		float rx = abs(abs(p.x) - 40.0);
		if (rx < 2.5) { c = vec3(0.42, 0.46, 0.48) * (rx < 1.0 ? 1.3 : 0.6); }
	}
	return c;
}

void fragment() {
	vec2 s = floor(UV * screen);
	vec2 p = vec2(s.x - cx, s.y + top);
	float hw = halfw(p.y);
	bool in_tube = abs(p.x) < hw && p.y < bottom + 8.0;
	vec3 c;
	float grass = floor(5.0 * h1(vec2(floor(p.x / 2.0), 2.0)));
	if (p.y < -grass && !(kind == 4 && p.y > -2.0)) {
		c = sky * (0.75 + 0.35 * floor(vn(p * vec2(0.02, 0.05) + vec2(time * 0.1, 0.0)) * 4.0) / 3.0);
		float hill = 26.0 + 30.0 * vn(vec2(p.x * 0.02, 7.0));
		if (p.y > -hill && kind != 4) { c = mix(sky, soil[0] * 1.2, 0.65) * (0.8 + 0.3 * h1(floor(p / 3.0))); }
		if (night > 0.5 && h1(p) > 0.996) { c = vec3(0.9); }
	} else if (p.y > bottom - 26.0) {
		vec2 m = mod(p, vec2(30.0, 13.0));
		c = vec3(0.23, 0.245, 0.25) * (m.x < 1.0 || m.y < 1.0 ? 0.5 : 0.85 + 0.25 * h1(floor(p / 2.0)));
		if (p.y < bottom - 20.0) { c = band * (p.y < bottom - 24.0 ? 0.95 : 0.6); }
	} else {
		c = kind == 4 ? water(p) : rock(p);
	}
	if (in_tube && p.y >= (kind == 0 ? -40.0 : 0.0)) {
		c = tube(p, hw);
		// свет сверху в открытых шахтах
		if (kind == 1 || kind == 3) { c += sky * 0.7 * (1.0 - clamp(p.y / 260.0, 0.0, 1.0)); }
	} else if (p.y > -40.0 && p.y < bottom + 8.0 && (p.y >= 0.0 || kind == 0)) {
		float e = abs(p.x) - hw;
		if (kind != 3 && e < 7.0) {
			vec3 w = kind == 1 ? vec3(0.36, 0.34, 0.31) : vec3(0.33, 0.35, 0.355);
			c = w * (e < 1.0 ? 1.35 : (e > 5.0 ? 0.45 : 0.85)) * (mod(p.y, 16.0) < 1.0 ? 0.6 : 1.0);
		} else if (e < 11.0) { c *= 0.55; }
	}
	if (p.y >= bottom + 8.0 && p.y < bottom + 14.0) { c = vec3(0.36, 0.38, 0.385); }
	COLOR = vec4(c, 1.0);
}
