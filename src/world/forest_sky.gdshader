// The sky round Hushwood: the painting's blue, paling downward into a sea of soft cloud.
shader_type sky;

uniform float forest_dusk = 0.0;
uniform float forest_white = 1.8;

#include "res://src/world/forest_unfilmic.gdshaderinc"

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float puffy(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.15;
}

void sky() {
	vec3 d = EYEDIR;  // the player and the painting both look down, so the sky seen is below the level
	vec3 c = mix(vec3(0.66, 0.78, 0.86), vec3(0.42, 0.65, 0.8), smoothstep(-0.72, -0.52, d.y));
	c = mix(c, vec3(0.29, 0.53, 0.74), smoothstep(-0.52, -0.3, d.y));
	c = mix(c, vec3(0.24, 0.45, 0.68), smoothstep(-0.3, 0.3, d.y));
	vec2 at = vec2(d.x * 9.0 + d.z * 4.0, d.y * 13.0 + d.z * 2.0);  // whole all the way round
	float n = puffy(at) * 0.75 + puffy(at * 0.4 + 7.0) * 0.45 - 0.1 + smoothstep(-0.52, -0.74, d.y) * 0.22;
	float cloud = smoothstep(0.6, 0.72, n) * smoothstep(0.4, -0.35, d.y);
	vec3 white = mix(vec3(0.74, 0.76, 0.87), vec3(0.98, 0.95, 0.89), smoothstep(0.52, 0.76, puffy(at * 1.7 + vec2(0.05, -0.3))));
	c = mix(c, white, cloud);
	c *= mix(vec3(1.0), vec3(0.17, 0.14, 0.42), forest_dusk);
	COLOR = unfilmic(c);
}
