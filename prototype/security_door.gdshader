shader_type canvas_item;
render_mode unshaded;

// Only the wall and door from the approved concept, behind the moving actors.
uniform sampler2D hall : source_color, filter_linear, repeat_disable;
uniform sampler2D stairs : source_color, filter_linear, repeat_disable;
const vec2 ORIGIN = vec2(1530.0, 110.0);
const vec2 READER = vec2(1577.0,487.0);
const vec2 TOP_LEFT = vec2(1611.0,360.0);
const vec2 PANEL = vec2(177.0,344.0);
uniform bool unlocked;
uniform float opening : hint_range(0, 1);
uniform float denied : hint_range(0, 1);

vec3 wall(vec2 p) {
	// Extend the lower panel past the seated figure in the source artwork.
	if (p.x < 1700.0 && p.y > 650.0) {
		p.y = 650.0 - (p.y - 650.0) * 0.6;
	}
	vec3 paint = texture(hall, p / vec2(textureSize(hall, 0))).rgb;
	if (unlocked) {
		float red = max(0.0, paint.r - paint.g);
		paint += vec3(-1.0, 1.0, 0.29) * red * (1.0 - smoothstep(43.0, 88.0, distance(p, READER)));
	}
	return paint;
}

void fragment() {
	vec2 p = ORIGIN + UV * vec2(330.0, 615.0);
	vec3 color = wall(p);
	vec2 light = p - READER;
	float alpha = smoothstep(1530.0, 1558.0, p.x) * smoothstep(110.0, 235.0, p.y);
	alpha *= 1.0 - smoothstep(705.0, 725.0, p.y);
	float glow = exp(-dot(light, light) / 1100.0);
	if (unlocked) {
		color += vec3(0.0, 0.12, 0.045) * glow;
	} else {
		color.r += 0.55 * glow * denied;
	}

	// A rigid slab swings inward on the right jamb. Project its free edge
	// toward the vanishing point, then recover the material UV per pixel.
	vec2 uv = (p - TOP_LEFT) / PANEL;
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		if (opening > 0.0) {
			float angle = opening * 1.43;
			float depth = 0.37 * sin(angle);
			float run = 1.0 - uv.x;
			float u = run / max(0.001, cos(angle) - depth * run);
			float v = (uv.y - 0.5) * (1.0 + depth * u) + 0.5;
			vec2 view = vec2(1190.0, 313.0) + uv * vec2(220.0, 422.0);
			color = texture(stairs, view / vec2(textureSize(stairs, 0))).rgb;
			float shade = smoothstep(0.0, 0.18, min(min(uv.x, 1.0-uv.x), uv.y));
			color *= vec3(0.69, 0.81, 0.98) * (0.17 + 0.83 * shade);
			if (u <= 1.0 && v >= 0.0 && v <= 1.0) {
				color = wall(TOP_LEFT + PANEL * vec2(1.0-u, v));
				color *= 1.0 - 0.52 * opening;
			} else if (run < cos(angle)/(1.0+depth) + 0.042*sin(angle) && abs(uv.y - 0.5) < 0.5/(1.0+depth)) {
				color = vec3(0.08, 0.10, 0.15);
			}
		}
		color += vec3(0.27, 0.39, 0.53) * smoothstep(697.0, 704.0, p.y) * (1.0-opening);
	}
	if (p.y > 704.0) color = mix(vec3(0.035, 0.04, 0.06), vec3(0.10, 0.15, 0.21), opening);
	COLOR = vec4(color, alpha);
}
