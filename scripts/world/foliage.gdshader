shader_type spatial;
// Folhas, grama e flores: a textura do modelo com uma cor um pouco diferente em
// cada planta (mais amarela ou mais azulada) e em cada canto da floresta, e a
// luz que atravessa a folha quando o sol está atrás dela.
render_mode cull_disabled, diffuse_burley;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
// O modelo traz o pé escuro e a ponta clara na cor do vértice, e o MultiMesh
// multiplica nela a cor de cada planta: isto é quão escuro fica o pé.
uniform float root_shade : hint_range(0.0, 1.0) = 0.6;
uniform float scissor = 0.5;
// Quanto a cor varia de uma planta para a outra.
uniform float variation : hint_range(0.0, 1.0) = 0.5;
uniform vec3 warm_tint : source_color = vec3(1.0, 0.95, 0.72);
uniform vec3 cool_tint : source_color = vec3(0.78, 0.92, 0.95);
uniform float translucency : hint_range(0.0, 1.0) = 0.45;

varying flat vec3 plant_tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	// O lugar da planta decide a cor dela: uma onda larga e um sorteio por pé.
	vec2 spot = MODEL_MATRIX[3].xz;
	float patch_tone = 0.5 + 0.25 * (sin(spot.x * 0.23) + sin(spot.y * 0.19 + 1.7));
	float own_tone = hash(floor(spot * 8.0));
	vec3 tint = mix(cool_tint, warm_tint, mix(patch_tone, own_tone, 0.5));
	float light = mix(0.85, 1.15, hash(floor(spot * 8.0) + 7.0));
	plant_tint = mix(vec3(1.0), tint * light, variation);
}

void fragment() {
	vec4 leaf = texture(albedo_texture, UV) * albedo_color;
	if (use_vertex_color) {
		leaf.rgb *= COLOR.rgb;
	} else {
		leaf.rgb *= mix(vec3(root_shade), vec3(1.0), COLOR.rgb);
	}
	ALBEDO = leaf.rgb * plant_tint;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	BACKLIGHT = ALBEDO * translucency;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
