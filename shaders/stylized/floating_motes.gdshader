shader_type spatial;
// Pontos de luz que passeiam no ar: os vaga-lumes (piscam) e a poeira dourada
// (não pisca). Cada um anda sozinho, sem conta no processador: o lugar vem do
// MultiMesh e o resto do TIME.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec3 mote_color : source_color = vec3(1.0, 0.88, 0.48);
uniform float energy = 2.0;
uniform float size = 0.05;
uniform float wander = 0.9;
uniform float pace = 0.35;
uniform float blink : hint_range(0.0, 1.0) = 1.0;
uniform float reach = 38.0;

varying flat float glow;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME * pace * (0.6 + own.x * 0.8) + own.y * 60.0;
	vec3 spot = home + vec3(sin(t) + 0.5 * sin(t * 2.3 + own.z * 6.0), 0.45 * sin(t * 1.3 + own.x * 6.0), cos(t * 0.8) + 0.5 * sin(t * 1.9 + own.y * 6.0)) * wander * 0.6;
	float pulse = pow(0.5 + 0.5 * sin(TIME * (0.9 + own.z * 0.9) + own.x * 40.0), 2.0);
	float away = distance(spot, CAMERA_POSITION_WORLD);
	glow = mix(0.55 + 0.45 * own.z, pulse, blink) * smoothstep(0.5, 1.6, away) * (1.0 - smoothstep(reach * 0.6, reach, away));
	float scale = size * (0.7 + own.y * 0.6) * step(0.01, glow);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale, INV_VIEW_MATRIX[1] * scale, INV_VIEW_MATRIX[2] * scale, vec4(spot, 1.0));
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - r, 0.0), 2.5) * 0.35;
	float core = 1.0 - smoothstep(0.12, 0.3, r);
	ALBEDO = mote_color * energy;
	ALPHA = (halo + core) * glow;
}
