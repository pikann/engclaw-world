// The still water of the fountain's basin and bowl, with rings spreading from where the streams land.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque, diffuse_lambert_wrap;

uniform vec3 deep : source_color = vec3(0.17, 0.50, 0.58);
uniform vec3 shallow : source_color = vec3(0.50, 0.80, 0.82);
uniform vec3 foam : source_color = vec3(0.93, 0.98, 1.0);
uniform vec2 splashes[6];
uniform int splash_count = 0;
uniform float radius = 2.3;  // of the whole sheet, for how it pales towards the stone
uniform float dusk = 0.0;    // the crystal lights the water from above in the evening

varying vec2 place;

void vertex() {
	place = VERTEX.xz;
	VERTEX.y += 0.008 * (sin(TIME * 2.1 + VERTEX.x * 3.3) + sin(TIME * 1.7 + VERTEX.z * 4.1));
}

void fragment() {
	float far = clamp(length(place) / radius, 0.0, 1.0);
	vec3 c = mix(deep, shallow, far * far);
	// drifting patches of light, hard-edged like the rest of the town's paint
	float light = sin(place.x * 4.0 + TIME * 0.8) + sin(place.y * 5.0 - TIME * 0.6) + sin((place.x + place.y) * 3.0 + TIME);
	c = mix(c, shallow, 0.45 * step(1.6, light));
	float white = 0.0;
	for (int i = 0; i < splash_count; i++) {
		float d = distance(place, splashes[i]);
		float ring = step(0.84, fract(d * 2.6 - TIME * 1.1)) * (1.0 - smoothstep(0.2, 0.85, d));
		float edge = 0.23 + 0.035 * sin(atan(place.y - splashes[i].y, place.x - splashes[i].x) * 5.0 + TIME * 6.0);
		white = max(white, max(ring * 0.6, 1.0 - step(edge, d)));
	}
	ALBEDO = mix(c, foam, white);
	ALPHA = mix(0.84, 0.96, white);
	ROUGHNESS = 0.18;
	EMISSION = vec3(0.10, 0.45, 0.55) * dusk * (0.35 + 0.4 * white) * (1.0 - far * 0.6);
}
