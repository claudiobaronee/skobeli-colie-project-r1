shader_type spatial;
// Cristal aceso: escuro no pé e claro na ponta, com a borda de outra cor e uma luz
// que respira devagar. COLOR.r é a altura no cristal e COLOR.g o sorteio de cada um.

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform vec3 crystal_color : source_color = vec3(0.35, 0.6, 1.0);
uniform vec3 rim_color : source_color = vec3(0.7, 0.5, 1.0);
uniform float energy = 1.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.25;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float height = COLOR.r;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float veins = texture(style_noise, world_position.xy * 0.35 + world_position.z * 0.21).r;
	float breath = 1.0 + pulse * sin(TIME * 0.9 + COLOR.g * 20.0 + world_position.x);
	vec3 body = mix(crystal_color * crystal_color * 0.3, mix(crystal_color, vec3(1.0), 0.06), smoothstep(0.0, 1.0, height * 0.85 + (veins - 0.5) * 0.7));
	// Cada face pega a luz de um jeito, mesmo sem lâmpada por perto.
	vec3 face = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	body *= (0.8 + COLOR.g * 0.4) * (0.4 + 0.9 * clamp(dot(face, normalize(vec3(0.5, 0.75, 0.35))) * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = body * 0.3;
	EMISSION = (body * (0.25 + 0.75 * height) + rim_color * side * 0.3) * energy * breath;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
}
