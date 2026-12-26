shader_type spatial;
// As peças prontas dos kits (casas e móveis), pintadas à mão: a textura do modelo
// alisada ou trocada por uma cor, manchas largas de outro tom, pinceladas, a quina
// clara e musgo onde a chuva para. Com `use_vertex_color`, a cor vem do vértice e o
// alfa diz o acabamento: 1 fosco, 0,5 metal, 0 aceso.
render_mode diffuse_lambert_wrap;

#include "res://shaders/stylized/stylized_common.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 albedo_color : source_color = vec3(1.0);
uniform bool use_vertex_color = false;
uniform float gain = 1.0;
uniform float detail : hint_range(0.0, 1.0) = 1.0;
uniform float relief : hint_range(0.0, 1.0) = 0.0;
// A cor pintada por cima, guardando o claro e escuro da textura.
uniform vec3 paint_color : source_color = vec3(1.0);
uniform float paint : hint_range(0.0, 1.0) = 0.0;
uniform vec3 patch_color : source_color = vec3(1.0);
uniform float patches : hint_range(0.0, 1.0) = 0.0;
uniform float strokes : hint_range(0.0, 1.0) = 0.5;
// Leva a madeira avermelhada dos móveis para o mel.
uniform float honey : hint_range(0.0, 1.0) = 0.0;
uniform float patch_size = 1.0;
uniform float edge_light : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moss_color : source_color = vec3(0.5, 0.6, 0.3);
uniform float moss : hint_range(0.0, 1.0) = 0.0;
// O pé da parede, mais frio e úmido (só do lado de fora).
uniform float foot : hint_range(0.0, 1.0) = 0.0;
uniform vec3 up_tint : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 down_tint : source_color = vec3(0.84, 0.82, 0.95);
uniform float roughness : hint_range(0.0, 1.0) = 0.94;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.2;
uniform float glow_energy = 2.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float tone(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float wide_noise(vec3 p, vec3 w) {
	return texture(style_noise, p.zy).r * w.x + texture(style_noise, p.xz).r * w.y + texture(style_noise, p.xy).r * w.z;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;

	float finish = 1.0;
	vec3 color = albedo_color * gain;
	if (use_vertex_color) {
		color *= pow(COLOR.rgb, vec3(2.2));
		finish = COLOR.a;
	} else {
		vec3 source = texture(albedo_texture, UV).rgb;
		if (detail < 1.0) {
			source = mix(textureLod(albedo_texture, UV, 3.5).rgb, source, detail);
		}
		if (paint > 0.0) {
			float ratio = tone(source) / max(tone(textureLod(albedo_texture, vec2(0.5), 12.0).rgb), 0.02);
			source = mix(source, paint_color * clamp(ratio, 0.25, 1.7), paint);
		}
		color *= source;
	}

	float wide = wide_noise(world_position * 0.09 / patch_size, w);
	color = mix(color, color * patch_color, smoothstep(0.42, 0.62, wide) * patches);
	if (honey > 0.0) {
		float red = smoothstep(0.12, 0.45, (color.r - color.g) / max(color.r, 0.01)) * smoothstep(-0.02, 0.05, color.g - color.b);
		color = mix(color, vec3(color.r * 1.02, color.r * 0.5 + color.g * 0.25, color.b * 1.15), red * honey);
	}
	color *= mix(1.0, style_strokes_3d(world_position * 1.5, w), strokes) * mix(down_tint, up_tint, n.y * 0.5 + 0.5);
	if (moss > 0.0) {
		float grown = smoothstep(0.56, 0.68, wide_noise(world_position * 0.17 + 0.31, w)) * smoothstep(0.05, 0.6, n.y);
		color = mix(color, moss_color * (0.55 + 0.9 * tone(color)), grown * moss);
	}
	if (foot > 0.0) {
		float damp = (1.0 - smoothstep(0.0, 1.3, world_position.y + (wide - 0.5) * 1.6)) * foot;
		color *= mix(vec3(1.0), vec3(0.72, 0.82, 0.78), damp);
	}
	// A quina: onde a normal vira para fora em pouco espaço.
	vec3 px = dFdx(world_position);
	vec3 py = dFdy(world_position);
	float turn = (dot(dFdx(n), px) + dot(dFdy(n), py)) / max(dot(px, px) + dot(py, py), 0.0000001);
	float close = 1.0 - smoothstep(5.0, 14.0, length(VERTEX));
	color += color * smoothstep(4.0, 24.0, turn) * edge_light * close * vec3(1.1, 1.0, 0.8);

	if (relief > 0.0) {
		vec3 bump = texture(normal_texture, UV).rgb;
		NORMAL_MAP = bump;
		NORMAL_MAP_DEPTH = relief;
	}
	float shine = use_vertex_color ? 1.0 - smoothstep(0.0, 0.3, abs(finish - 0.5)) : 0.0;
	float lit = use_vertex_color ? 1.0 - smoothstep(0.0, 0.25, finish) : 0.0;
	ALBEDO = style_far(color, length(VERTEX)) * (1.0 - lit * 0.6);
	EMISSION = color * lit * glow_energy;
	ROUGHNESS = mix(roughness, 0.45, shine);
	METALLIC = mix(metallic, 0.35, shine);
	SPECULAR = mix(specular, 0.6, shine);
}
