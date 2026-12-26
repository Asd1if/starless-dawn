shader_type canvas_item;
// Последний слой 3D-картинки: плёночное зерно, тёмные края, лёгкая расфокусировка цвета, холодные тени.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float hurt = 0.0;
uniform float night = 0.0;
uniform float grain = 0.6;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float e = dot(c, c);
	vec2 s = c * e * 0.010;
	vec3 q = vec3(texture(scr, SCREEN_UV + s).r, texture(scr, SCREEN_UV).g, texture(scr, SCREEN_UV - s).b);
	float l = dot(q, vec3(0.3, 0.59, 0.11));
	q = mix(vec3(l), q, 0.86);
	q = mix(q * mix(vec3(0.86, 0.96, 1.06), vec3(1.0), smoothstep(0.0, 0.5, l)), q * vec3(1.05, 1.0, 0.94), smoothstep(0.45, 1.0, l));
	q = mix(q, q * q * (3.0 - 2.0 * q), 0.35);
	q *= 1.0 - e * (1.05 + 0.35 * night);
	float n = h(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.0) * 100.0) - 0.5;
	q += n * (0.022 + 0.012 * night) * grain * (0.35 + 0.65 * smoothstep(0.0, 0.25, l)) * (1.0 - l * 0.6);
	q = mix(q, vec3(0.45, 0.02, 0.02) * (0.4 + l), hurt * smoothstep(0.08, 0.5, e));
	q += (h(FRAGCOORD.xy) - 0.5) / 255.0;      // прячет ступени в темноте
	COLOR = vec4(max(q, vec3(0.0)), 1.0);
}
