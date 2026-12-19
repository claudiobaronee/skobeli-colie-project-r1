shader_type canvas_item;
// Acabamento discreto da imagem 3D: vinheta leve nas bordas, um tom frio nas
// sombras e quente nas luzes, e um grão bem fraco que se mexe. Fica numa
// camada abaixo da interface, que não é afetada.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.32;
uniform float vignette_softness = 0.55;
uniform float grain = 0.025;
uniform vec3 shadow_tint = vec3(0.93, 0.98, 1.06);
uniform vec3 light_tint = vec3(1.04, 1.0, 0.94);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color *= mix(shadow_tint, light_tint, smoothstep(0.15, 0.7, luma));
	vec2 centered = (SCREEN_UV - 0.5) * vec2(1.0, 0.8);
	float edge = smoothstep(0.75 - vignette_softness, 0.75, length(centered) * 1.25);
	color *= 1.0 - edge * vignette;
	float noise = hash(floor(FRAGCOORD.xy) + fract(TIME * 7.3) * 97.0) - 0.5;
	color += noise * grain * (1.0 - luma * 0.6);
	COLOR = vec4(color, 1.0);
}
