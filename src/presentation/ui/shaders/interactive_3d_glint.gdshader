shader_type canvas_item;
// Lightweight 3D lamp sheen & edge-rim catchlight shader for card-play flight and selection pulse.
// Completely invisible at rest (sweep_alpha == 0 && flight_tilt == 0); zero hover clutter.

uniform float sweep_pos : hint_range(-0.6, 1.6) = -0.6;
uniform float sweep_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float flight_tilt : hint_range(-1.0, 1.0) = 0.0; // Non-zero only while card turns in flight
uniform vec4 rim_color : source_color = vec4(0.95, 0.89, 0.74, 1.0);
uniform float corner_px : hint_range(0.0, 20.0) = 9.0;
uniform vec2 rect_size = vec2(112.0, 148.0);

float rounded_box_sdf(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	float tilt_mag = abs(flight_tilt);
	if (sweep_alpha <= 0.002 && tilt_mag <= 0.002) {
		discard;
	}
	vec2 px = UV * rect_size;
	vec2 half_sz = rect_size * 0.5;
	float r = min(corner_px, min(half_sz.x, half_sz.y));
	float dist = rounded_box_sdf(px - half_sz, half_sz - vec2(0.5), r);
	if (dist > 0.5) {
		discard;
	}
	float mask = smoothstep(0.5, -1.0, dist);

	// Diagonal overhead tabletop lamp reflection sweep
	float diag = UV.x * 0.68 + UV.y * 0.32;
	float sweep_band = exp(-pow((diag - sweep_pos) * 7.2, 2.0)) * sweep_alpha * 0.46;

	// Subtle 3D plane shading & leading-edge rim catchlight while card turns in mid-air
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float plane_shade = centered.x * (-flight_tilt) * 0.14;
	float lit_face = max(plane_shade, 0.0);
	float dark_face = max(-plane_shade, 0.0);
	float edge_band = smoothstep(-3.8, -0.8, dist) * smoothstep(0.5, -0.5, dist);
	float leading_edge = clamp(centered.x * sign(-flight_tilt) * 0.7 + (1.0 - UV.y) * 0.4, 0.0, 1.0);
	float rim_glint = edge_band * leading_edge * tilt_mag * 0.48;

	vec3 light_col = mix(vec3(1.0, 0.99, 0.95), rim_color.rgb, 0.35);
	vec3 shadow_col = vec3(0.18, 0.15, 0.11);
	float total_light = sweep_band + lit_face + rim_glint;
	float total_dark = dark_face;
	float out_a = clamp(total_light + total_dark, 0.0, 0.62) * mask;
	vec3 out_rgb = light_col * total_light + shadow_col * total_dark;
	if (out_a > 0.001) {
		out_rgb /= max(total_light + total_dark, 0.001);
	}
	COLOR = vec4(out_rgb, out_a);
}
