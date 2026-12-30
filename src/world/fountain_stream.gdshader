// A falling stream: clear water with white streaks running along it. UV.x goes round the stream and UV.y is
// how far along it, from 0 where it leaves to 1 where it lands.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_never, diffuse_lambert_wrap;

uniform vec3 water : source_color = vec3(0.40, 0.76, 0.92);
uniform vec3 foam : source_color = vec3(0.95, 0.99, 1.0);
uniform float dusk = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(17.1, 31.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float next = mod(i.x + 1.0, 6.0);  // the streaks meet round the back
	return mix(mix(hash(i), hash(vec2(next, i.y)), f.x), mix(hash(i + vec2(0, 1)), hash(vec2(next, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	float streak = noise(vec2(UV.x * 6.0, UV.y * 9.0 - TIME * 5.0));
	float white = max(step(0.66, streak), smoothstep(0.86, 1.0, UV.y));
	ALBEDO = mix(water, foam, white);
	ALPHA = mix(0.64, 0.95, white) * smoothstep(0.0, 0.05, UV.y);
	ROUGHNESS = 0.15;
	EMISSION = ALBEDO * (0.12 + 0.3 * dusk);
}
