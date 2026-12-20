shader_type spatial;
// A teia do Ninho das aranhas, desenhada no quad: raios que saem do centro e
// fios em volta, que cedem um pouco entre um raio e outro. No chão o centro
// fica no meio do quad; pendurada num canto, no alto dele.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.86, 0.88, 0.92, 0.8);
// Onde fica o centro da teia, em UV.
uniform vec2 center = vec2(0.5, 0.5);
uniform float spokes = 12.0;
uniform float rings = 7.0;
// Gira os raios, para as teias não saírem iguais.
uniform float twist = 0.0;
uniform float glow = 0.25;

void fragment() {
	vec2 p = (UV - center) * 2.0;
	float r = length(p);
	float sector = TAU / spokes;
	float a = mod(atan(p.y, p.x) + twist, sector);
	// Distância (em UV) até o raio mais perto.
	float spoke = min(a, sector - a) * r;
	// Os fios cedem para o centro entre dois raios.
	float sag = 1.0 - 0.14 * sin(a / sector * PI);
	float rr = r / sag * rings;
	float ring = abs(rr - round(rr)) / rings * sag;
	float width = fwidth(r) * 0.9 + 0.003;
	float line = max(1.0 - smoothstep(0.0, width, spoke), 1.0 - smoothstep(0.0, width, ring));
	if (rr < 0.6) {
		line = 1.0 - smoothstep(0.0, width, spoke);
	}
	line *= 1.0 - smoothstep(0.82, 1.0, r);
	ALBEDO = color.rgb;
	EMISSION = color.rgb * glow;
	ROUGHNESS = 0.7;
	ALPHA = color.a * line;
}
