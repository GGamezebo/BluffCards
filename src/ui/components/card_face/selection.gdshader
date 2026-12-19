shader_type canvas_item;

// Lighten the paper more at the top, keeping the grain and rounded corners.
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 1.0, 0.985), 0.50 - 0.22 * UV.y);
}
