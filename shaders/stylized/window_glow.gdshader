shader_type spatial;
// O vidro aceso das casas: mais claro embaixo, onde está a vela, com um tremor
// lento, um pouco diferente em cada janela.

uniform vec3 light_color : source_color = vec3(1.0, 0.7, 0.34);
uniform float energy = 1.4;

varying vec3 local;
varying flat float own;

void vertex() {
	local = VERTEX;
	own = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.99, 37.7, 78.23))) * 4375.5);
}

void fragment() {
	float height = clamp((local.y - 1.1) / 1.5, 0.0, 1.0);
	float middle = 1.0 - smoothstep(0.0, 0.75, length(vec2(local.x * 1.1, (height - 0.3) * 0.9)));
	float flicker = 1.0 + 0.07 * sin(TIME * (1.7 + own) + own * 40.0) + 0.05 * sin(TIME * 4.3 + own * 90.0);
	vec3 color = mix(light_color * vec3(1.0, 0.62, 0.42), light_color, middle);
	ALBEDO = color * 0.4;
	ROUGHNESS = 0.35;
	EMISSION = color * energy * (0.45 + 0.75 * middle) * (0.75 + own * 0.4) * flicker;
}
