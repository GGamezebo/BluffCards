shader_type canvas_item;
render_mode unshaded;

// A bright outline of a cloud button with a glint running on it: the light stands over the button and
// moves with the lean of the device, a little by itself when nothing moves.

uniform vec4 rim_color : source_color = vec4(1.0, 0.94, 0.74, 1.0);
/// Size of this node and of the margin around the button, design units.
uniform vec2 box = vec2(440.0, 190.0);
uniform float margin = 8.0;
uniform float corner = 38.0;
/// Width of the line, and how far its soft edge goes outside.
uniform float width = 4.5;
uniform float soft = 6.0;
/// The line away from the light and the line in it.
uniform float calm : hint_range(0.0, 1.0) = 0.45;
uniform float glint : hint_range(0.0, 1.5) = 1.0;
uniform vec2 lean = vec2(0.0);

void fragment() {
	vec2 middle = box * 0.5;
	vec2 at = UV * box - middle;
	vec2 half_size = middle - margin;
	vec2 q = abs(at) - half_size + corner;
	// < 0 inside the button.
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	float line = smoothstep(-width - 1.0, -width, edge) * (1.0 - smoothstep(0.0, 1.0, edge));
	float glow = step(0.0, edge) * exp(-edge / soft * 2.0) * (1.0 - smoothstep(margin * 0.5, margin, edge));
	vec2 lamp = half_size * vec2(lean.x * 1.15 + 0.38 * sin(TIME * 1.1), -0.9 + lean.y * 1.5);
	float near = exp(-pow(length(at - lamp) / (half_size.x * 0.62), 2.0));
	float power = calm + glint * near;
	COLOR = vec4(mix(rim_color.rgb, vec3(1.0), clamp(near * 0.6, 0.0, 1.0)), clamp((line + glow * 0.6) * power, 0.0, 1.0));
}
