shader_type spatial;
// Folhas que se soltam das copas e descem girando com o vento, cada uma no seu
// tempo. O MultiMesh guarda de onde cada uma cai; INSTANCE_CUSTOM é o sorteio dela.
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform float size = 0.1;
uniform float drift = 2.2;
uniform float fall_speed = 0.5;
uniform float reach = 34.0;

varying flat vec3 leaf_color;

mat3 turn(vec3 angles) {
	vec3 s = sin(angles);
	vec3 c = cos(angles);
	return mat3(vec3(c.y, 0.0, -s.y), vec3(0.0, 1.0, 0.0), vec3(s.y, 0.0, c.y))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c.x, s.x), vec3(0.0, -s.x, c.x))
		* mat3(vec3(c.z, s.z, 0.0), vec3(-s.z, c.z, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	vec3 top = MODEL_MATRIX[3].xyz;
	vec4 own = INSTANCE_CUSTOM;
	float t = fract(TIME * fall_speed * (0.7 + own.x * 0.6) / top.y + own.y);
	float swing = TIME * (0.9 + own.z) + own.x * 30.0;
	vec3 spot = vec3(top.x, top.y * (1.0 - t), top.z);
	spot.xz += wind_direction * wind_strength * drift * t + vec2(sin(swing), cos(swing * 0.8)) * 0.3;
	float away = distance(spot, CAMERA_POSITION_WORLD);
	float shown = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.94, 1.0, t)) * (1.0 - smoothstep(reach * 0.7, reach, away)) * smoothstep(0.4, 1.0, away);
	mat3 spin = turn(vec3(sin(swing) * 0.9 + 1.2, swing * 0.7, cos(swing * 1.1) * 0.8));
	NORMAL = normalize(mix(spin * NORMAL, vec3(0.0, 1.0, 0.0), 0.5));
	VERTEX = spot + spin * (VERTEX * size * (0.7 + own.z * 0.6) * shown);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	leaf_color = COLOR.rgb;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = 0.55 * (1.0 - p.y * p.y) * (1.0 - 0.25 * p.y);
	if (abs(p.x) > edge) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float vein = smoothstep(0.0, 0.08, abs(p.x));
	ALBEDO = style_far(leaf_color * mix(0.75, 1.0, vein), length(VERTEX));
	BACKLIGHT = ALBEDO * 0.6;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
