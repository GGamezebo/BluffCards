// Screen dimmer with up to two spotlights. Put it on a full-rect ColorRect: its colour (with alpha)
// is the dimming. A spotlight is a soft round hole that lets what is under it through untouched,
// with a halo of light spilling round its edge onto the dimmed screen.
// Holes are in the rect's own pixels: xy = centre, z = radius (0 = off); animate them freely.
// Light colours: rgb = the light, a = its strength (0 = a bare hole).
shader_type canvas_item;

uniform vec2 rect_size = vec2(720.0, 1560.0);
uniform vec3 hole_a = vec3(0.0);
uniform vec3 hole_b = vec3(0.0);
uniform vec4 light_a : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 light_b : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Share of a hole's radius over which the dimming comes back.
uniform float softness : hint_range(0.0, 1.0) = 0.45;
// The halo reaches this many radii from the centre.
uniform float halo_span : hint_range(1.0, 4.0) = 1.9;

float clear(vec2 p, vec3 h) {
	if (h.z <= 0.0) {
		return 1.0;
	}
	return smoothstep(h.z * (1.0 - softness), h.z, length(p - h.xy));
}

float halo(vec2 p, vec3 h, float strength) {
	if (h.z <= 0.0 || strength <= 0.0) {
		return 0.0;
	}
	float d = length(p - h.xy);
	float rise = smoothstep(h.z * (1.0 - softness), h.z, d);
	float fall = 1.0 - smoothstep(h.z, h.z * halo_span, d);
	return strength * rise * fall * fall;
}

void fragment() {
	vec2 p = UV * rect_size;
	float dim = COLOR.a * min(clear(p, hole_a), clear(p, hole_b));
	float ga = halo(p, hole_a, light_a.a);
	float gb = halo(p, hole_b, light_b.a);
	float alpha = clamp(dim + ga + gb, 0.0, 1.0);
	vec3 rgb = (COLOR.rgb * dim + light_a.rgb * ga + light_b.rgb * gb) / max(dim + ga + gb, 0.0001);
	COLOR = vec4(rgb, alpha);
}
