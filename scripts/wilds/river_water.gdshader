shader_type spatial;
// A água do rio: corre para o sul (+z), mais escura no meio, com ondinhas que
// refletem o céu e espuma nas margens. UV.x vai de uma margem à outra.
render_mode cull_disabled;

uniform sampler2D ripple_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.07, 0.2, 0.24);
uniform vec3 shallow_color : source_color = vec3(0.25, 0.42, 0.38);
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.86);
uniform float speed = 0.05;

varying vec3 world_position;

float waves(vec2 p) {
	float slow = texture(ripple_noise, p * 0.06 - vec2(0.0, TIME * speed)).r;
	float fast = texture(ripple_noise, p * 0.17 - vec2(TIME * speed * 0.3, TIME * speed * 1.9)).r;
	return slow * 0.6 + fast * 0.4;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float here = waves(p);
	float step_size = 0.18;
	vec2 slope = vec2(waves(p + vec2(step_size, 0.0)) - here, waves(p + vec2(0.0, step_size)) - here) / step_size;
	vec3 bumped = normalize(vec3(-slope.x * 0.32, 1.0, -slope.y * 0.32));
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	float edge = abs(UV.x - 0.5) * 2.0;
	float foam = smoothstep(0.86, 0.98, edge + (here - 0.5) * 0.35);
	vec3 color = mix(deep_color, shallow_color, smoothstep(0.35, 0.95, edge));
	// Riscos claros que descem com a correnteza.
	color += smoothstep(0.58, 0.8, here) * 0.04;
	ALBEDO = mix(color, foam_color, foam * 0.55);
	ALPHA = mix(mix(0.93, 0.72, smoothstep(0.5, 1.0, edge)), 0.9, foam);
	ROUGHNESS = mix(0.24, 0.7, foam);
	SPECULAR = 0.55;
}
