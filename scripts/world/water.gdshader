shader_type spatial;
// Água da tina de lavar louça: azul-esverdeada, meio transparente, com
// ondinhas que se mexem, reflexo nas bordas (fresnel) e um pouco de espuma.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 deep_color : source_color = vec4(0.10, 0.36, 0.48, 0.82);
uniform vec4 shallow_color : source_color = vec4(0.36, 0.72, 0.80, 0.70);
uniform vec4 foam_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);
uniform float ripple_scale = 9.0;
uniform float ripple_speed = 1.6;
// 0 = água parada; 1 = alguém lavando (mais ondas e espuma).
uniform float agitation = 0.0;

float wave(vec2 p, float t) {
	return sin(p.x * ripple_scale + t) * 0.5
		+ sin((p.x * 0.7 + p.y) * ripple_scale * 1.3 - t * 1.2) * 0.35
		+ sin(length(p) * ripple_scale * 2.0 - t * 2.0) * 0.25;
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	// O plano é quadrado; só o círculo do meio fica dentro da tina.
	if (length(p) > 0.5) {
		discard;
	}
	float t = TIME * ripple_speed * (1.0 + agitation * 2.0);
	float h = wave(p, t);
	float e = 0.01;
	vec2 grad = vec2(wave(p + vec2(e, 0.0), t) - h, wave(p + vec2(0.0, e), t) - h) / e;
	float strength = 0.06 + agitation * 0.12;
	NORMAL_MAP = normalize(vec3(-grad * strength * 0.5 + 0.5, 1.0));
	NORMAL_MAP_DEPTH = 1.0;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 color = mix(deep_color.rgb, shallow_color.rgb, clamp(h * 0.5 + 0.5, 0.0, 1.0) * 0.6 + fresnel * 0.4);
	// Espuma na borda e manchas de sabão quando está agitada.
	float edge = smoothstep(0.38, 0.5, length(p));
	float suds = smoothstep(0.55, 0.9, sin(p.x * 40.0 + t) * sin(p.y * 37.0 - t * 0.8)) * agitation;
	float foam = clamp(edge * 0.6 + suds, 0.0, 1.0);
	ALBEDO = mix(color, foam_color.rgb, foam);
	ALPHA = mix(mix(deep_color.a, shallow_color.a, fresnel), 1.0, foam);
	ROUGHNESS = mix(0.04, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
