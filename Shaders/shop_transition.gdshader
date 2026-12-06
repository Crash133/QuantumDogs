shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(0.1, 1.0, 0.3, 1.0);
uniform float columns = 56.0;     // colunas na largura da tela
uniform float spread = 0.6;       // quanto as colunas se atrasam entre si
uniform float tail = 0.35;        // comprimento do brilho atrás da cabeça (fração da tela)
uniform float energy = 3.0;
uniform float base_glyphs = 0.0; // brilho dos glifos na área já coberta
uniform bool reveal = false;

void vertex() {
	// Cobre a tela inteira, independente da posição do mesh (QuadMesh 2x2).
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = FRAGCOORD.xy / VIEWPORT_SIZE; // y = 0 no topo
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 g = vec2(uv.x * columns, uv.y * columns / aspect); // células quadradas
	float col = floor(g.x);
	float row = floor(g.y);
	vec2 f = fract(g);

	float r = hash(vec2(col, 3.0));
	// Posição da cabeça da coluna: ninguém coberto em 0, todos cobertos em 1.
	float p = reveal ? 1.0 - progress : progress;
	float head = p * (2.0 + spread) - r * spread; // vai além da tela: todas as linhas passam
	// Entrada: cobre do topo para baixo. Saída: o preto sai do topo para baixo.
	float d = reveal ? uv.y - head : head - uv.y; // > 0: coberto

	float covered = smoothstep(0.0, 0.012, d);
	if (covered <= 0.0) {
		ALPHA = 0.0;
	} else {
		float glyph = step(0.4, hash(vec2(col, row + floor(TIME * (4.0 + r * 8.0)))));
		float shape = step(0.15, f.x) * step(f.x, 0.85) * step(0.1, f.y) * step(f.y, 0.9);
		float glow = exp(-d / max(0.001, tail * (0.5 + r))) * (1.0 - smoothstep(0.0, 0.8, d)); // apaga por completo atrás da cabeça
		float lead = smoothstep(0.03, 0.0, d);               // cabeça branca
		vec3 c = color.rgb * (glow + base_glyphs) + vec3(0.8, 1.0, 0.85) * lead;
		ALBEDO = c * glyph * shape * energy;
		ALPHA = covered;
	}
}