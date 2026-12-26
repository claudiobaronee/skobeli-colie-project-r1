shader_type spatial;
// A fumaça das chaminés: baforadas redondas que sobem, crescem e vão com o vento.
// Sem conta no processador: cada uma é uma instância e o resto vem do TIME.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform vec3 smoke_color : source_color = vec3(0.9, 0.86, 0.92);
uniform float opacity = 0.35;
uniform float rise = 6.0;
uniform float pace = 0.09;
uniform float reach = 70.0;

varying flat float fade;
varying flat float age;
varying flat float turn;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec4 own = INSTANCE_CUSTOM;
	age = fract(own.x + TIME * pace);
	vec2 push = wind_direction * wind_strength * age * age * rise * 0.55;
	vec2 curl = vec2(sin(age * 7.0 + own.y * 6.28), cos(age * 5.0 + own.z * 6.28)) * age * 0.45;
	vec3 spot = home + vec3(push.x + curl.x, age * rise, push.y + curl.y);
	float away = distance(spot, CAMERA_POSITION_WORLD);
	fade = smoothstep(0.0, 0.1, age) * pow(1.0 - age, 1.4) * (1.0 - smoothstep(reach * 0.7, reach, away));
	turn = own.y * 6.28 + age * 1.5;
	float scale = (0.4 + age * 1.9) * (0.75 + own.z * 0.5) * step(0.004, fade);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale, INV_VIEW_MATRIX[1] * scale, INV_VIEW_MATRIX[2] * scale, vec4(spot, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float lump = texture(style_noise, p * 0.16 + vec2(turn, age * 0.3)).r - 0.5;
	float body = 1.0 - smoothstep(0.45, 0.95, length(p) + lump * 0.7);
	// O lado de cima pega a luz do fim da tarde.
	ALBEDO = smoke_color * mix(vec3(0.6, 0.55, 0.75), vec3(1.05, 0.9, 0.78), clamp(0.9 - UV.y + lump, 0.0, 1.0));
	ALPHA = body * fade * opacity;
}
