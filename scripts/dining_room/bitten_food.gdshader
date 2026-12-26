// Comida mordida: some o que estiver dentro das "mordidas" (cilindros em pé,
// no espaço do modelo) e pinta o lado de dentro com uma cor mais escura, para
// parecer que tiraram um pedaço.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
// xz: centro da mordida; w: raio. O y não conta: a mordida atravessa a
// comida de cima a baixo, para não sobrar pedaço flutuando. Só as primeiras bite_count valem.
uniform vec4 bites[8];
uniform int bite_count = 0;
// Os modelos do Blender (Crafted) trazem a cor nos vértices, e o alfa 0 é louça.
uniform bool vertex_paint = false;
// Abaixo desta altura fica o prato do modelo, que não é mordido.
uniform float plate_top = 0.11;
uniform vec4 inside_color : source_color = vec4(0.82, 0.62, 0.42, 1.0);

varying vec3 model_position;

void vertex() {
	model_position = VERTEX;
}

void fragment() {
	if (vertex_paint ? COLOR.a > 0.5 : model_position.y > plate_top) {
		for (int i = 0; i < bite_count; i++) {
			if (distance(model_position.xz, bites[i].xz) < bites[i].w) {
				discard;
			}
		}
	}
	vec4 color = texture(albedo_texture, UV) * albedo_color;
	if (vertex_paint) {
		color.rgb = pow(COLOR.rgb, vec3(2.2));
	}
	ALBEDO = FRONT_FACING ? color.rgb : inside_color.rgb * mix(vec3(1.0), color.rgb, 0.35);
	ROUGHNESS = 0.8;
}
