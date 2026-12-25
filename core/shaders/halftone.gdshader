// Printed-comic look for a picture: rows of round dots that grow towards the lower edge, in the
// node's own pixels, so the raster keeps one size whatever the texture.
shader_type canvas_item;

uniform vec4 dot_color : source_color = vec4(0.04, 0.03, 0.03, 0.75);
uniform float cell = 11.0;
// The dots start at this height and are fullest at the other (node pixels).
uniform float from_y = 180.0;
uniform float to_y = 460.0;
uniform float fullness : hint_range(0.0, 1.0) = 0.62;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * at / cell;
	float d = length(fract(q) - 0.5);
	float size = fullness * clamp((at.y - from_y) / (to_y - from_y), 0.0, 1.0);
	float dot_mask = (1.0 - smoothstep(size - 0.08, size + 0.08, d)) * step(0.02, size);
	COLOR.rgb = mix(COLOR.rgb, dot_color.rgb, dot_mask * dot_color.a);
}
