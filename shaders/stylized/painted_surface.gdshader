shader_type spatial;
// Madeira, pedra, tijolo, reboco e telha pintados à mão, para as peças feitas no
// código: a textura projetada pelos três eixos do mundo e alisada, com
// pinceladas, o alto mais claro e quente e o que olha para baixo mais frio.
render_mode diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gain = 1.0;
// Um banho da cor lisa por cima do desenho.
uniform float wash : hint_range(0.0, 1.0) = 0.0;
uniform float tile = 0.5;
uniform float relief : hint_range(0.0, 1.0) = 0.25;
uniform float detail : hint_range(0.0, 1.0) = 0.6;
uniform vec3 up_tint : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 down_tint : source_color = vec3(0.86, 0.84, 0.95);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 painted(vec2 uv) {
	return mix(textureLod(albedo_texture, uv, 5.0).rgb, texture(albedo_texture, uv).rgb, detail);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = world_position * tile * vec3(1.0, -1.0, 1.0);
	vec2 px = p.zy * vec2(-1.0, 1.0);
	vec3 color = painted(px) * w.x + painted(p.xz) * w.y + painted(p.xy) * w.z;
	color = mix(color * gain, vec3(0.55), wash);
	color *= tint * style_strokes_3d(world_position * 1.6, w) * mix(down_tint, up_tint, n.y * 0.5 + 0.5);

	vec2 tx = texture(normal_texture, px).rg * 2.0 - 1.0;
	vec2 ty = texture(normal_texture, p.xz).rg * 2.0 - 1.0;
	vec2 tz = texture(normal_texture, p.xy).rg * 2.0 - 1.0;
	vec3 bumped = normalize(n + relief * (vec3(0.0, tx.y, -tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z));

	ALBEDO = style_far(color, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
}
