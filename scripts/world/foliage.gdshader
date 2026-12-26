shader_type spatial;
// Folhas, grama e flores dos modelos, pintadas: um gradiente do escuro de baixo ao
// claro do alto no lugar da cor chapada da textura, a copa iluminada como um
// volume redondo, uma cor um pouco diferente em cada planta, o vento e a luz que
// atravessa a folha quando o sol está atrás dela.
render_mode cull_disabled, diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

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

// O gradiente pintado e quanto ele cobre a textura (0 = só a textura).
uniform vec3 shade_color : source_color = vec3(0.16, 0.42, 0.3);
uniform vec3 light_color : source_color = vec3(0.6, 0.8, 0.33);
uniform float paint : hint_range(0.0, 1.0) = 0.0;
// Algumas plantas trocam a cor clara por esta.
uniform vec3 accent_color : source_color = vec3(0.95, 0.7, 0.36);
uniform float accent_chance : hint_range(0.0, 1.0) = 0.0;
// Onde a folhagem começa e acaba no modelo (y), o meio dela e quanto a luz a
// trata como uma bola.
uniform vec2 span = vec2(0.0, 1.0);
uniform vec3 middle = vec3(0.0);
uniform float puff : hint_range(0.0, 1.0) = 0.0;
// Árvore inclina com o tronco; planta baixa dobra a partir do pé.
uniform bool is_tree = false;
// Quanto cada folha treme e quanto a planta baixa dobra, em metros.
uniform float flutter = 0.02;
uniform float bend = 0.08;

varying flat vec3 plant_tint;
varying flat float accent;
varying float height;

void vertex() {
	// O lugar da planta decide a cor dela: uma onda larga e um sorteio por pé.
	vec2 spot = MODEL_MATRIX[3].xz;
	float own_tone = style_hash(floor(spot * 8.0));
	float patch_tone = 0.5 + 0.25 * (sin(spot.x * 0.23) + sin(spot.y * 0.19 + 1.7));
	vec3 tint = mix(cool_tint, warm_tint, mix(patch_tone, own_tone, 0.5));
	plant_tint = mix(vec3(1.0), tint * mix(0.85, 1.15, style_hash(floor(spot * 8.0) + 7.0)), variation);
	accent = step(style_hash(floor(spot * 3.0) + 19.0), accent_chance);
	height = clamp((VERTEX.y - span.x) / max(span.y - span.x, 0.001), 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, normalize(VERTEX - middle + vec3(0.0, 0.001, 0.0)), puff));

	float size = length(MODEL_MATRIX[1].xyz);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 push = is_tree ? style_tree_sway(spot, VERTEX.y * size, TIME) : style_wind(spot, TIME) * bend * height * height;
	float shiver = sin(TIME * wind_speed * 3.1 + dot(world, vec3(2.3, 3.7, 1.9))) * flutter * wind_strength * (is_tree ? 1.0 : height);
	VERTEX += style_to_object(vec3(push.x + shiver, shiver * 0.6, push.y - shiver * 0.5), MODEL_MATRIX);
}

void fragment() {
	// Folha vista por trás: a normal é a mesma da frente.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 leaf = texture(albedo_texture, UV) * albedo_color;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	vec3 bright = mix(light_color, accent_color, accent);
	vec3 dark = mix(shade_color, accent_color * vec3(0.55, 0.35, 0.4), accent * 0.8);
	vec3 painted = mix(dark, bright, smoothstep(0.1, 0.95, height * 0.55 + up * 0.45));
	leaf.rgb = mix(leaf.rgb, painted, paint);
	if (use_vertex_color) {
		leaf.rgb *= COLOR.rgb;
	} else {
		leaf.rgb *= mix(vec3(root_shade), vec3(1.0), COLOR.rgb);
	}
	ALBEDO = style_far(leaf.rgb * plant_tint, length(VERTEX));
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	BACKLIGHT = ALBEDO * translucency;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
