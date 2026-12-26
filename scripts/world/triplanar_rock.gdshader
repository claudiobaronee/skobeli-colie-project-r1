shader_type spatial;
// Rocha com textura projetada pelos três eixos (triplanar), em coordenadas
// do mundo, para pedras e morros feitos no código, que não têm UV. Com
// `grass_amount` acima de zero, o que olha para cima vira grama (o alto do
// morro da caverna). O relevo da textura entra no mapa de normais com a
// mistura "whiteout".

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform vec3 grass_tint : source_color = vec3(0.86, 0.9, 0.78);
uniform float rock_tile = 0.35;
uniform float grass_tile = 0.42;
uniform float grass_amount = 0.0;
uniform float sharpness = 4.0;
// Relevo da pedra (1 = o da textura).
uniform float relief : hint_range(0.0, 1.0) = 0.6;
// Pintada à mão (0 = a foto): a cor alisada, com pinceladas, o alto claro e quente, o
// pé frio, e a grama do campo por cima.
uniform float painted : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 unpack(vec3 c) {
	vec3 v = c * 2.0 - 1.0;
	return vec3(v.xy * relief, v.z);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(sharpness));
	w /= (w.x + w.y + w.z);
	vec3 p = world_position * rock_tile;

	vec3 albedo = texture(rock_albedo, p.zy).rgb * w.x
		+ texture(rock_albedo, p.xz).rgb * w.y
		+ texture(rock_albedo, p.xy).rgb * w.z;
	if (painted > 0.0) {
		vec3 smooth_rock = textureLod(rock_albedo, vec2(0.5), 12.0).rgb * 1.7;
		smooth_rock *= style_strokes_3d(world_position * 0.9, w) * mix(vec3(0.68, 0.68, 0.88), vec3(1.12, 1.06, 0.96), smoothstep(-0.5, 0.9, n.y));
		albedo = mix(albedo, smooth_rock, painted);
	}
	// COLOR é a cor de cada pedrinha espalhada (instance_color); sem ela, branco.
	albedo *= rock_tint * COLOR.rgb;

	vec3 tx = unpack(texture(rock_normal, p.zy).rgb);
	vec3 ty = unpack(texture(rock_normal, p.xz).rgb);
	vec3 tz = unpack(texture(rock_normal, p.xy).rgb);
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 bumped = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);

	float top = smoothstep(0.55, 0.85, n.y) * grass_amount;
	vec3 grass = texture(grass_albedo, world_position.xz * grass_tile).rgb * grass_tint;
	grass = mix(grass, style_meadow(world_position.xz, 0.3) * style_strokes(world_position.xz), painted);
	albedo = mix(albedo, grass, top);
	bumped = normalize(mix(bumped, n, top * 0.6));

	ALBEDO = painted > 0.0 ? style_far(albedo, length(VERTEX)) : albedo;
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
