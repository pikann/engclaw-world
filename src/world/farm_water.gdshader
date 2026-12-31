// The farm's water. The stream drifts towards the front of the island; with `falling` it pours down,
// in streaks, and thins out into spray at the bottom.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_lambert_wrap;

uniform bool falling = false;
uniform vec3 deep : source_color = vec3(0.17, 0.50, 0.62);
uniform vec3 shallow : source_color = vec3(0.45, 0.78, 0.84);
uniform vec3 foam : source_color = vec3(0.93, 0.98, 1.0);
uniform float ends_at = -100.0;  // how low a fall reaches, where it has all turned to spray
uniform float veil = 1.0;        // below one while a fall is thinned, to see through it

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!falling) {
		VERTEX.y += 0.014 * (sin(TIME * 2.0 + place.x * 3.1) + sin(TIME * 1.6 + place.z * 3.7));
	}
}

void fragment() {
	vec3 c;
	float alpha = 0.88;
	if (falling) {
		float across = place.x * 7.0 + place.z * 3.0;
		float streak = sin(across) + sin(across * 2.3 + 1.7) + sin(place.y * 3.2 + TIME * 9.0 + sin(across * 1.3) * 2.0);
		c = mix(deep, shallow, 0.7);
		c = mix(c, foam, step(1.2, streak));
		alpha = mix(0.86, 0.96, step(1.2, streak)) * smoothstep(ends_at, ends_at + 3.0, place.y);
	} else {
		// drifting patches of light, hard-edged like the rest of the town's paint
		float z = place.z - TIME * 0.55;
		float light = sin(place.x * 2.6 + sin(z * 1.3)) + sin(z * 3.1) + sin((place.x + z) * 1.9);
		c = mix(deep, shallow, 0.45 + 0.2 * sin(place.x * 0.7 + z * 0.5));
		c = mix(c, shallow, 0.6 * step(1.5, light));
		c = mix(c, foam, 0.3 * step(2.4, light));
	}
	ALBEDO = c;
	ALPHA = alpha * veil;
	ROUGHNESS = 0.2;
}
