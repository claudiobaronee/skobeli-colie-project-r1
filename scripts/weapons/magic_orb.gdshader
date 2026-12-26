shader_type spatial;
// O miolo das magias: uma bola que ferve, com veios quentes (core) subindo
// entre outros mais escuros (rim), e a borda comida pelo mesmo desenho.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.35, 0.05, 1.0);
uniform float power = 2.2;
uniform float boil = 0.18;
uniform float speed = 5.0;
// Quanto já se desmanchou (0 inteira, 1 sumiu): abre buracos onde é mais frio.
uniform float gone = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

varying vec3 spot;

void vertex() {
	spot = NORMAL;
	float swell = noise(NORMAL * 2.5 + vec3(0.0, -TIME * speed, TIME * speed * 0.6));
	VERTEX *= 1.0 + (swell - 0.5) * boil * 2.0;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 rising = vec3(0.0, -TIME * speed * 0.7, TIME * speed * 0.25);
	float heat = noise(spot * 3.5 + rising) * 0.65 + noise(spot * 8.0 + rising * 1.7) * 0.35;
	float hot = smoothstep(0.5, 0.86, heat + facing * 0.14);
	vec3 deep = rim.rgb * 0.45;
	ALBEDO = mix(mix(deep, rim.rgb, smoothstep(0.2, 0.55, heat)), core.rgb, hot) * power;
	ALPHA = smoothstep(0.08, 0.4, facing + (heat - 0.5) * 0.7) * smoothstep(gone - 0.12, gone + 0.06, heat + 0.07) * (1.0 - smoothstep(0.85, 1.0, gone));
}
