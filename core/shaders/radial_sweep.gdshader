// The light a turning hand leaves behind: a ring sector that is brightest at `angle` and fades back
// against the clock over `span`. Angles in radians, 0 = up, clockwise. For a square rect.
shader_type canvas_item;

uniform vec4 light : source_color = vec4(0.973, 0.91, 0.69, 0.7);
uniform float angle = 0.0;
uniform float span : hint_range(0.0, 6.2832) = 2.0;
// Ring radii as shares of half the rect.
uniform float inner : hint_range(0.0, 1.0) = 0.08;
uniform float outer : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float back = mod(angle - atan(p.x, -p.y), TAU);
	float tail = span > 0.001 ? clamp(1.0 - back / span, 0.0, 1.0) : 0.0;
	float ring = smoothstep(inner, inner + 0.03, r) * (1.0 - smoothstep(outer - 0.02, outer, r));
	COLOR = vec4(light.rgb, light.a * tail * tail * ring);
}
