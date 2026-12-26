shader_type spatial;
// Pano pintado: toldos, bandeirolas, cortinas e tapetes. Listras pela UV, a trama
// fina, dobras e um brilho macio de lado. `flutter` balança o que está solto (a UV
// y diz quanto: 0 preso, 1 solto).
render_mode cull_disabled, diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D pattern : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 cloth_color : source_color = vec3(1.0);
uniform vec3 stripe_color : source_color = vec3(1.0);
uniform float stripes = 0.0;
uniform bool use_vertex_color = false;
uniform float folds = 0.0;
uniform float flutter = 0.0;
uniform float weave : hint_range(0.0, 1.0) = 0.2;

void vertex() {
	if (flutter > 0.0) {
		vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float gust = 0.35 + 0.65 * textureLod(style_noise, spot.xz * 0.014 - wind_direction * TIME * wind_speed * 0.022, 0.0).r;
		float swing = sin(TIME * wind_speed * 3.1 + spot.x * 2.3 + spot.z * 2.9) * gust * wind_strength * flutter * UV.y;
		VERTEX += NORMAL * swing;
	}
}

void fragment() {
	vec4 source = texture(pattern, UV);
	vec3 color = cloth_color * source.rgb;
	if (use_vertex_color) {
		color *= pow(COLOR.rgb, vec3(2.2));
	}
	if (stripes > 0.0) {
		color = mix(color, stripe_color, step(0.5, fract(UV.x * stripes)));
	}
	float thread = sin(UV.x * 420.0) * sin(UV.y * 420.0);
	float close = 1.0 - smoothstep(1.5, 5.0, length(VERTEX));
	color *= 1.0 + thread * weave * 0.35 * close;
	color *= 0.86 + 0.28 * texture(style_noise, UV * 0.7).r;
	if (folds > 0.0) {
		color *= 0.8 + 0.25 * sin(UV.x * folds * 6.283);
	}
	ALBEDO = style_far(color, length(VERTEX));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	RIM = 0.25;
	RIM_TINT = 0.7;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA = source.a;
}
