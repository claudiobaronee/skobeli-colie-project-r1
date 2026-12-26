shader_type spatial;
// Uma chama de desenho: uma placa em pé virada para a câmera, com o miolo claro e a
// borda que o ruído corta enquanto sobe.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.72, 0.22);
uniform vec3 edge_color : source_color = vec3(1.0, 0.26, 0.04);
uniform float energy = 1.25;

varying flat float own;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	own = fract(dot(home, vec3(0.73, 0.31, 0.57)));
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 spot = home + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * 0.7 + own * 10.0;
	x += (texture(style_noise, vec2(own, up * 0.25 - t * 0.35)).r - 0.5) * up * 1.4;
	float lick = texture(style_noise, vec2(x * 0.16 + own, up * 0.22 - t * 0.5)).r;
	float width = 0.72 * pow(1.0 - up, 0.6) * smoothstep(-0.12, 0.2, up);
	float shape = width - abs(x) + (lick - 0.5) * 0.9 * up;
	float outer = smoothstep(0.0, 0.08, shape);
	float inner = smoothstep(0.16, 0.34, shape - up * 0.12);
	ALBEDO = mix(edge_color, core_color, inner) * energy * outer;
	ALPHA = outer;
}
