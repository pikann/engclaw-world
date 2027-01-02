// Hushwood's models: lit as the farm's are, by the same sun and with its shadows. A tree between the
// player and the camera is left out above its foot, and the colour drains away towards the Great Hush.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 base : source_color = vec4(1.0);
uniform bool vertex_colours = false;
uniform bool tinted = false;    // takes the instance's tint
uniform float cutoff = 0.0;     // below this the paint is a hole
uniform float rough = 0.85;
uniform float glow = 0.0;      // a little light of its own, in its own colour
uniform float reach = 0.0;      // how near the sight line it is left out, for a size of one; 0 never is
uniform float from_height = 0.8;
uniform float sway = 0.0;
uniform vec3 forest_hero = vec3(100000.0, 0.0, 100000.0);
uniform vec3 forest_eye = vec3(100000.0, 0.0, 100000.0);
uniform float window = 0.0;  // up a tree, the leaves this near the sight line are left out
uniform vec3 clearing = vec3(0.0);  // x, z, radius of a fight: no tree stands between it and the eye
uniform bool tall = false;          // a tree or a great mushroom, trunk and all
uniform sampler2D mood : filter_linear, repeat_disable;  // red drains to grey, green hazes over
uniform vec4 extent;                                     // what the ground and mood cover: x0, x1, z0, z1

varying vec3 world;
varying flat vec3 tint;
varying float shown;

void vertex() {
	tint = tinted ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	vec3 root = MODEL_MATRIX[3].xyz;
	if (sway > 0.0) {
		float k = sway * smoothstep(0.35, 1.2, VERTEX.y);
		VERTEX.x += sin(TIME * 1.3 + root.x * 0.31 + root.z * 0.17 + VERTEX.y * 3.0) * k;
		VERTEX.z += sin(TIME * 1.1 + root.z * 0.29 + VERTEX.x * 2.0) * k * 0.7;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shown = 1.0;
	if (reach > 0.0) {
		vec2 b = forest_eye.xz - forest_hero.xz;
		vec2 c = root.xz - forest_hero.xz;
		float t = dot(c, b) / max(dot(b, b), 0.01);
		float near = clamp(t, 0.0, 1.0);
		float wide = reach * length(MODEL_MATRIX[0].xyz);
		if (t > -0.12 && t < 1.35) {
			float out_of_way = step(0.2, distance(c, b * near) - wide * mix(0.8, 1.3, near));
			shown = mix(1.0, out_of_way, step(from_height, world.y - root.y));
		}
	}
	if (tall && clearing.z > 0.0) {
		vec2 away = forest_eye.xz - clearing.xy;
		float along = clamp(dot(root.xz - clearing.xy, away) / max(dot(away, away), 0.01), 0.0, 1.0);
		if (distance(root.xz, clearing.xy + away * along) < clearing.z) {
			shown = 0.0;
		}
	}
}

void fragment() {
	vec4 c = base * texture(paint, UV);
	if (vertex_colours) {
		c *= COLOR;
	}
	if (c.a < cutoff) {
		discard;
	}
	if (PROJECTION_MATRIX[3][3] < 0.5) {  // not while the sun draws the shadows
		if (shown < 0.5) {
			discard;
		}
		if (window > 0.0 && cutoff > 0.0) {  // only what is cut out of a picture: leaves
			vec3 b = forest_eye - forest_hero;
			float t = clamp(dot(world - forest_hero, b) / max(dot(b, b), 0.01), 0.0, 1.0);
			if (distance(world, forest_hero + b * t) < window * mix(0.8, 1.5, t)) {
				discard;
			}
		}
	}
	vec3 colour = c.rgb * tint;
	vec2 at = vec2((world.x - extent.x) / (extent.y - extent.x), (world.z - extent.z) / (extent.w - extent.z));
	vec2 m = texture(mood, at).rg;
	float grey = dot(colour, vec3(0.3, 0.55, 0.15));
	colour = mix(colour, vec3(grey) * vec3(0.9, 0.98, 1.1), m.r * 0.85);
	ALBEDO = mix(colour, vec3(0.09, 0.16, 0.17), m.g * 0.5);
	ROUGHNESS = rough;
	EMISSION = ALBEDO * glow;
	SPECULAR = 0.3;
}
