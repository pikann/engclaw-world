// Characters take the town's light and shadows, with a soft cloth-like mottle.
shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;

uniform vec4 colour : source_color = vec4(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap;
uniform float mottle = 0.0;
uniform float grounding = 0.0;  // how much darker towards the feet
uniform float lift = 0.12;      // keeps faces and clothes readable in the shade

varying vec3 rest;  // the place on the model before posing, so the mottle does not crawl

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(17.1, 31.7, 47.3))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
}

void fragment() {
	vec3 c = colour.rgb * texture(picture, UV).rgb;
	c *= 1.0 + mottle * ((noise(rest * 0.09) - 0.5) + 0.7 * (noise(rest * 0.45) - 0.5));
	c *= mix(1.0 - grounding, 1.0, smoothstep(0.0, 120.0, rest.y));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * lift;
}
