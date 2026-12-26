shader_type spatial;
// Um raio de luz fraco descendo de uma fresta no teto da caverna: um cone
// aberto, sem luz própria, que só soma cor. Mais forte em cima e no meio do
// cone, some embaixo, nas bordas (vistas de lado) e na boca, junto do teto.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 shaft_color : source_color = vec4(0.55, 0.68, 1.0, 1.0);
uniform float strength = 0.12;

varying float height_fraction;

void vertex() {
	// O cilindro vai de -0,5 a 0,5 em y antes da escala; 1 em cima, 0 embaixo.
	height_fraction = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = smoothstep(0.05, 0.95, facing);
	float fade = smoothstep(0.0, 0.7, height_fraction) * (1.0 - smoothstep(0.8, 1.0, height_fraction));
	// Um tremor lento, como poeira passando na frente da luz.
	float flicker = 0.85 + 0.15 * sin(TIME * 0.7 + UV.x * 12.0);
	ALBEDO = shaft_color.rgb * strength * edge * fade * flicker;
}
