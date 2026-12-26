shader_type spatial;
// O tapete de grama e as florzinhas (Meadow). O pé tem a cor do chão naquele
// ponto e a ponta é mais clara; a normal olha para cima, para a grama pegar a
// luz como um campo só. Cada tufo encolhe com a distância, sem aparecer de repente.
// UV.y é a altura na folha (0 no pé) e UV2.x diz se é pétala (1) ou miolo (2).
render_mode cull_disabled, diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform float fade_begin = 14.0;
uniform float fade_end = 20.0;
// Quanto os tufos alargam até sumir, para cobrir os que já sumiram.
uniform float widen = 0.0;
uniform float bend = 0.12;
uniform float tip_light = 1.45;
uniform float root_dark = 0.7;
// Fora daqui (x, z, largura, fundo) o chão é o da floresta.
uniform vec4 village_rect = vec4(-1000.0, -1000.0, 2000.0, 2000.0);

varying vec3 blade_color;

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	float away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	float stay = 1.0 - smoothstep(fade_begin, fade_end, away + style_hash(root) * 2.0);
	float wide = 1.0 + widen * smoothstep(8.0, fade_end, away);
	VERTEX *= vec3(wide, 1.0, wide) * stay;
	vec2 push = style_wind(root, TIME) * bend * UV.y * UV.y * stay;
	push += vec2(sin(TIME * wind_speed * 4.0 + VERTEX.x * 9.0 + root.x * 3.0)) * 0.006 * UV.y * wind_strength;
	VERTEX += style_to_object(vec3(push.x, -dot(push, push) * 1.5, push.y), MODEL_MATRIX);

	vec2 gap = max(max(village_rect.xy - root, root - village_rect.xy - village_rect.zw), vec2(0.0));
	vec3 ground = style_meadow(root, smoothstep(1.0, 9.0, length(gap)));
	float own = mix(0.88, 1.12, style_hash(root * 3.0));
	blade_color = ground * own * mix(root_dark, tip_light, UV.y);
	if (UV2.x > 1.5) {
		blade_color = vec3(0.95, 0.55, 0.08);
	} else if (UV2.x > 0.5) {
		blade_color = INSTANCE_CUSTOM.rgb * mix(0.45, 1.05, UV.y);
	}
	NORMAL = normalize(vec3(NORMAL.x * 0.25, 1.0, NORMAL.z * 0.25));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = style_far(blade_color, length(VERTEX));
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	AO = 1.0;
}
