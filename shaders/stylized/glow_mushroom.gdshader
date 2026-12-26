shader_type spatial;
// Cogumelos que brilham. COLOR.r diz a parte (0 o pé, 0,5 as lamelas, 1 o chapéu),
// COLOR.g o sorteio de cada um; no chapéu, a UV.y vai da ponta (0) à borda (1).
render_mode diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform vec3 cap_color : source_color = vec3(0.16, 0.45, 0.5);
uniform vec3 glow_color : source_color = vec3(0.37, 0.89, 0.78);
uniform vec3 stem_color : source_color = vec3(0.72, 0.7, 0.66);
uniform float energy = 1.0;

void fragment() {
	float own = COLOR.g;
	float breath = 1.0 + 0.18 * sin(TIME * 0.8 + own * 30.0);
	if (COLOR.r > 0.75) {
		vec2 cell = vec2(UV.x * 9.0, UV.y * 4.0 + own * 3.0);
		vec2 id = floor(cell);
		vec2 off = vec2(style_hash(id), style_hash(id + 7.3)) * 0.4 + 0.3;
		float dot_size = 0.12 + 0.2 * style_hash(id + 3.1);
		float spots = 1.0 - smoothstep(dot_size * 0.75, dot_size, length((fract(cell) - off) * vec2(max(UV.y, 0.2), 1.0)));
		vec3 color = mix(cap_color * 1.35, cap_color * 0.6, UV.y);
		float border = smoothstep(0.7, 1.0, UV.y);
		ALBEDO = mix(color, glow_color, spots * 0.7);
		EMISSION = (color * 0.25 + glow_color * (spots * 0.75 + border * 0.4)) * energy * breath;
	} else if (COLOR.r > 0.25) {
		float gills = 0.75 + 0.25 * sin(UV.x * 150.0);
		ALBEDO = glow_color * 0.4;
		EMISSION = glow_color * gills * 0.8 * energy * breath;
	} else {
		ALBEDO = stem_color * mix(0.65, 1.0, 1.0 - UV.y);
		EMISSION = glow_color * (1.0 - UV.y) * 0.18 * energy;
	}
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
	RIM = 0.3;
}
