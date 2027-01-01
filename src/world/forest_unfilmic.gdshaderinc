// Godot's filmic tonemapper run backwards, so the painting's colours come out as painted
vec3 unfilmic(vec3 wanted) {
	const float SA = 0.88, SB = 0.6, LA = 0.1, TS = 0.2, TN = 0.01, TD = 0.3;  // Godot's constants
	float w = forest_white;
	float top = (w * (SA * w + LA * SB) + TS * TN) / (w * (SA * w + SB) + TS * TD) - TN / TD;
	vec3 y = clamp(wanted, vec3(0.0), vec3(0.985)) * top + TN / TD;
	vec3 a = SA * (1.0 - y);
	vec3 b = LA * SB - SB * y;
	vec3 c = TS * TN - TS * TD * y;
	return (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
}
