shader_type canvas_item;

// Colours a whole item (a line of text too) from the top to the bottom of its own box.

uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bottom : source_color = vec4(1.0);
// Own coordinates between which the colour turns, px.
uniform vec2 span = vec2(0.0, 100.0);

varying float down;

void vertex() {
	down = VERTEX.y;
}

void fragment() {
	COLOR *= mix(top, bottom, clamp((down - span.x) / max(1.0, span.y - span.x), 0.0, 1.0));
}
