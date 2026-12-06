shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float cell_size = 45.0;       // metros por célula: maior = buracos maiores e mais raros
uniform float edge_width = 0.07;      // espessura da borda brilhante (em células)
uniform vec4 edge_color : source_color = vec4(0.1, 1.0, 0.3, 1.0);
uniform float edge_energy = 2.0;

varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

vec2 face_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.x > 0.5) return p.zy + vec2(37.0, 11.0);
	if (a.y > 0.5) return p.xz + vec2(91.0, 53.0);
	return p.xy;
}

void fragment() {
	vec2 g = face_uv(lpos, lnorm) / cell_size;
	vec2 ip = floor(g);

	// Voronoi: acha o ponto de origem mais próximo.
	float best = 8.0;
	vec2 best_cell = ip;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = ip + vec2(float(x), float(y));
			float d = distance(g, c + hash22(c));
			if (d < best) {
				best = d;
				best_cell = c;
			}
		}
	}

	// Cada célula abre num ritmo próprio; algumas quase não abrem.
	float r = hash21(best_cell);
	float radius = dissolve * 1.2 * mix(0.25, 1.0, r);
		if (best < radius) {
		discard;
	}
	ALBEDO = vec3(0.0);
}