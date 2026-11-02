shader_type canvas_item;
render_mode unshaded;

uniform vec2 sample_scale = vec2(1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Cover without stretching; the source contains a feathered portrait and
	// Gaussian-blurred ambient background from the same moving frame.
	vec2 sample_uv = (UV - vec2(0.5)) * sample_scale + vec2(0.5);
	COLOR = texture(TEXTURE, sample_uv) * tint;
}
