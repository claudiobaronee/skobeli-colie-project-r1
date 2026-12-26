shader_type spatial;
// A rocha maciça da masmorra (RockMass): a mesma rocha triplanar do morro
// da caverna, mais duas coisas que vêm de cada vértice:
// - COLOR: a cor do minério do bloco (alfa 1 quando tem veio), que aparece
//   em pintas espalhadas pela face;
// - UV.x: quanto o bloco já apanhou (0 a 1), que abre rachaduras escuras.
// Com `ores` falso, é a rocha das estalactites e do chão, que não tem nem uma nem
// outra. A cor é pintada (`paint`): vai da sombra à luz, com manchas largas de outro
// tom, camadas deitadas, o alto claro e musgo no que olha para cima.

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform float rock_tile = 0.35;
uniform float sharpness = 4.0;
uniform bool ores = true;
uniform float paint : hint_range(0.0, 1.0) = 0.75;
uniform vec3 rock_shade : source_color = vec3(0.25, 0.22, 0.37);
uniform vec3 rock_light : source_color = vec3(0.63, 0.55, 0.63);
uniform vec3 rock_accent : source_color = vec3(0.3, 0.49, 0.55);
uniform vec3 moss_color : source_color = vec3(0.31, 0.6, 0.47);
uniform float moss : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_position;
varying vec3 world_normal;
varying vec4 ore;
varying float damage;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A cor do vértice chega como está (sRGB): passa para linear.
	ore = ores ? vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a) : vec4(0.0);
	damage = ores ? UV.x : 0.0;
}

vec3 unpack(vec3 c) {
	return c * 2.0 - 1.0;
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i).x;
	float n100 = hash3(i + vec3(1, 0, 0)).x;
	float n010 = hash3(i + vec3(0, 1, 0)).x;
	float n110 = hash3(i + vec3(1, 1, 0)).x;
	float n001 = hash3(i + vec3(0, 0, 1)).x;
	float n101 = hash3(i + vec3(1, 0, 1)).x;
	float n011 = hash3(i + vec3(0, 1, 1)).x;
	float n111 = hash3(i + vec3(1, 1, 1)).x;
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y), mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

// Distância até a borda entre duas células de Voronoi (F2 - F1).
float voronoi_edge(vec3 p) {
	vec3 cell = floor(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = hash3(cell + g);
				float d = length(g + o - fract(p));
				if (d < f1) {
					f2 = f1;
					f1 = d;
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return f2 - f1;
}

float wide_noise(vec3 p, vec3 w) {
	return texture(style_noise, p.zy).r * w.x + texture(style_noise, p.xz).r * w.y + texture(style_noise, p.xy).r * w.z;
}

vec3 painted_rock(vec3 photo, vec3 n, vec3 w) {
	float grain = clamp(dot(photo, vec3(0.299, 0.587, 0.114)) * 2.6, 0.0, 1.2);
	float wide = wide_noise(world_position * 0.05, w);
	float other = wide_noise(world_position * 0.031 + 0.43, w);
	// Camadas deitadas, tortas pelo ruído.
	float layer = sin(world_position.y * 5.0 + wide * 22.0) * (1.0 - w.y);
	float light = clamp(grain * 0.55 + (wide - 0.5) * 1.5 + layer * 0.09 + n.y * 0.14 + 0.2, 0.0, 1.0);
	vec3 color = mix(rock_shade, rock_light, light);
	color = mix(color, rock_accent * (0.55 + 0.75 * light), smoothstep(0.5, 0.66, other) * 0.7);
	color *= style_strokes_3d(world_position * 1.1, w);
	float grown = smoothstep(0.5, 0.62, wide_noise(world_position * 0.11 + 0.17, w)) * smoothstep(0.25, 0.8, n.y);
	return mix(color, moss_color * (0.5 + 0.8 * light), grown * moss);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(sharpness));
	w /= (w.x + w.y + w.z);
	vec3 p = world_position * rock_tile;

	vec3 albedo = texture(rock_albedo, p.zy).rgb * w.x
		+ texture(rock_albedo, p.xz).rgb * w.y
		+ texture(rock_albedo, p.xy).rgb * w.z;
	albedo = mix(albedo, painted_rock(albedo, n, w), paint) * rock_tint;

	vec3 tx = unpack(texture(rock_normal, p.zy).rgb);
	vec3 ty = unpack(texture(rock_normal, p.xz).rgb);
	vec3 tz = unpack(texture(rock_normal, p.xy).rgb);
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 bumped = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);

	bumped = normalize(mix(bumped, n, paint * 0.45));

	vec3 emission = vec3(0.0);
	if (ore.a > 0.5) {
		// Pintas do minério: manchas de ruído acima de um limiar.
		float fleck = value_noise(world_position * 4.5) * 0.6 + value_noise(world_position * 11.0) * 0.4;
		float amount = smoothstep(0.6, 0.64, fleck);
		// Uma borda escura em volta de cada pinta, para ela saltar da rocha.
		float rim = smoothstep(0.54, 0.6, fleck) - amount;
		albedo *= 1.0 - rim * 0.6;
		albedo = mix(albedo, ore.rgb, amount);
		emission = ore.rgb * amount * 0.12;
		bumped = normalize(mix(bumped, n, amount * 0.5));
	}
	if (damage > 0.001) {
		float edge = voronoi_edge(world_position * 1.6);
		float crack = 1.0 - smoothstep(0.0, 0.02 + damage * 0.09, edge);
		crack *= step(0.12, damage);
		albedo *= 1.0 - crack * 0.85;
	}

	ALBEDO = albedo;
	EMISSION = emission;
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
