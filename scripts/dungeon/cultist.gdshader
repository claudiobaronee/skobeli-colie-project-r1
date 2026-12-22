// A roupa dos cultistas da Biblioteca afundada: da textura do modelo fica só
// o claro e escuro, pintado de vinho, para não parecerem os clientes que usam
// o mesmo modelo.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec4 robe : source_color = vec4(0.37, 0.08, 0.15, 1.0);

void fragment() {
	float light = dot(texture(albedo_texture, UV).rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = robe.rgb * mix(0.3, 1.3, light);
	ROUGHNESS = 0.95;
}
