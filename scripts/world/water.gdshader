shader_type spatial;
// Água da tina, no estilo simples dos modelos KayKit: cor lisa, uma borda
// mais clara e um brilho suave que passa devagar. Quando alguém lava
// (agitation = 1), aparecem ondinhas em anel saindo do meio.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

uniform vec4 water_color : source_color = vec4(0.25, 0.62, 0.72, 0.92);
uniform vec4 edge_color : source_color = vec4(0.55, 0.82, 0.86, 0.95);
uniform vec4 shine_color : source_color = vec4(0.85, 0.96, 1.0, 1.0);
uniform float agitation = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	// O plano é quadrado; só o círculo do meio fica dentro da tina.
	if (r > 1.0) {
		discard;
	}
	vec3 color = mix(water_color.rgb, edge_color.rgb, smoothstep(0.78, 0.95, r));
	// Um brilho em faixa que atravessa a água devagar.
	float band = sin((p.x + p.y) * 7.0 + TIME * 0.8);
	color = mix(color, shine_color.rgb, smoothstep(0.92, 1.0, band) * 0.35);
	// Ondinhas em anel enquanto lava.
	float rings = smoothstep(0.75, 1.0, sin(r * 22.0 - TIME * 7.0)) * (1.0 - r) * agitation;
	color = mix(color, shine_color.rgb, rings * 0.6);
	ALBEDO = color;
	ALPHA = mix(water_color.a, edge_color.a, r);
	ROUGHNESS = 0.35;
	EMISSION = color * 0.08;
}
