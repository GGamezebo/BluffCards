// Comic focus / speed lines on a full-rect ColorRect: wedges aimed at `centre`, clear in the middle.
// `flow` 0 = still lines (a comic plate); above 0 the lines break into dashes that rush outwards as
// `travel` grows (drive it from a script, so pauses and speed changes stay smooth).
shader_type canvas_item;

uniform vec2 rect_size = vec2(720.0, 1560.0);
uniform vec2 centre = vec2(0.5, 0.45);
uniform vec4 line_color : source_color = vec4(0.973, 0.91, 0.69, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.3;
uniform float lanes = 90.0;
// Clear radius and the radius of full strength, in half diagonals.
uniform float inner : hint_range(0.0, 1.0) = 0.42;
uniform float outer : hint_range(0.0, 1.5) = 0.95;
uniform float flow : hint_range(0.0, 1.0) = 0.0;
uniform float travel = 0.0;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	vec2 p = (UV - centre) * rect_size;
	float r = length(p) / (0.5 * length(rect_size));
	float a = (atan(p.y, p.x) / TAU + 0.5) * lanes;
	float h = hash(floor(a));
	float across = abs(fract(a) - 0.5) * 2.0;
	float start = inner + (h - 0.5) * 0.22;
	float reach = smoothstep(start, outer, r);
	// A wedge: a point at its inner end, wide at the edge of the screen.
	float wide = mix(0.15, 0.85, hash(floor(a) + 17.0)) * reach;
	float wedge = 1.0 - smoothstep(wide * 0.7, wide + 0.02, across);
	float dash = fract(r * 0.9 + h * 7.0 - travel * (0.7 + 0.6 * h));
	float run = smoothstep(0.0, 0.35, dash) * (1.0 - smoothstep(0.45, 0.6, dash));
	COLOR = vec4(line_color.rgb, line_color.a * strength * wedge * reach * mix(1.0, run, flow));
}
