// O que os shaders do mundo pintado dividem: o vento, as cores do campo, as
// pinceladas e o tom do fundo. Os valores vêm de data/world_style.tres
// (WorldStyle.apply).

uniform sampler2D style_noise : filter_linear_mipmap, repeat_enable;

uniform vec3 meadow_deep : source_color = vec3(0.24, 0.49, 0.3);
uniform vec3 meadow_fresh : source_color = vec3(0.52, 0.72, 0.29);
uniform vec3 meadow_gold : source_color = vec3(0.8, 0.73, 0.33);
uniform vec3 forest_floor : source_color = vec3(0.25, 0.45, 0.33);

uniform vec2 wind_direction = vec2(1.0, 0.0);
uniform float wind_strength = 1.0;
uniform float wind_speed = 1.0;

uniform float brush : hint_range(0.0, 1.0) = 0.5;

uniform vec3 far_tint : source_color = vec3(0.46, 0.47, 0.77);
uniform float far_start = 14.0;
uniform float far_end = 75.0;
uniform float far_amount : hint_range(0.0, 1.0) = 0.55;
uniform float far_desaturate : hint_range(0.0, 1.0) = 0.4;

float style_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// O empurrão do vento (x, z) em `root`: rajadas largas que atravessam o mapa, um
// balanço próprio de cada planta e um pouco de lado.
vec2 style_wind(vec2 root, float time) {
	float t = time * wind_speed;
	float gust = textureLod(style_noise, root * 0.014 - wind_direction * t * 0.022, 0.0).r;
	float own = sin(t * 1.4 + dot(root, vec2(0.71, 0.93)) + style_hash(floor(root * 4.0)) * 2.0);
	vec2 side = vec2(-wind_direction.y, wind_direction.x);
	return (wind_direction * (smoothstep(0.3, 0.8, gust) * 0.9 + own * 0.25) + side * sin(t * 0.9 + root.x * 0.6) * 0.15) * wind_strength;
}

// Quanto uma árvore se inclina na altura `height` (metros): o mesmo na casca e
// nas folhas, para não se soltarem.
vec2 style_tree_sway(vec2 root, float height, float time) {
	float reach = max(height - 1.2, 0.0) * 0.12;
	return style_wind(root, time) * reach * reach * 0.16;
}

// Um deslocamento do mundo no espaço do modelo (escala quase uniforme).
vec3 style_to_object(vec3 offset, mat4 model) {
	return (vec4(offset, 0.0) * model).xyz / max(dot(model[1].xyz, model[1].xyz), 0.0001);
}

// A cor do campo em `p`; `forest` (0 a 1) a leva para o musgo.
vec3 style_meadow(vec2 p, float forest) {
	float wide = textureLod(style_noise, p * 0.011, 0.0).r;
	float fine = textureLod(style_noise, p * 0.043 + vec2(0.37, 0.11), 1.0).r;
	vec3 color = mix(meadow_deep, meadow_fresh, smoothstep(0.3, 0.68, wide * 0.6 + fine * 0.4));
	color = mix(color, meadow_gold, smoothstep(0.56, 0.78, fine) * 0.5);
	return mix(color, forest_floor * (0.75 + 0.5 * fine), forest * 0.6);
}

// Pinceladas compridas em duas direções, em volta de 1.
float style_strokes(vec2 p) {
	float a = texture(style_noise, vec2(p.x * 0.8 + p.y * 0.6, (p.y * 0.8 - p.x * 0.6) * 0.22) * 0.55).r;
	float b = texture(style_noise, vec2((p.x * 0.3 - p.y * 0.95) * 0.25, p.x * 0.95 + p.y * 0.3) * 0.38).r;
	return 1.0 + (a + b - 1.0) * brush;
}

// As mesmas pinceladas projetadas pelos três eixos (`weights` soma 1).
float style_strokes_3d(vec3 p, vec3 weights) {
	return style_strokes(p.zy) * weights.x + style_strokes(p.xz) * weights.y + style_strokes(p.xy) * weights.z;
}

// O ar entre a câmera e a coisa: longe, a cor desbota e puxa para o azul-arroxeado.
vec3 style_far(vec3 color, float away) {
	float amount = smoothstep(far_start, far_end, away);
	float grey = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, vec3(grey), amount * far_desaturate);
	return mix(color, far_tint * (0.2 + grey), amount * far_amount);
}
