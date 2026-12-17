shader_type canvas_item;
render_mode unshaded;

// Orthogonal local frame of the card, viewed with a perspective camera.
// Cast one ray per pixel so the front and rear never shear or mirror text.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform vec2 angles;
uniform float reveal = 1.0;
const vec2 HALF = vec2(424.0, 257.0);
const float CAMERA = 1800.0;

varying vec2 pos;

void vertex() {
	// Fit the projected corners between the heading and the controls.
	float depth = HALF.x * abs(sin(angles.x));
	float a = cos(angles.y), b = abs(sin(angles.y));
	float y = depth * b + HALF.y * a;
	float z = abs(depth * a - HALF.y * b);
	float extent = y * CAMERA / (CAMERA - z);
	float opposite = abs(depth * b - HALF.y * a) * CAMERA / (CAMERA - depth * a - HALF.y * b);
	float fit = min(1.0, 274.0 / max(extent, opposite));
	pos = (UV - 0.5) * vec2(1300.0, 780.0) / (reveal * fit);
}

void fragment() {
	float c = cos(angles.x), s = sin(angles.x);
	float a = cos(angles.y), b = sin(angles.y);
	vec3 across = vec3(c, s*b, -s*a);
	vec3 down = vec3(0.0, a, b);
	vec3 normal = cross(across, down);
	mat3 basis = transpose(mat3(across, down, normal));
	vec3 origin = basis * vec3(0.0, 0.0, CAMERA);
	vec3 ray = basis * vec3(pos, -CAMERA);
	// Intersect a thin slab, retaining a visible edge even at 90 degrees.
	vec3 half_size = vec3(HALF, 3.0);
	vec3 inv = mix(vec3(-1.0), vec3(1.0), greaterThanEqual(ray, vec3(0.0))) / max(abs(ray),vec3(0.00001));
	vec3 t1 = (-half_size - origin) * inv;
	vec3 t2 = ( half_size - origin) * inv;
	vec3 entry = min(t1, t2);
	vec3 exit_t = max(t1, t2);
	float t = max(max(entry.x,entry.y),entry.z);
	if (t > min(min(exit_t.x,exit_t.y),exit_t.z)) discard;
	vec3 hit = origin + t * ray;
	vec2 corner = abs(hit.xy) - HALF + 26.0;
	float alpha = 1.0 - smoothstep(25.0,27.0,length(max(corner,vec2(0.0))));
	vec3 color = vec3(0.35, 0.38, 0.43);
	if (entry.z >= max(entry.x,entry.y)) {
		bool rear = hit.z < 0.0;
		vec2 st = (hit.xy / HALF + 1.0) * 0.5;
		if (rear) st.x = 1.0 - st.x;
		// All five original sheets have the same two stacked faces.
		vec2 pixel = vec2(12.0, rear ? 711.0 : 24.0) + st * vec2(1097.0, rear ? 666.0 : 662.0);
		color = texture(sheet, pixel / vec2(textureSize(sheet,0))).rgb;
		color *= 0.74 + 0.43 * abs(normal.z);
		float glint = max(0.0, 1.0 - abs(st.x + 0.2*st.y - 0.6 - normal.x)*4.0);
		color += vec3(0.085,0.095,0.12) * glint * abs(s);
	}
	COLOR = vec4(color,alpha);
}
