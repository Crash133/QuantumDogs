shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 color : source_color = vec4(0.1, 1.0, 0.3, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.3;
uniform float cell_size = 2.5;       // metros por "glifo"
uniform float speed = 6.0;           // células por segundo
uniform float period = 20.0;         // comprimento do ciclo do rastro, em células
uniform float energy = 3.5;

varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 face_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	// Deslocamento por face para colunas não se repetirem entre paredes.
	if (a.x > 0.5) return p.zy + vec2(100.0, 0.0);
	if (a.y > 0.5) return p.xz + vec2(0.0, 200.0);
	return p.xy;
}

void fragment() {
	vec2 g = face_uv(lpos, lnorm) / cell_size;
	float col = floor(g.x);
	float row = floor(g.y);
	vec2 f = fract(g);

	float r = hash(vec2(col, 1.0));
	// Só algumas colunas têm chuva; mais colunas com a intensidade.
	float active_col = step(1.0 - mix(0.15, 0.8, intensity), hash(vec2(col, 7.0)));

	// Rastro: cabeça embaixo, cauda apagando para cima.
	float t = fract((row + TIME * speed * (0.5 + r) + r * 50.0) / period);
	float trail = pow(1.0 - t, 3.0);
	float head = smoothstep(0.97, 1.0, 1.0 - t);

	// Glifos que piscam.
	float glyph = step(0.4, hash(vec2(col, row + floor(TIME * (3.0 + r * 8.0)))));

	// Retângulo do glifo dentro da célula.
	float shape = step(0.2, f.x) * step(f.x, 0.8) * step(0.1, f.y) * step(f.y, 0.9);

	vec3 c = color.rgb * trail + vec3(0.7, 1.0, 0.8) * head;
	ALBEDO = c * glyph * shape * active_col * energy * mix(0.4, 1.0, intensity);
}