// The player's face picture: the iris turned to the chosen colour, the eyebrows in the hair's
// colour and a shadow of stubble. The mask says where: r iris, g eyebrow, b stubble. Its default
// is black, so every other character keeps their picture.
uniform sampler2D face_mask : hint_default_black, filter_linear_mipmap;
uniform vec3 iris = vec3(-1.0, 1.0, 1.0);  // hue in turns (below 0 keeps the picture's), saturation, brightness
uniform vec4 brow = vec4(0.0);     // as written, not linear; a is whether to use it
uniform vec4 stubble = vec4(0.0);  // likewise, a is how strong

const vec3 FACE_SKIN = vec3(1.0, 0.945, 0.91);  // the picture's own

vec3 to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 from_hsv(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 own_face(vec3 linear, vec2 uv) {
	vec3 mask = texture(face_mask, uv).rgb;
	if (mask.r + mask.g + mask.b <= 0.0) {
		return linear;
	}
	vec3 c = pow(linear, vec3(1.0 / 2.2));
	vec3 hsv = to_hsv(c);
	if (mask.r > 0.5 && iris.x >= 0.0 && hsv.x > 0.514 && hsv.x < 0.681 && hsv.y > 0.08) {
		c = from_hsv(vec3(fract(iris.x + (hsv.x - 215.0 / 360.0) * 0.4), clamp(hsv.y * iris.y, 0.0, 1.0), clamp(hsv.z * iris.z, 0.0, 1.0)));
	}
	if (mask.g > 0.01 && brow.a > 0.0) {
		c = mix(FACE_SKIN, brow.rgb, mask.g);
	}
	c = mix(c, stubble.rgb, mask.b * stubble.a);
	return pow(c, vec3(2.2));
}
