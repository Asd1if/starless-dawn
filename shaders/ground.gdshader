shader_type canvas_item;
// Земля в "арт-пикселях" (15 на тайл). Символами её делает ascii.gdshader.

uniform sampler2D tiles : filter_nearest;
uniform vec2 map_size = vec2(200.0);
uniform vec2 ofs_px;
uniform vec2 screen = vec2(427.0, 240.0);
uniform float time;
uniform vec2 pad = vec2(-99.0);
uniform float simtime; // время симуляции: ловушки у всех бьют одновременно
uniform int void_tile = 14;
uniform float flood = 0.0; // вода на полу подводной базы
uniform int btheme = 0; // тема бункера: склад, лаборатория, казарма, гнездо
uniform int planet = 0; // 0 зелёная, 1 лёд, 2 вулкан, 3 грибная, 4 гроза, 5 дно моря, 6 живая
uniform vec3 trim_a = vec3(0.95, 0.50, 0.18); // раскраска корабля: полосы и стены
uniform vec3 trim_b = vec3(0.40, 0.44, 0.50);
uniform vec3 orb = vec3(0.45, 0.95, 0.55); // планета за бортом корабля
uniform int bplanet = 0; // чья планета над бункером: наледь, лава, мох, искры, кораллы, плоть

uint uh(uint x) {
	x ^= x >> 16u; x *= 0x7feb352du;
	x ^= x >> 15u; x *= 0x846ca68bu;
	return x ^ (x >> 16u);
}
float h2(float x, float y) {
	return float(uh(uint(int(x) + 9000) * 73856093u ^ uh(uint(int(y) + 9000) * 19349663u)) & 0xffffu) / 65535.0;
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i.x, i.y), h2(i.x + 1.0, i.y), f.x), mix(h2(i.x, i.y + 1.0), h2(i.x + 1.0, i.y + 1.0), f.x), f.y);
}
int tid(vec2 w) {
	ivec2 c = ivec2(floor(w));
	if (c.x < 0 || c.y < 0 || c.x >= int(map_size.x) || c.y >= int(map_size.y)) { return void_tile; }
	return int(texelFetch(tiles, c, 0).r * 255.0 + 0.5);
}
// лампы и трещины — часть стены
bool hard(int t) { return t == 12 || (t >= 18 && t <= 22) || (t >= 25 && t < 52) || t >= 54; }
float wallish(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(map_size.x) || c.y >= int(map_size.y)) { return 1.0; }
	int t = int(texelFetch(tiles, c, 0).r * 255.0 + 0.5);
	return (t == 26 || t == 30 || t == 42 || t == 49) ? 1.0 : 0.0;
}
uniform vec4 hrect = vec4(-99.0);   // ближайшее здание, клетки: x0, y0, x1, y1
bool hw(int t) { return t == 59 || t == 65; }
int tw(vec2 w) {
	int t = tid(w);
	if (w.x > hrect.x && w.y > hrect.y && w.x < hrect.z && w.y < hrect.w) {
		// стены здания тоже сглажены: срезанные углы без ступенек
		vec2 q = w - 0.5;
		ivec2 i = ivec2(floor(q));
		vec2 f = fract(q);
		float s = 0.0;
		float bw = 0.0;
		int bt = t;
		for (int k = 0; k < 4; k++) {
			ivec2 o = ivec2(k & 1, k >> 1);
			float wt = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
			int n = tid(vec2(i + o) + 0.5);
			if (hw(n)) { s += wt; if (wt > bw) { bw = wt; bt = n; } }
		}
		if (s > 0.5) { return bt; }
		if (hw(t)) {
			int out_t = tid(w + normalize(w - (hrect.xy + hrect.zw) * 0.5) * 0.8);
			return (hw(out_t) || hard(out_t)) ? 60 : out_t;
		}
		return t;
	}
	bool wl = t == 26 || t == 30 || t == 42 || t == 49;
	if (void_tile == 26) {
		// под землёй контур стен сглажен: ступеньки из клеток превращаются в скосы и дуги
		vec2 q = w - 0.5;
		ivec2 i = ivec2(floor(q));
		vec2 f = fract(q);
		float s = mix(mix(wallish(i), wallish(i + ivec2(1, 0)), f.x), mix(wallish(i + ivec2(0, 1)), wallish(i + ivec2(1, 1)), f.x), f.y);
		return s > 0.5 ? 26 : (wl ? 25 : t);
	}
	return wl ? 26 : t;
}
bool wet(int t) { return (t >= 8 && t <= 10) || t == 53; }

vec3 meadow(vec2 p, vec2 w, float lush) {
	float big = vn(w * 0.16);
	float n = vn(w * 0.7 + 40.0);
	vec3 base = mix(vec3(0.030, 0.080, 0.078), vec3(0.055, 0.120, 0.085), big);
	vec3 tip = mix(vec3(0.13, 0.33, 0.27), vec3(0.24, 0.44, 0.24), big * 0.7 + n * 0.3);
	float wind = sin(time * 1.0 - w.x * 0.45 + w.y * 0.2 + n * 3.0);
	float len = 8.0 + lush * 6.0;
	// травинка: столбик пикселей, верхушку сдвигает ветер
	float off = h2(floor(p.x), 7.0) * len;
	float f = fract((p.y + off) / len);
	float px = p.x + (f < 0.45 ? floor(wind * 1.6 + 0.5) : 0.0);
	float seg = floor((p.y + off) / len);
	float hb = h2(px, seg * 3.0 + 100.0);
	float on = step(0.40 - lush * 0.2, hb);
	float shade = mix(1.0, 0.25, f) * (0.55 + 0.6 * hb) * (0.72 + 0.5 * n);
	vec3 c = mix(base, tip * (1.0 + 0.18 * wind + lush * 0.25), on * shade);
	if (planet == 0) {
		// клевер пятнами, роса и солнечные прогалины
		float glade = smoothstep(0.55, 0.85, vn(w * 0.23 + 70.0));
		c = mix(c, c * vec3(1.45, 1.30, 0.80), glade * 0.7);
		float cl = h2(floor(p.x / 2.0), floor(p.y / 2.0) + 700.0);
		if (cl > 0.975 && vn(w * 0.5 + 15.0) > 0.52) { c = cl > 0.990 ? vec3(0.95, 0.90, 0.62) : vec3(0.52, 0.80, 0.42); }
		if (h2(p.x, p.y + 90.0) > 0.9975) { c = vec3(0.75, 1.0, 0.85) * (0.6 + 0.4 * sin(time * 2.0 + p.x)); }
	}
	return c;
}

vec3 grass(vec2 p, vec2 w, float lush) {
	if (planet == 0) { return meadow(p, w, lush); }
	float big = vn(w * 0.16);
	float n = vn(w * 0.8 + 40.0);
	float r = h2(p.x, p.y);
	if (planet == 1) {
		// снег: сугробы с голубой тенью, из-под него торчит сухая трава
		float drift = vn(vec2(w.x * 0.55, w.y * 1.1));
		float edge = vn(vec2(w.x * 0.55, w.y * 1.1 + 0.35));
		vec3 c = mix(vec3(0.30, 0.38, 0.50), vec3(0.62, 0.70, 0.78), 0.35 + 0.65 * drift);
		c *= 0.86 + (drift - edge) * 1.3 + (r - 0.5) * 0.10;
		// длинные заструги, голубой лёд в прогалинах, отсвет сияния
		float ridge = fract(w.y * 0.9 + vn(vec2(w.x * 0.25, w.y * 0.5)) * 2.6);
		if (ridge < 0.10) { c *= 1.20; } else if (ridge < 0.20) { c *= 0.80; }
		float bare = vn(w * 0.32 + 33.0);
		if (bare > 0.66) {
			vec3 ic = mix(vec3(0.16, 0.34, 0.48), vec3(0.34, 0.62, 0.74), vn(w * 1.3));
			if (abs(vn(w * 1.6 + 8.0) - 0.5) < 0.02) { ic = vec3(0.80, 0.95, 1.0); }
			c = mix(c, ic, smoothstep(0.66, 0.72, bare));
		}
		c += vec3(0.02, 0.10, 0.09) * smoothstep(0.55, 0.9, vn(vec2(w.x * 0.10 + time * 0.03, w.y * 0.30))) ;
		if (r > 0.994) { c = vec3(0.95, 1.0, 1.0) * (0.6 + 0.4 * sin(time * 3.0 + r * 900.0)); }
		float bl = h2(floor(p.x), floor((p.y + h2(p.x, 3.0) * 9.0) / 9.0));
		if (bl > 0.93 - lush * 0.14 && n > 0.45) { c = mix(c, vec3(0.30, 0.30, 0.27), 0.75); }
		return c;
	}
	if (planet == 2) {
		// пепел с тлеющими трещинами
		vec3 c = mix(vec3(0.085, 0.070, 0.066), vec3(0.17, 0.13, 0.115), n) * (0.75 + 0.5 * r);
		float cr = abs(vn(w * 1.1 + 13.0) - 0.5);
		float heat = smoothstep(0.45, 0.8, big);
		if (cr < 0.018 + 0.02 * heat) { c = mix(c, vec3(0.95, 0.32, 0.06) * (0.55 + 0.45 * sin(time * 1.7 + big * 20.0)), heat); }
		float bl = h2(floor(p.x), floor((p.y + h2(p.x, 3.0) * 7.0) / 7.0));
		if (bl > 0.90 - lush * 0.25) { c = mix(c, vec3(0.30, 0.20, 0.15), 0.6); }
		return c;
	}
	if (planet == 4) {
		// Вольтара: оплавленное стекло плитами, по швам бегут разряды
		vec2 q = w * 0.55 + vec2(vn(w * 0.35) * 1.6, vn(w * 0.35 + 9.0) * 1.6);
		float seam = min(abs(vn(q + 5.0) - 0.5), abs(vn(q * 1.9 + 31.0) - 0.5) * 1.5);
		vec3 c = mix(vec3(0.055, 0.070, 0.125), vec3(0.13, 0.17, 0.27), n) * (0.80 + 0.35 * r);
		float sheen = fract((w.x - w.y * 0.7) * 0.30 + vn(w * 0.4) * 1.1);
		if (sheen < 0.07) { c += vec3(0.07, 0.10, 0.15); }
		if (seam < 0.022) {
			float run = fract(big * 3.0 + vn(w * 0.2) * 4.0 - time * 0.35);
			c = mix(vec3(0.03, 0.04, 0.08), vec3(0.45, 0.85, 1.0), smoothstep(0.86, 1.0, run));
		}
		float bl = h2(floor(p.x), floor((p.y + h2(p.x, 3.0) * 8.0) / 8.0));
		if (bl > 0.95 - lush * 0.28) { c = mix(c, vec3(0.55, 0.50, 0.32), 0.7); }
		if (h2(floor(p.x / 2.0), floor(p.y / 2.0)) > 0.996) { c = vec3(0.60, 0.80, 1.0) * (0.5 + 0.5 * sin(time * 5.0 + r * 9.0)); }
		return c;
	}
	if (planet == 5) {
		// Абиссаль: ил с песчаной рябью, водоросли и живые огоньки, сверху блики ушедшей воды
		float rp = sin(w.y * 5.5 + vn(w * 0.5) * 7.0);
		vec3 c = mix(vec3(0.050, 0.110, 0.120), vec3(0.17, 0.24, 0.21), n) * (0.82 + 0.13 * rp + 0.28 * r);
		vec3 m5 = meadow(p, w, lush);
		if (big > 0.48) { c = mix(c, vec3(m5.g * 0.35, m5.g * 1.05, m5.g * 0.95), smoothstep(0.48, 0.62, big) * 0.9); }
		float ca = abs(vn(w * 0.8 + vec2(time * 0.16, time * 0.10)) - vn(w * 0.8 - vec2(time * 0.13, 7.0)));
		if (ca < 0.035) { c += vec3(0.05, 0.12, 0.12); }
		float sp = h2(floor(p.x / 2.0), floor(p.y / 2.0));
		if (sp > 0.992) { c = (sp > 0.996 ? vec3(1.0, 0.50, 0.45) : vec3(0.35, 1.0, 0.90)) * (0.55 + 0.45 * sin(time * 1.6 + r * 9.0)); }
		return c;
	}
	if (planet == 6) {
		// Сангвина: кожа с порами, вены пульсируют в такт сердцу
		float beat = pow(0.5 + 0.5 * sin(time * 3.4), 6.0) + 0.6 * pow(0.5 + 0.5 * sin(time * 3.4 - 0.9), 8.0);
		vec3 c = mix(vec3(0.17, 0.050, 0.060), vec3(0.36, 0.13, 0.12), n) * (0.82 + 0.32 * r);
		float fold = fract(w.y * 0.8 + vn(w * 0.4) * 2.8);
		if (fold < 0.09) { c *= 0.62; } else if (fold < 0.16) { c *= 1.22; }
		float vein = min(abs(vn(w * 0.65 + 3.0) - 0.5), abs(vn(w * 1.4 + 17.0) - 0.5) * 1.7);
		if (vein < 0.020) { c = mix(vec3(0.30, 0.05, 0.16), vec3(0.95, 0.20, 0.20), 0.30 + 0.60 * beat); }
		float hair = h2(floor(p.x), floor((p.y + h2(p.x, 3.0) * 8.0) / 8.0));
		if (hair > 0.95 - lush * 0.35) { c = mix(c, vec3(0.92, 0.55, 0.48), 0.65); }
		if (h2(floor(p.x / 3.0), floor(p.y / 3.0)) > 0.985) { c *= 0.45; }
		return c;
	}
	// Миазма: лиловый мох со светящимися нитями
	vec3 m = meadow(p, w, lush * 0.7);
	float l = dot(m, vec3(0.3, 0.55, 0.15));
	vec3 c = mix(vec3(0.075, 0.045, 0.105), mix(vec3(0.42, 0.22, 0.52), vec3(0.18, 0.42, 0.42), big), l * 2.2);
	if (h2(floor(p.x / 2.0), floor(p.y / 2.0)) > 0.990) { c = vec3(0.45, 1.0, 0.80) * (0.55 + 0.45 * sin(time * 2.0 + r * 9.0)); }
	return c;
}

vec3 stone(vec2 p, vec2 w, vec3 tint) {
	if (planet == 1) { tint *= vec3(0.92, 1.02, 1.18); }
	if (planet == 2) { tint *= vec3(0.78, 0.60, 0.56); }
	if (planet == 3) { tint *= vec3(0.92, 0.80, 1.12); }
	if (planet == 0) { tint *= mix(vec3(1.05, 1.02, 0.92), vec3(0.62, 0.92, 0.66), smoothstep(0.52, 0.70, vn(w * 0.8 + 44.0))); }
	if (planet == 4) { tint *= vec3(0.62, 0.72, 1.12); }
	if (planet == 5) { tint *= mix(vec3(0.62, 0.92, 0.92), vec3(1.25, 0.70, 0.66), smoothstep(0.60, 0.72, vn(w * 0.7 + 19.0))); }
	if (planet == 6) { tint *= mix(vec3(1.45, 1.22, 1.00), vec3(1.10, 0.42, 0.42), smoothstep(0.42, 0.60, vn(w * 0.6 + 29.0))); }
	float a = vn(w * 0.9);
	float b = vn(w * 2.3 + 7.0);
	float crack = abs(vn(w * 1.5 + 20.0) - 0.5);
	float v = 0.35 + a * 0.5 + b * 0.3 + (h2(p.x, p.y) - 0.5) * 0.15;
	if (crack < 0.03) { v *= 0.45; }
	return tint * v;
}

vec3 bricks(vec2 p, vec3 tint) {
	float row = floor(p.y / 4.0);
	float bx = p.x + mod(row, 2.0) * 3.0;
	float v = 0.75 + 0.45 * h2(floor(bx / 6.0), row);
	if (mod(p.y, 4.0) < 1.0 || mod(bx, 6.0) < 1.0) { v *= 0.45; }
	return tint * v;
}

// планета проросла в бункер: up = 0 пол, 1 стена
vec3 grown(vec3 c, vec2 p, vec2 w, float up) {
	float a = vn(w * 0.55 + 61.0) * 0.65 + vn(w * 1.7 + 12.0) * 0.35;
	float r = h2(p.x, p.y);
	float k = smoothstep(0.50, 0.62, a + up * 0.06);
	if (bplanet == 0) {
		// корни и мох
		if (up > 0.5 || a > 0.56) { c = mix(c, vec3(0.10, 0.23, 0.10) * (0.7 + 0.6 * r), k * 0.75); }
		if (abs(vn(w * 0.9 + 5.0) - 0.5) < 0.014) { c = vec3(0.24, 0.17, 0.10) * (0.8 + 0.4 * r); }
	} else if (bplanet == 1) {
		c *= vec3(0.86, 1.0, 1.18);
		c = mix(c, vec3(0.62, 0.74, 0.84) * (0.75 + 0.35 * r), k * 0.80);
		if (abs(vn(w * 1.3 + 5.0) - 0.5) < 0.012) { c = vec3(0.75, 0.92, 1.0); }
	} else if (bplanet == 2) {
		c *= vec3(1.02, 0.80, 0.72);
		float cr = min(abs(vn(w * 0.8 + 13.0) - 0.5), abs(vn(w * 1.9 + 3.0) - 0.5) * 1.6);
		if (cr < 0.030) { c *= 0.45; }
		if (cr < 0.016 && a > 0.42) { c = vec3(1.0, 0.42, 0.08) * (0.70 + 0.30 * sin(time * 1.8 + a * 20.0)); }
	} else if (bplanet == 3) {
		c = mix(c * vec3(0.95, 0.88, 1.10), vec3(0.30, 0.15, 0.36) * (0.7 + 0.6 * r), k * 0.80);
		if (h2(floor(p.x / 2.0), floor(p.y / 2.0)) > 0.985 && a > 0.46) { c = vec3(0.45, 1.0, 0.80) * (0.55 + 0.45 * sin(time * 2.0 + r * 9.0)); }
	} else if (bplanet == 4) {
		c *= vec3(0.78, 0.88, 1.18);
		float wr = abs(vn(w * 0.7 + 23.0) - 0.5);
		if (wr < 0.028) { c = vec3(0.10, 0.09, 0.07); }
		if (wr < 0.012) { c = mix(vec3(0.55, 0.40, 0.16), vec3(0.60, 0.95, 1.0), smoothstep(0.85, 1.0, fract(a * 6.0 - time * 0.6))); }
	} else if (bplanet == 5) {
		c *= vec3(0.70, 1.02, 1.05);
		c = mix(c, vec3(0.05, 0.20, 0.20) * (0.8 + 0.5 * r), k * 0.6);
		if (a > 0.60 && h2(floor(p.x / 3.0), floor(p.y / 3.0) + 11.0) > 0.70) { c = mix(vec3(0.90, 0.42, 0.40), vec3(0.95, 0.75, 0.50), r) * 0.8; }
		if (abs(vn(w * 0.9 + vec2(time * 0.14, 0.0)) - vn(w * 0.9 - vec2(time * 0.11, 7.0))) < 0.03) { c += vec3(0.03, 0.08, 0.08); }
	} else if (bplanet == 6) {
		float beat = pow(0.5 + 0.5 * sin(time * 3.4), 6.0);
		c = mix(c * vec3(1.12, 0.82, 0.80), vec3(0.42, 0.10, 0.12) * (0.7 + 0.5 * r), smoothstep(0.44, 0.56, a) * 0.88);
		if (abs(vn(w * 1.1 + 5.0) - 0.5) < 0.016 && a > 0.42) { c = vec3(0.85, 0.16, 0.18) * (0.55 + 0.6 * beat); }
	}
	return c;
}

vec3 bfloor(vec2 p, vec2 w, vec2 l) {
	vec3 c;
	if (btheme == 0) {
		c = vec3(0.185, 0.180, 0.165) * (0.75 + 0.35 * vn(w * 1.4) + 0.2 * h2(p.x, p.y));
		if (mod(p.x, 30.0) < 1.0 || mod(p.y, 30.0) < 1.0) { c *= 0.5; }
	} else if (btheme == 1) {
		float ck = mod(floor(w.x) + floor(w.y), 2.0);
		c = mix(vec3(0.20, 0.235, 0.25), vec3(0.27, 0.31, 0.325), ck) * (0.88 + 0.16 * h2(p.x, p.y));
		if (l.x < 0.7 || l.y < 0.7) { c *= 0.7; }
	} else if (btheme == 2) {
		float pl = floor(p.y / 5.0);
		c = vec3(0.225, 0.175, 0.115) * (0.70 + 0.45 * h2(pl, floor((p.x + pl * 17.0) / 34.0)) + 0.12 * h2(floor(p.x / 3.0), p.y));
		if (mod(p.y, 5.0) < 1.0) { c *= 0.5; }
	} else if (btheme == 4) {
		// стальной настил на дне, в щелях голубая вода
		c = vec3(0.13, 0.20, 0.235) * (0.75 + 0.3 * vn(w * 1.4) + 0.15 * h2(p.x, p.y));
		if (mod(p.x, 15.0) < 1.0 || mod(p.y, 15.0) < 1.0) { c = vec3(0.04, 0.16, 0.20); }
		if (length(mod(p, 15.0) - 3.0) < 1.2) { c *= 1.8; }
	} else if (btheme == 5) {
		// палуба: светлые плиты, посередине коридора бежит дорожка к мостику
		vec2 q = mod(p, 30.0);
		c = (vec3(0.105, 0.115, 0.135) + trim_b * 0.29) * (0.86 + 0.12 * h2(floor(p.x / 30.0), floor(p.y / 30.0)) + 0.08 * h2(p.x, p.y));
		if (q.x < 1.0 || q.y < 1.0) { c *= 0.45; }
		else if (q.x < 2.0 || q.y < 2.0) { c *= 1.35; }
		if (length(mod(p, 15.0) - 4.0) < 1.1) { c *= 0.6; }
		if (w.y > 21.8 && w.y < 22.2 && w.x > 14.0 && w.x < 55.0) {
			c = fract(w.x * 0.5 - time * 0.5) < 0.35 ? trim_a * 1.15 : trim_a * 0.14;
		}
		float rb = length(w - vec2(60.5, 22.5));
		if (abs(rb - 3.4) < 0.09) { c = vec3(0.30, 0.80, 0.95); } return c;
	} else {
		c = vec3(0.165, 0.125, 0.125) * (0.7 + 0.4 * vn(w * 1.5) + 0.2 * h2(p.x, p.y));
		if (vn(w * 0.9 + 12.0) > 0.60) { c = vec3(0.27, 0.05, 0.09) * (0.6 + 0.7 * vn(w * 3.0)); }
	}
	return grown(c, p, w, 0.0);
}

float tall(int t) { return t == 51 ? 2.3 : t == 14 ? 1.2 : (t == 18 ? 0.8 : (t == 20 ? 0.7 : (t == 26 ? 0.8 : (t == 59 ? 1.6 : (t == 65 ? 0.45 : 0.0))))); }

vec3 land(int id, vec2 p, vec2 w) {
	float r = h2(p.x, p.y);
	float n = vn(w * 1.2);
	if (id == 4) {
		vec3 c = mix(vec3(0.20, 0.165, 0.12), vec3(0.30, 0.25, 0.18), n) * (0.75 + r * 0.45);
		if (planet == 1) { c = mix(vec3(0.24, 0.27, 0.32), vec3(0.40, 0.44, 0.50), n) * (0.8 + r * 0.35); }
		if (planet == 2) { c *= vec3(1.0, 0.78, 0.68); }
		if (planet == 3) { c *= vec3(0.95, 0.80, 1.15); }
		if (planet == 4) { c = mix(vec3(0.17, 0.17, 0.22), vec3(0.30, 0.29, 0.34), n) * (0.75 + r * 0.45); }
		if (planet == 5) { c = mix(vec3(0.27, 0.28, 0.22), vec3(0.46, 0.44, 0.33), n) * (0.75 + r * 0.4); }
		if (planet == 6) { c = mix(vec3(0.42, 0.21, 0.18), vec3(0.62, 0.36, 0.30), n) * (0.75 + r * 0.4); }
		float st = h2(floor(p.x / 3.0), floor(p.y / 2.0));
		if (st > 0.93) { c = vec3(0.42, 0.40, 0.35) * (0.7 + 0.4 * r); }
		return c;
	}
	if (id == 11 && planet == 5) { return mix(vec3(0.24, 0.27, 0.22), vec3(0.42, 0.42, 0.32), n) * (0.80 + 0.12 * sin(w.y * 6.0 + n * 6.0) + r * 0.25); }
	if (id == 11) { return mix(vec3(0.30, 0.27, 0.19), vec3(0.42, 0.38, 0.27), n) * (0.8 + r * 0.35); }
	if (id == 24 && planet == 1) { return mix(grass(p, w, 0.0), vec3(0.13, 0.13, 0.14), 0.35 + 0.5 * n); }
	if (id == 24 && planet != 1) { return vec3(0.085, 0.075, 0.068) * (0.6 + n * 0.8 + r * 0.6); }
	if (id == 14 || id == 15 || id == 16 || id == 52) {
		if (id == 14) { return stone(p, w, vec3(0.30, 0.34, 0.36)); }
		float st = h2(floor(p.x / 3.0), floor(p.y / 2.0) + 50.0);
		if (st > 0.72) { return vec3(0.34, 0.37, 0.37) * (0.6 + 0.5 * r); }
		return grass(p, w, 0.0) * 0.8;
	}
	if (id == 13) { return grass(p, w, 0.0) * mix(vec3(1.25, 1.1, 0.8), vec3(0.8), n); }
	if (id == 17) { return mix(grass(p, w, 0.0), vec3(0.16, 0.20, 0.15), n * 0.7); }
	if (id == 23) {
		float f = vn(vec2(p.x * 0.35, p.y * 0.25 + time * 6.0));
		return mix(vec3(0.75, 0.16, 0.02), vec3(1.0, 0.85, 0.3), f * f);
	}
	if (id == 5 || id == 6) { return grass(p, w, 0.2) * 0.5; }
	if (id == 3) {
		float fx = floor(p.x / 3.0);
		float fy = floor(p.y / 3.0);
		float fh = h2(fx, fy + 300.0);
		vec2 q = mod(p, 3.0);
		if (fh > 0.86 && !(q.x > 1.5 && q.y > 1.5)) {
			float k = fract(fh * 91.0);
			vec3 fc = k < 0.3 ? vec3(0.92, 0.45, 0.62) : (k < 0.55 ? vec3(0.95, 0.83, 0.38) : (k < 0.8 ? vec3(0.85, 0.92, 0.95) : vec3(0.60, 0.50, 0.95)));
			return fc * (0.75 + 0.3 * r);
		}
		return grass(p, w, 0.2);
	}
	return grass(p, w, id == 2 ? 1.0 : (id == 7 ? 0.6 : (id == 1 ? 0.25 : 0.0)));
}

void fragment() {
	vec2 p = floor(UV * screen) + ofs_px;
	vec2 w = (p + 0.5) / 15.0;
	int base = tid(w);
	// камера под наклоном: у скал и стен видна высота — верх сдвинут вверх, снизу лицевая грань
	int tl = 0;
	float rise = 0.0;
	for (int k = 0; k <= 11; k++) {
		float dh = float(k) * 0.2;
		int q = tw(w + vec2(0.0, dh));
		if (q != 14 && q != 51 && tall(q) > dh) { tl = q; rise = dh; }
	}
	// скалы: контур искривлён шумом, чтобы не было квадратных ступенек
	vec2 rw0 = w + vec2((vn(w * 1.15) - 0.5) * 0.85 + (vn(w * 3.2 + 8.0) - 0.5) * 0.28, (vn(w * 1.3 + 50.0) - 0.5) * 0.45);
	if (tl == 0 && (!hard(base) || base == 51)) {
		for (int k = 0; k <= 11; k++) {
			float dh = float(k) * 0.2;
			int q = tid(rw0 + vec2(0.0, dh));
			if ((q == 14 || q == 51) && tall(q) > dh) { tl = q; rise = dh; }
		}
	}
	int id = base;
	if (!hard(base)) {
		vec2 jw = w + (vec2(vn(w * 0.9), vn(w * 0.9 + 31.0)) - 0.5) * 1.1 + (vec2(h2(p.x, p.y), h2(p.y, p.x)) - 0.5) * 0.25;
		int j = tid(jw);
		if (!hard(j)) { id = j; }
	}
	vec2 l = fract(w) * 10.0; // пиксель внутри тайла
	vec3 c;
	bool sea = false;
	bool deep = false; // открытый космос
	if (tl != 0) {
		float hh = tall(tl);
		int up = tw(w + vec2(0.0, hh));
		bool top = up == tl;
		vec3 tint = (tl == 59 || tl == 65) ? vec3(0.42, 0.43, 0.41) : tl == 51 ? vec3(0.40, 0.44, 0.46) : tl == 14 ? vec3(0.34, 0.39, 0.42) : (tl == 18 ? vec3(0.44, 0.47, 0.46) : (tl == 20 ? vec3(0.40, 0.45, 0.50) : vec3(0.32, 0.37, 0.44)));
		if (tl == 26) {
			bool edge = false;
			for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) { if (tw(w + vec2(float(x), float(y) + hh)) != 26) { edge = true; } } }
			if (!edge && top) { tint = vec3(0.0); sea = btheme == 4; deep = btheme == 5; }
		}
		bool rim = top && tw(w + vec2(0.0, hh + 0.14)) != tl;
		if (tl == 14 || tl == 51) {
			vec2 tp = rw0 + vec2(0.0, hh);
			top = tall(tid(tp)) >= hh - 0.05;
			rim = top && tall(tid(tp + vec2(0.0, 0.16))) < hh - 0.05;
			// расстояние до края уступа слева, справа и сзади
			float eL = 9.0; float eR = 9.0; float eU = 9.0;
			for (int i = 5; i >= 1; i--) {
				float sd = float(i) * 0.15;
				if (tall(tid(tp + vec2(-sd, 0.0))) < hh - 0.05) { eL = sd; }
				if (tall(tid(tp + vec2(sd, 0.0))) < hh - 0.05) { eR = sd; }
				if (tall(tid(tp + vec2(0.0, -sd))) < hh - 0.05) { eU = sd; }
			}
			float ragged = (vn(w * 2.6 + 11.0) - 0.5) * 0.35;
			if (top) {
				c = stone(p, w, tint * 1.18);
				bool flat_ = eL + ragged > 0.62 && eR + ragged > 0.62 && eU > 0.45;
				if (flat_ && planet == 1 && vn(w * 1.3 + 5.0) > 0.30) { c = mix(c, vec3(0.62, 0.70, 0.78) * (0.85 + 0.25 * h2(p.x, p.y)), 0.85); }
				else if (flat_) {
					// плато темнее земли и без травы: сразу видно, что туда не зайти
					c = stone(p, w, tint) * vec3(0.60, 0.64, 0.70);
					float pl = vn(w * 0.55 + 21.0);
					if (fract(pl * 5.0) < 0.10) { c *= 0.45; }
					if (vn(w * 1.2 + 70.0) > 0.70) { c = mix(c, vec3(0.06, 0.12, 0.09), 0.6); }
				}
				// боковые скаты: левый на солнце, правый в тени, с бороздами вниз
				float groove = 0.72 + 0.56 * h2(floor(w.y * 4.5 + vn(w * 2.0) * 1.5), 7.0);
				if (eR + ragged <= 0.62) { c = stone(p, vec2(w.x * 0.8, w.y * 2.2), tint) * 0.40 * groove; }
				else if (eL + ragged <= 0.62) { c = stone(p, vec2(w.x * 0.8, w.y * 2.2), tint) * 1.28 * groove; }
				// светлая кромка по всему краю и чёрный контур снаружи
				float em = min(eL, min(eR, eU));
				if (em < 0.31) { c = tint * (eR < 0.31 ? 0.95 : 1.75); }
				if (em < 0.16) { c = vec3(0.012, 0.016, 0.020); }
			} else {
				// обрыв: грани, слои породы, у подножия темнее
				c = stone(p, vec2(w.x * 2.4, w.y * 0.6), tint * 0.72);
				float col_id = floor(rw0.x * 2.3 + vn(vec2(w.x * 1.7, floor(w.y * 1.3))) * 1.2);
				float facet = h2(col_id, floor(w.y * 0.7));
				c *= 0.50 + 0.85 * facet;
				if (fract(rw0.x * 2.3 + vn(vec2(w.x * 1.7, floor(w.y * 1.3))) * 1.2) < 0.10) { c *= 0.45; }
				float strata = fract(w.y * 1.6 + vn(vec2(w.x * 0.8, 4.0)) * 1.3);
				if (strata < 0.12) { c *= 0.60; }
				float hk = clamp(rise / hh, 0.0, 1.0);
				c *= 0.42 + 0.68 * (1.0 - hk) ;
				if (hk > 0.93) { c *= 0.5; }
			}
			if (rim) { c = tint * 1.9; }
			rim = false;
		} else if (top) {
			c = tint * (0.75 + 0.35 * vn(w * 2.0) + 0.15 * h2(p.x, p.y));
		} else {
			c = bricks(p, tint * 0.72);
			if (tl == 20 && h2(floor(p.x / 6.0), floor(p.y / 5.0)) > 0.8) { c = vec3(0.65, 0.32, 0.14) * (0.6 + 0.4 * h2(p.x, p.y)); }
		}
		if (rim) { c = tint * 1.5; }
		if ((tl == 26 || tl == 59 || tl == 65) && !top) {
			// лицевая грань стены бункера: панели, полоса, лампы, трещины
			float fy = 1.0 - rise / hh;
			vec2 bw = w + vec2(0.0, rise);
			int real = tid(bw);
			vec2 bl = fract(vec2(w.x, w.y)) * 15.0;
			vec3 wt = btheme == 0 ? vec3(0.32, 0.31, 0.28) : (btheme == 1 ? vec3(0.36, 0.43, 0.46) : (btheme == 2 ? vec3(0.25, 0.31, 0.22) : (btheme == 5 ? trim_b : btheme == 4 ? vec3(0.22, 0.36, 0.42) : vec3(0.30, 0.21, 0.21))));
			vec3 ws = btheme == 0 ? vec3(0.62, 0.48, 0.14) : (btheme == 1 ? vec3(0.12, 0.62, 0.58) : (btheme == 2 ? vec3(0.50, 0.46, 0.30) : (btheme == 5 ? trim_a : btheme == 4 ? vec3(0.85, 0.55, 0.15) : vec3(0.45, 0.07, 0.12))));
			c = wt * (0.75 + 0.35 * h2(floor(p.x / 15.0), floor(bw.y)));
			if (mod(p.x, 15.0) < 1.0) { c *= 0.45; }
			if (tl == 59) {
				// задняя стена здания: окна-лампы, труба под потолком, щитки
				float cx = mod(floor(w.x), 4.0);
				if (fy > 0.86 && fy < 0.93) { c = vec3(0.50, 0.52, 0.52); }
				if (cx < 1.0 && abs(bl.x - 7.5) < 5.0 && fy > 0.50 && fy < 0.78) { c = abs(bl.x - 7.5) < 0.6 ? wt * 0.4 : vec3(1.0, 0.90, 0.62); }
				if (cx > 1.5 && cx < 2.5 && abs(bl.x - 7.5) < 4.0 && fy > 0.40 && fy < 0.72) { c = wt * 1.5; if (abs(bl.x - 9.0) < 1.0 && fy > 0.60) { c = vec3(0.3, 1.0, 0.5); } }
			}
			if (btheme != 5) { c = grown(c, p, vec2(w.x, w.y * 1.6), 1.0); }
			if (tl != 65 && fy < 0.25) { c = btheme == 0 ? (mod(p.x + p.y, 6.0) < 3.0 ? ws : vec3(0.09)) : ws * (0.8 + 0.3 * h2(p.x, p.y)); }
			if (btheme == 3 && vn(w * 1.7 + 4.0) > 0.52) { c = vec3(0.40, 0.06, 0.12) * (0.6 + 0.7 * vn(w * 5.0)); }
			if (real == 30 || real == 49) {
				if (abs(bl.x - 7.5) < 4.5 && fy > 0.35 && fy < 0.80) { c = real == 30 ? vec3(1.0, 0.95, 0.75) : vec3(0.13, 0.14, 0.15); }
			} else if (real == 42) {
				float cr = abs(bl.x - 7.5 + (vn(vec2(p.y * 0.5, 3.0)) - 0.5) * 9.0);
				float cr2 = abs(bl.x - 4.0 + (vn(vec2(p.y * 0.4, 9.0)) - 0.5) * 8.0);
				if (min(cr, cr2) < 1.2) { c = vec3(0.01); } else { c = mix(c, vec3(0.30, 0.25, 0.20), 0.6); }
			}
		}
		if ((tl == 18 || tl == 20) && vn(w * 1.1 + 90.0) > 0.64) { c = mix(c, vec3(0.12, 0.28, 0.18), 0.6); }
	} else if (id == 53) {
		// лёд: голубые разводы, трещины, занесённые снегом края
		float n = vn(w * 0.7);
		c = mix(vec3(0.20, 0.33, 0.44), vec3(0.42, 0.58, 0.68), n);
		float cr = min(abs(vn(w * 0.9 + 3.0) - 0.5), abs(vn(w * 1.7 + 31.0) - 0.5) * 1.6);
		if (cr < 0.012) { c = vec3(0.72, 0.84, 0.92); }
		float sheen = fract((w.x + w.y * 0.6) * 0.22 + vn(w * 0.3) * 0.8);
		if (sheen < 0.05) { c += 0.13; }
		if (void_tile == 26) { c = mix(c, bfloor(p, w, l), 0.25); }
		else if (vn(w * 1.4 + 60.0) > 0.66) { c = mix(c, grass(p, w, 0.0), 0.7); }
	} else if (wet(id) && planet == 2) {
		// лава: корка плывёт, в трещинах жар
		vec2 fl = w + vec2(time * 0.10, time * 0.05);
		float crust = vn(fl * 1.1) * 0.6 + vn(fl * 2.6 + 9.0) * 0.4;
		float vein = 1.0 - smoothstep(0.0, 0.16, abs(crust - 0.5));
		float hot = id == 8 ? 0.35 : (id == 9 ? 0.75 : 1.0);
		c = mix(vec3(0.12, 0.045, 0.035), vec3(0.85, 0.22, 0.03), hot * smoothstep(0.35, 0.75, crust));
		c = mix(c, vec3(1.0, 0.72, 0.22), vein * hot * (0.75 + 0.25 * sin(time * 2.0 + crust * 12.0)));
		if (id == 8) { c = mix(c, vec3(0.15, 0.10, 0.09), 0.45); }
	} else if (wet(id)) {
		float depth = id == 8 ? 0.0 : (id == 9 ? 0.6 : 1.0);
		float rip = sin(w.y * 7.0 + sin(w.x * 1.3 + time * 0.8) * 1.6 + time * 1.4) * 0.5 + 0.5;
		float n = vn(w * 0.8 + vec2(time * 0.12, 0.0));
		c = mix(vec3(0.085, 0.19, 0.22), vec3(0.020, 0.050, 0.095), depth);
		c += vec3(0.05, 0.10, 0.13) * pow(rip, 6.0) * (0.4 + n);
		// отражение берега: зеркалим то, что выше линии воды
		vec2 rw = w + vec2(sin(w.y * 9.0 + time * 2.0) * 0.10, 0.0);
		for (int k = 1; k <= 4; k++) {
			float up = float(k) * 0.6;
			int s = tid(rw - vec2(0.0, up));
			if (!wet(s)) {
				float fade = 1.0 - up / 3.0;
				vec3 rc = (s == 5 || s == 6) ? vec3(0.07, 0.22, 0.17) : ((s == 14 || s == 51) ? vec3(0.20, 0.22, 0.24) : vec3(0.10, 0.22, 0.17));
				rc *= 0.5 + vn(vec2(w.x * 3.0, w.y * 1.2 + time * 0.5));
				c = mix(c, rc, fade * 0.65);
				break;
			}
		}
		if (planet == 3) { c = vec3(c.g * 0.75, c.g * 1.5 + 0.03, c.b * 0.55) + vec3(0.02, 0.05, 0.0) * rip; }
		if (planet == 1) { c = c * 0.7 + vec3(0.0, 0.01, 0.03); }
		if (planet == 4) {
			// ртутная вода: стальной блеск и искры
			c = vec3(c.g * 0.75, c.g * 0.95, c.b * 1.35) + vec3(0.10, 0.13, 0.20) * pow(rip, 9.0);
			if (fract(n * 4.0 - time * 0.5) < 0.03) { c = vec3(0.55, 0.85, 1.0); }
		}
		if (planet == 5) {
			// рассол светится изнутри
			c = mix(c, vec3(0.02, 0.36, 0.36), 0.40 + 0.25 * depth) + vec3(0.02, 0.16, 0.14) * pow(rip, 5.0);
		}
		if (planet == 6) {
			// кровь: густая, с тёмными сгустками
			c = mix(vec3(0.42, 0.035, 0.050), vec3(0.20, 0.010, 0.030), depth) * (0.75 + 0.6 * n) + vec3(0.40, 0.10, 0.09) * pow(rip, 9.0);
		}
		if (h2(floor(p.x / 2.0), p.y) > 0.996 && sin(time * 2.0 + h2(p.y, p.x) * 40.0) > 0.3) { c = vec3(0.65, 0.80, 0.90); }
		// пена у берега
		if (id == 8 && !wet(tid(w + vec2(0.0, -0.25)))) { c += vec3(0.16, 0.20, 0.20) * rip; }
	} else if (id == 12) {
		float seam = mod(p.x, 4.0) < 1.0 ? 0.45 : 1.0;
		c = vec3(0.42, 0.29, 0.17) * (0.65 + 0.5 * h2(floor(p.x / 4.0), floor(w.y))) * seam;
		if (wet(tid(w + vec2(0.0, -0.2))) || wet(tid(w + vec2(0.0, 0.2)))) { c = vec3(0.55, 0.40, 0.25); }
		} else if (id == 60) {
		// пол здания — как в бункере под ним, только светлее
		c = bfloor(p, w, l) * 1.25;
	} else if (id == 61) {
		c = vec3(0.30, 0.31, 0.32) * (0.8 + 0.2 * h2(p.x, p.y));
		if (mod(p.x + p.y, 5.0) < 1.0 || mod(p.x - p.y, 5.0) < 1.0) { c *= 0.62; }
	} else if (id == 58 || id == 56 || id == 54 || id == 55 || id == 57) {
		// бетон ракетной станции
		c = vec3(0.23, 0.245, 0.255) * (0.8 + 0.25 * vn(w * 1.3) + 0.15 * h2(p.x, p.y));
		if (mod(p.x, 30.0) < 1.0 || mod(p.y, 30.0) < 1.0) { c *= 0.55; }
		vec2 e = w - pad;
		float rr = length(e * vec2(1.0, 1.25));
		if (abs(rr - 3.6) < 0.10 || abs(rr - 2.4) < 0.06) { c = vec3(0.80, 0.60, 0.16); }
		if ((abs(e.x) > 6.0 || abs(e.y) > 4.0) && abs(e.x) < 7.0 && abs(e.y) < 5.0) { c = mod(p.x + p.y, 12.0) < 6.0 ? vec3(0.62, 0.47, 0.12) : vec3(0.08); }
		if (planet == 1 && vn(w * 1.1) > 0.62) { c = mix(c, vec3(0.55, 0.62, 0.70), 0.7); }
	} else if (id == 19 || id == 21 || id >= 25 || id == 22) {
		vec3 tint = id == 19 ? vec3(0.17, 0.18, 0.17) : vec3(0.165, 0.18, 0.205);
		c = tint * (0.75 + 0.3 * vn(w * 1.7) + 0.2 * h2(p.x, p.y));
		if (id >= 25) {
			c = bfloor(p, w, l);
		} else if (l.x < 1.0 || l.y < 1.0) { c *= 0.6; }
		if (id == 22) {
			float d = length(l - 5.0);
			d = 9.0;
			c = vec3(0.30, 0.31, 0.32) * (0.8 + 0.2 * h2(p.x, p.y));
			if (mod(p.x + p.y, 5.0) < 1.0 || mod(p.x - p.y, 5.0) < 1.0) { c *= 0.62; }
			c = d < 4.8 ? (d > 3.6 ? vec3(0.95, 0.72, 0.20) : vec3(0.05, 0.05, 0.06)) : c;
		} else if (id == 27) {
			c = vec3(0.30, 0.31, 0.32) * (0.8 + 0.2 * h2(p.x, p.y));
			if (mod(p.x + p.y, 5.0) < 1.0 || mod(p.x - p.y, 5.0) < 1.0) { c *= 0.62; }
		} else if (id == 31) {
			if (abs(l.y - 5.0) < 1.6) { c = vec3(0.35, 0.40, 0.44) * (l.y < 5.0 ? 1.3 : 0.8); }
		} else if (id == 40 || id == 41) {
			// решётка под током
			bool bar = mod(l.x, 2.5) < 0.9 || mod(l.y, 2.5) < 0.9;
			c = bar ? vec3(0.30, 0.31, 0.33) : vec3(0.03);
			if (l.x < 0.8 || l.y < 0.8 || l.x > 9.2 || l.y > 9.2) { c = vec3(0.50, 0.38, 0.10); }
			if (id == 40) {
				float ph = mod(simtime, 2.4);
				if (ph < 1.1) {
					float z = h2(floor(p.x / 2.0) + floor(time * 24.0) * 7.0, p.y);
					vec3 zc = bplanet == 2 ? vec3(1.0, 0.55, 0.12) : (bplanet == 3 ? vec3(0.65, 1.0, 0.45) : (bplanet == 6 ? vec3(1.0, 0.85, 0.72) : (bplanet == 1 ? vec3(0.90, 0.98, 1.0) : vec3(0.55, 0.90, 1.0))));
					if (z > 0.62) { c = zc; } else { c += vec3(0.05, 0.16, 0.24); }
				} else if (ph > 1.9) { c += vec3(0.32, 0.14, 0.02); }
			}
		} else if (id == 50 || id == 44) {
			float sl = vn(w * 2.4 + 5.0);
			vec3 slc = bplanet == 3 ? vec3(0.34, 0.16, 0.44) : (bplanet == 6 ? vec3(0.50, 0.10, 0.12) : vec3(0.34, 0.05, 0.10));
			if (sl > 0.32) { c = slc * (0.6 + sl * 0.8 + 0.12 * sin(time * 2.0 + w.x * 4.0)); }
		}
	} else {
		c = land(id, p, w);
	}
	if (deep) {
		// космос: туманность, звёзды двух слоёв и планета, всё отстаёт от палубы
		vec2 sp = floor(p - ofs_px * 0.75);
		c = vec3(0.006, 0.008, 0.016) + vec3(0.050, 0.022, 0.075) * smoothstep(0.42, 0.85, vn(sp * 0.012)) + vec3(0.010, 0.040, 0.055) * smoothstep(0.45, 0.85, vn(sp * 0.017 + 40.0));
		float s1 = h2(floor(sp.x / 2.0), floor(sp.y / 2.0));
		if (s1 > 0.9965) { c = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.80, 0.55), fract(s1 * 7777.0)) * (0.7 + 0.5 * sin(time * 2.0 + s1 * 9000.0)) * 1.6; }
		vec2 sq = floor(p - ofs_px * 0.55);
		if (h2(sq.x, sq.y) > 0.9990) { c = vec3(1.5); }
		vec2 pc = (p - ofs_px * 0.82 - vec2(150.0, 330.0)) / 230.0;
		float pr = length(pc);
		if (pr < 1.0) {
			float lit = clamp(dot(vec3(pc, sqrt(1.0 - pr * pr)), normalize(vec3(-0.5, -0.75, 0.5))), 0.0, 1.0);
			vec2 dp = floor(p - ofs_px * 0.82);
			float di = h2(dp.x, dp.y) - 0.5;
			vec2 gl = vec2(pc.x / (0.35 + 0.65 * sqrt(1.0 - pr * pr)), pc.y / (0.60 + 0.40 * sqrt(1.0 - pr * pr)));
			vec2 gm = gl * vec2(3.0, 3.8) + vec2(time * 0.02, 0.0);
			float land_ = vn(gm) * 0.50 + vn(gm * 2.3 + 7.0) * 0.26 + vn(gm * 5.1 + 3.0) * 0.15 + vn(gm * 11.0) * 0.09 + di * 0.035;
			float ice = abs(pc.y) + 0.12 * vn(gm * 4.0 + 20.0);
			vec3 pal = orb * 0.20;
			if (land_ > 0.43) { pal = orb * 0.32; }
			if (land_ > 0.49) { pal = mix(orb, vec3(0.42, 0.36, 0.30), 0.45) * 0.62; }
			if (land_ > 0.56) { pal = mix(orb, vec3(0.55, 0.50, 0.42), 0.30) * 0.86; }
			if (land_ > 0.65) { pal = mix(orb, vec3(1.0), 0.35); }
			if (ice > 0.93) { pal = mix(orb, vec3(1.0), 0.65); }
			// свет ложится ступенями
			float ls = floor((lit + di * 0.09) * 9.0 + 0.5) / 9.0;
			c = pal * (0.05 + 1.15 * ls);
			vec2 cm = gl * vec2(2.2, 7.0) + vec2(time * 0.05 + 9.0, 4.0);
			float cl = vn(cm) * 0.55 + vn(cm * 2.4) * 0.28 + vn(cm * 5.3) * 0.17 + di * 0.05;
			if (cl > 0.60) { c = mix(c, vec3(0.92, 0.95, 1.0) * (0.04 + ls), cl > 0.66 ? 0.62 : 0.30); }
		} else if (pr < 1.06) { c += orb * (1.06 - pr) * 8.0 * clamp(-pc.y * 0.8 + 0.3, 0.0, 1.0); }
		c *= 1.5;
	}
	if (sea) {
		// за стеклом куполов — открытое море: песчаное дно, водоросли, блики
		float n1 = vn(w * 0.45);
		c = mix(vec3(0.010, 0.045, 0.10), vec3(0.018, 0.085, 0.15), n1);
		float wd = h2(floor(p.x / 3.0 + sin(time + w.y * 2.0)), floor(w.y / 2.0));
		if (wd > 0.93 && n1 > 0.5) { c = vec3(0.03, 0.16, 0.12); }
	}
	if (flood > 0.02 && void_tile == 26 && tl == 0) {
		float rp = abs(vn(w * 1.3 + vec2(time * 0.5, -time * 0.3)) - 0.5);
		c = mix(c, vec3(0.04, 0.24, 0.33), 0.15 + 0.35 * flood);
		if (rp < 0.016 * flood) { c += vec3(0.08, 0.17, 0.18); }
	}
	// тени: длинная вправо от скал, короткая у стен, затемнение у подножия
	if (tl == 0 && (!hard(id) || id == 19 || id == 21 || id == 25 || id == 26 || id == 60)) {
		int s0 = tw(w + vec2(-0.3, -0.5));
		if (s0 == 18 || s0 == 20 || s0 == 26 || s0 == 59 || s0 == 65) { c *= 0.5; }
		float sh = 1.0;
		for (int i = 6; i >= 1; i--) {
			float k = float(i);
			int q = tid(rw0 + vec2(-0.30 * k, -0.06 * k));
			float th = tall(q);
			if ((q == 14 || q == 51) && th * 0.9 > 0.30 * k) { sh = 0.36 + 0.07 * k; }
		}
		if (tall(tid(rw0 + vec2(0.0, -0.32))) > 1.0) { sh = min(sh, 0.50); }
		c *= sh;
	}
	COLOR = vec4(c, 1.0);
}
