// Материалы вида от первого лица: 16 бесшовных текстур (art/3d/textures.py), наложенных с трёх сторон.
uniform sampler2DArray fp_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray fp_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
//                         гладк бетон краска сталь скала кора лист ткань плоть грязь трава гравий снег пол дерево лёд
const float SCALE[16] = float[](0.8, 0.45, 0.55, 0.8, 0.38, 0.7, 1.2, 1.6, 0.9, 0.42, 0.62, 0.50, 0.35, 0.5, 0.5, 0.5);
const float BUMP[16] = float[](0.5, 1.0, 0.8, 0.8, 1.3, 1.4, 0.8, 0.7, 1.1, 1.0, 1.0, 1.1, 0.9, 1.0, 1.0, 0.6);

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void one(int k, vec2 u, vec2 gx, vec2 gy, float w, vec3 U, vec3 V, inout vec4 c, inout vec3 n, inout float ao) {
	vec3 q = vec3(u, float(k));
	c += textureGrad(fp_det, q, gx, gy) * w;
	vec4 m = textureGrad(fp_nrm, q, gx, gy);
	vec2 t = (m.rg * 2.0 - 1.0) * BUMP[k] * w;
	n += U * t.x + V * t.y;
	ao += m.a * w;
}

// p, n — точка и нормаль; c — множитель цвета и шероховатость
void tri(int k, vec3 p, vec3 n0, float s, out vec4 c, out vec3 n, out float ao) {
	p *= SCALE[k] * s;
	vec3 b = pow(abs(n0), vec3(5.0));
	b /= b.x + b.y + b.z;
	vec3 dx = dFdx(p); vec3 dy = dFdy(p);
	// вдалеке рельеф мельче точки экрана: гасим его, иначе стены и пол рябят на ходу
	float px = max(length(dx), length(dy));
	float calm = 1.0 - smoothstep(0.006, 0.030, px);
	c = vec4(0.0); n = n0; ao = 0.0;
	if (b.x > 0.08) { one(k, vec2(p.z, -p.y), vec2(dx.z, -dx.y), vec2(dy.z, -dy.y), b.x, vec3(0, 0, 1), vec3(0, -1, 0), c, n, ao); }
	if (b.y > 0.08) { one(k, p.xz, dx.xz, dy.xz, b.y, vec3(1, 0, 0), vec3(0, 0, 1), c, n, ao); }
	if (b.z > 0.08) { one(k, vec2(p.x, -p.y), vec2(dx.x, -dx.y), vec2(dy.x, -dy.y), b.z, vec3(1, 0, 0), vec3(0, -1, 0), c, n, ao); }
	float w = step(0.08, b.x) * b.x + step(0.08, b.y) * b.y + step(0.08, b.z) * b.z;
	c /= w; ao /= w;
	c.rgb *= 2.0;
	// ржавчина — местами, а не ровной сыпью по всей стене
	if (k == 2) { c.rgb = mix(vec3(0.92), c.rgb, 0.18 + 0.82 * smoothstep(0.42, 0.78, vn(p.xz * 1.7 + p.y * 1.3))); }
	n = normalize(mix(n0, n, calm));
	c.a = mix(max(c.a, 0.72), c.a, calm);
}
