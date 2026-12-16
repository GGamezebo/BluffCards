shader_type canvas_item;
render_mode unshaded;

// Distances in card heights. The same falloff surrounds a single card and a wide fan.
uniform vec2 half_extent = vec2(1.0);
uniform float margin = 0.55;
uniform vec4 light_color : source_color = vec4(1.0, 0.89, 0.66, 1.0);

// Read the fade before Godot multiplies it by the original radial texture.
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0) * (half_extent + margin);
	float radius = min(half_extent.x, half_extent.y) * 0.8;
	vec2 q = max(p - half_extent + radius, vec2(0.0));
	float distance_to_edge = length(q) - radius;
	float strength = 1.0 - smoothstep(-0.32, margin, distance_to_edge);
	COLOR = vec4(light_color.rgb, light_color.a * opacity * strength);
}
