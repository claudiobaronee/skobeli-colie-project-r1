shader_type spatial;
// O chão do vilarejo: grama, terra da floresta, caminhos de terra, a praça
// de pedra e a horta, com texturas da Poly Haven projetadas de cima (em
// coordenadas do mundo). Uma máscara pintada no código diz onde fica cada
// coisa (r = terra do caminho, g = pedra da praça, b = terra arada); um ruído
// mexe nas bordas e mistura duas escalas da grama para a repetição sumir.
// A grama e o musgo têm as cores de style_meadow, as mesmas do tapete de grama
// (grass.gdshader); das fotos fica só um pouco do desenho.

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blend_noise : filter_linear_mipmap, repeat_enable;
// A máscara cobre o retângulo mask_rect (x, z, largura, fundo) do chão.
uniform sampler2D paint_mask : filter_linear;
uniform vec4 mask_rect;
// A área do vilarejo; fora dela o chão vira terra de floresta.
uniform vec4 village_rect;
// Quantas vezes cada textura se repete por metro.
uniform float grass_tile = 0.42;
uniform float dirt_tile = 0.38;
uniform float cobble_tile = 0.33;
// Relevo do chão e quanto do detalhe da foto aparece (0 = só manchas de cor):
// baixos, para o chão combinar com os bonecos lisos.
uniform float relief : hint_range(0.0, 2.0) = 0.25;
uniform float photo_detail : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float outside(vec2 point, vec4 rect) {
	vec2 low = rect.xy - point;
	vec2 high = point - (rect.xy + rect.zw);
	vec2 d = max(max(low, high), vec2(0.0));
	return length(d);
}

// A textura misturada com uma cópia bem borrada dela mesma (um mipmap alto).
vec3 painted(sampler2D image, vec2 uv) {
	return mix(textureLod(image, uv, 6.0).rgb, texture(image, uv).rgb, photo_detail);
}

void fragment() {
	vec2 p = world_position.xz;
	float n = texture(blend_noise, p * 0.021).r;
	float fine = texture(blend_noise, p * 0.11 + vec2(0.37, 0.11)).r;

	vec2 guv = p * grass_tile;
	float forest = smoothstep(1.0, 9.0, outside(p, village_rect));
	float strokes = style_strokes(p);
	// O desenho da foto, em volta de 1, sem a cor dela.
	float blades = dot(texture(grass_albedo, guv).rgb, vec3(1.0)) / max(dot(textureLod(grass_albedo, guv, 7.0).rgb, vec3(1.0)), 0.05);
	vec3 grass = style_meadow(p, forest) * 0.82 * strokes * mix(1.0, blades, photo_detail * 0.6);
	vec3 grass_n = texture(grass_normal, guv).rgb;

	vec2 suv = p * 0.36;
	vec3 soil = painted(soil_albedo, suv);
	vec3 soil_n = texture(soil_normal, suv).rgb;

	vec2 duv = p * dirt_tile;
	vec3 dirt = painted(dirt_albedo, duv);
	dirt *= strokes;
	vec3 dirt_n = texture(dirt_normal, duv).rgb;

	vec2 cuv = p * cobble_tile;
	// A praça guarda mais do desenho: são as pedras do calçamento.
	vec3 cobble = mix(textureLod(cobble_albedo, cuv, 6.0).rgb, texture(cobble_albedo, cuv).rgb, 0.4 + photo_detail * 0.6) * mix(1.0, strokes, 0.6);
	vec3 cobble_n = texture(cobble_normal, cuv).rgb;

	// Grama com manchas de terra de floresta, que tomam conta fora do vilarejo.
	float patches = smoothstep(0.58, 0.72, n + fine * 0.15);
	float soil_amount = clamp(patches * mix(0.35, 0.6, forest), 0.0, 1.0);
	soil *= vec3(1.0, 0.86, 0.72) * strokes;
	vec3 albedo = mix(grass, soil, soil_amount);
	vec3 normal_map = mix(grass_n, soil_n, soil_amount);

	vec2 muv = (p - mask_rect.xy) / mask_rect.zw;
	vec4 mask = texture(paint_mask, muv);
	float jitter = (fine - 0.5) * 0.35;
	float path = smoothstep(0.35, 0.6, mask.r + jitter);
	float plaza = smoothstep(0.4, 0.55, mask.g + jitter * 0.4);
	float farm = smoothstep(0.4, 0.6, mask.b + jitter * 0.5);

	albedo = mix(albedo, dirt * vec3(1.18, 0.98, 0.8), path);
	normal_map = mix(normal_map, dirt_n, path);
	albedo = mix(albedo, dirt * vec3(0.55, 0.45, 0.38), farm);
	normal_map = mix(normal_map, dirt_n, farm);
	albedo = mix(albedo, cobble * vec3(1.08, 1.0, 0.98), plaza);
	normal_map = mix(normal_map, cobble_n, plaza);

	ALBEDO = style_far(albedo, length(VERTEX));
	NORMAL_MAP = normal_map;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = mix(1.0, 0.97, plaza);
	SPECULAR = 0.2;
}
