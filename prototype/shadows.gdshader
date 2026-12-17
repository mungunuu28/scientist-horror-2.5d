shader_type canvas_item;
render_mode unshaded;

// Canvas coordinates match the painted room. Sample the same animation pose
// as the actor, using its feet as the projection origin.
uniform sampler2D poses : filter_linear, repeat_disable;
uniform vec4 atlas_rect;
uniform vec2 feet;
uniform vec2 body_size;
uniform float facing;
uniform vec2 machine;
uniform vec2 ceiling;
uniform float warm_strength;
uniform float cool_strength;
uniform float flash;

float mask_at(vec2 local) {
	vec2 st = vec2(0.5 + local.x * facing / body_size.x, 1.0 - local.y / body_size.y);
	if (any(lessThan(st, vec2(0.0))) || any(greaterThan(st, vec2(1.0)))) {
		return 0.0;
	}
	return texture(poses, atlas_rect.xy + st * atlas_rect.zw).a;
}

// Widen the penumbra toward the head while keeping the shoes planted.
float shadow(vec2 pt, float softness) {
	if (abs(pt.x) > body_size.x * 0.5 + 12.0 || pt.y < -10.0 || pt.y > body_size.y + 10.0) {
		return 0.0;
	}
	vec2 d = vec2(softness, 0.0);
	return 0.36 * mask_at(pt) + 0.16 * (mask_at(pt+d) + mask_at(pt-d)
		+ mask_at(pt+d.yx) + mask_at(pt-d.yx));
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec2 rel = p - feet;
	vec3 col = COLOR.rgb;
	float back = 0.0;
	float front = 0.0;
	// Both shadows end at the edge of the walkable floor.
	if (rel.y <= 0.0 && rel.y > -23.0 && cool_strength > 0.0) {
		float t = -rel.y / 23.0;
		float offset = (feet.x - ceiling.x) * t * body_size.y / (feet.y - ceiling.y);
		back = shadow(vec2(rel.x - offset, t * body_size.y), 0.8 + t * 3.0)
			* cool_strength * (0.94 - t * 0.22);
	}
	if (rel.y <= 0.0) {
		float rise = -rel.y;
		vec2 edge = abs(p - machine) - vec2(118.0, 155.0);
		float window = length(max(edge, vec2(0.0))) - 39.0;
		// Grazing amber spill on the wall and outer pillars.
		vec2 spill = (p - machine) / vec2(480.0, 310.0);
		col += vec3(0.105, 0.065, 0.025) * exp(-dot(spill, spill))
			* smoothstep(0.0, 50.0, rise) * smoothstep(-40.0, 120.0, window);
	}
	// Short shadow from backlight on the front edge of the walkway.
	if (rel.y >= 0.0 && rel.y < 46.0 && warm_strength > 0.0) {
		float dx = feet.x - machine.x;
		float spread = 1.0 + abs(dx) / 450.0;
		float depth = 39.0 / sqrt(spread);
		float t = rel.y / depth;
		float emitter_height = max(feet.y - machine.y, 1.0);
		float reach = dx * (body_size.y / emitter_height) / spread;
		float height = body_size.y * t;
		front = shadow(vec2((rel.x - reach * t) / (1.0 + t * 0.26), height), 1.0 + t * 5.0)
			* warm_strength * (0.98 - t * 0.19);
	}
	if (abs(rel.y) < 12.0) {
		float contact = mask_at(vec2(rel.x, 4.0)) * (1.0 - smoothstep(0.0, 7.0, abs(rel.y)));
		col *= 1.0 - contact * 0.82;
	}
	if (abs(rel.y) < 85.0) {
		vec2 beam = (p - vec2(machine.x, feet.y)) / vec2(510.0, 35.0);
		vec2 pool = (p - vec2(ceiling.x, feet.y)) / vec2(365.0, 23.0);
		col += vec3(0.045,0.065,0.096) * exp(-dot(pool,pool));
		col += vec3(0.245,0.165,0.085) * exp(-dot(beam,beam)) * (1.0 + flash);
	}
	COLOR = vec4(col * (1.0 - max(back, front)), 1.0);
}
