shader_type spatial;
// A casca pintada: a textura do modelo alisada, mais fria no pé e mais quente no
// alto, com musgo embaixo. Inclina com o vento junto das folhas (foliage.gdshader).
render_mode diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief : hint_range(0.0, 1.0) = 0.35;
uniform float detail : hint_range(0.0, 1.0) = 0.4;
uniform vec3 foot_tint : source_color = vec3(0.62, 0.55, 0.72);
uniform vec3 top_tint : source_color = vec3(1.0, 0.86, 0.7);
uniform float gain = 1.35;
uniform float moss : hint_range(0.0, 1.0) = 0.6;

varying float rise;

void vertex() {
	rise = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	vec2 push = style_tree_sway(MODEL_MATRIX[3].xz, rise, TIME);
	VERTEX += style_to_object(vec3(push.x, 0.0, push.y), MODEL_MATRIX);
}

void fragment() {
	vec3 color = mix(textureLod(albedo_texture, UV, 5.0).rgb, texture(albedo_texture, UV).rgb, detail);
	color *= mix(foot_tint, top_tint, smoothstep(0.0, 3.5, rise)) * gain;
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float patchy = texture(style_noise, UV * 0.7).r;
	float green = smoothstep(1.3, 0.0, rise + (patchy - 0.5) * 1.6) + smoothstep(0.55, 0.9, world_normal.y) * 0.5;
	color = mix(color, forest_floor * (0.8 + patchy * 0.6), clamp(green, 0.0, 1.0) * moss);
	ALBEDO = style_far(color, length(VERTEX));
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
