shader_type canvas_item;

// A soft band of light that crosses a picture once: `way` 0 → 1 moves it from one side to the other.
// Outside of that nothing is changed.

uniform float way : hint_range(0.0, 1.0) = 0.0;
uniform float width : hint_range(0.01, 1.0) = 0.16;
uniform float slope = 0.45;
uniform vec4 light : source_color = vec4(1.0, 0.96, 0.8, 0.75);

void fragment() {
	float at = mix(-width - slope, 1.0 + width + slope, way);
	float band = 1.0 - smoothstep(0.0, width, abs(UV.x + (UV.y - 0.5) * slope - at));
	COLOR.rgb += light.rgb * light.a * band;
}
