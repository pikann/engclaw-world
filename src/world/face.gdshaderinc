// A face drawn in layers over its skin: eyes, eyebrows and mouth, and a mark such as freckles. The
// iris is turned to the chosen colour, the eyebrows take the hair's and stubble is shaded in where the
// mask's blue says. Other characters have their whole face in one picture.
uniform bool layered = false;  // whether there is anything to put over the picture
uniform sampler2D eyes_layer : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D brows_layer : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D mouth_layer : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D mark_layer : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D face_mask : hint_default_black, filter_linear_mipmap;
uniform vec3 iris = vec3(-1.0, 1.0, 1.0);  // hue in turns (below 0 keeps the picture's), saturation, brightness
uniform vec4 brow = vec4(0.0);     // as written, not linear; a is whether to use it
uniform vec4 stubble = vec4(0.0);  // likewise, a is how strong
uniform vec3 shade = vec3(1.0);       // turns the picture's skin into theirs
uniform vec3 mark_shade = vec3(1.0);  // and a mark that is of the skin, such as freckles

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
	if (!layered) {
		return linear;
	}
	vec3 c = pow(linear, vec3(1.0 / 2.2)) * shade;
	c = mix(c, stubble.rgb, texture(face_mask, uv).b * stubble.a);
	vec4 eyes = texture(eyes_layer, uv);
	if (eyes.r > 0.55 && eyes.r > eyes.g && eyes.r - eyes.b > 0.1) {
		eyes.rgb *= shade;  // the crease over an eye and other lines drawn in the skin's colours
	}
	vec3 hsv = to_hsv(eyes.rgb);
	if (iris.x >= 0.0 && hsv.x > 0.514 && hsv.x < 0.681 && hsv.y > 0.08) {
		eyes.rgb = from_hsv(vec3(fract(iris.x + (hsv.x - 215.0 / 360.0) * 0.4), clamp(hsv.y * iris.y, 0.0, 1.0), clamp(hsv.z * iris.z, 0.0, 1.0)));
	}
	c = mix(c, eyes.rgb, eyes.a);
	vec4 brows = texture(brows_layer, uv);
	c = mix(c, mix(brows.rgb, brow.rgb, brow.a), brows.a);
	vec4 mouth = texture(mouth_layer, uv);
	c = mix(c, mouth.rgb, mouth.a);
	vec4 mark = texture(mark_layer, uv);
	c = mix(c, mark.rgb * mark_shade, mark.a);
	return pow(c, vec3(2.2));
}
