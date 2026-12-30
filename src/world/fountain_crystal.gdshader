// The crystal over the fountain: each facet keeps its own blue, glows a little and pales at the edges.
shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap;

uniform float dusk = 0.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float shimmer = 0.5 + 0.5 * sin(TIME * 1.6);
	ALBEDO = mix(COLOR.rgb * 0.7, vec3(1.0), edge * 0.35);
	ROUGHNESS = 0.08;
	EMISSION = COLOR.rgb * (mix(0.14, 0.55, dusk) + 0.08 * shimmer) + vec3(0.6, 0.9, 1.0) * edge * 0.2;
}
