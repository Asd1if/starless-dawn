shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 top = vec3(0.1, 0.2, 0.4);
uniform vec3 low = vec3(0.5, 0.6, 0.7);
uniform vec3 orb = vec3(0.8, 0.5, 0.3);
uniform vec3 sun_dir = vec3(0.4, 0.6, 0.3);
uniform float stars = 0.0;
uniform float sun = 1.0;
varying vec3 dir;
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h3(vec3(i, 0)), h3(vec3(i + vec2(1, 0), 0)), f.x), mix(h3(vec3(i + vec2(0, 1), 0)), h3(vec3(i + vec2(1, 1), 0)), f.x), f.y);
}
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float y = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(low, top, pow(y, 0.55));
	if (d.y > 0.02) {
		vec2 q = d.xz / (d.y + 0.25) * 1.6 + TIME * 0.006;
		float cl = vn(q) * 0.5 + vn(q * 2.3 + 7.0) * 0.3 + vn(q * 5.1) * 0.2;
		c = mix(c, low * 1.15, smoothstep(0.52, 0.80, cl) * smoothstep(0.02, 0.25, d.y) * 0.55);
		vec3 s = floor(d * 110.0);
		float r = h3(s);
		vec3 off = fract(d * 110.0) - 0.5;
		c += vec3(0.9, 0.95, 1.0) * stars * step(0.9955, r) * smoothstep(0.45, 0.05, length(off)) * (0.7 + 0.3 * sin(TIME * 3.0 + r * 9000.0)) * smoothstep(0.0, 0.2, d.y);
	}
	// соседняя планета висит низко над горизонтом
	vec3 pd = normalize(vec3(-0.75, 0.34, -0.55));
	float a = acos(clamp(dot(d, pd), -1.0, 1.0));
	if (a < 0.16) {
		vec3 n = normalize(d - pd * dot(d, pd)) * (a / 0.16) + pd * sqrt(max(0.0, 1.0 - a * a / 0.0256));
		float l = clamp(dot(n, sun_dir), 0.0, 1.0);
		c = mix(c, orb * (0.10 + l) * (0.75 + 0.5 * vn(vec2(n.y * 9.0, n.x * 2.0))), smoothstep(0.16, 0.156, a) * 0.85);
	}
	float sd = max(0.0, dot(d, sun_dir));
	c += vec3(1.0, 0.92, 0.75) * sun * (smoothstep(0.9988, 0.9994, sd) * 2.0 + pow(sd, 60.0) * 0.25);
	ALBEDO = c;
}
