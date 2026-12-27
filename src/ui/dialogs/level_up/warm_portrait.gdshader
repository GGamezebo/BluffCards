shader_type canvas_item;

// A portrait of the atlas enlarged for the warm scene of the window: smoother and a little sharper than the
// plain filter (Catmull-Rom), and its cold rim light turns gold.

uniform float warmth : hint_range(0.0, 1.0) = 1.0;
// Below 1 the shadows open: the lamp of the scene is brighter than the one of the atlas.
uniform float lift : hint_range(0.3, 1.5) = 0.62;
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.4);

void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 f = fract(at);
	vec2 base = (floor(at) + 0.5) * TEXTURE_PIXEL_SIZE;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 p0 = base - TEXTURE_PIXEL_SIZE;
	vec2 p12 = base + w2 / w12 * TEXTURE_PIXEL_SIZE;
	vec2 p3 = base + 2.0 * TEXTURE_PIXEL_SIZE;
	vec4 sum = vec4(0.0);
	vec3 xs = vec3(p0.x, p12.x, p3.x);
	vec3 ys = vec3(p0.y, p12.y, p3.y);
	vec3 wx = vec3(w0.x, w12.x, w3.x);
	vec3 wy = vec3(w0.y, w12.y, w3.y);
	for (int i = 0; i < 3; i++) {
		for (int j = 0; j < 3; j++) {
			vec4 one = texture(TEXTURE, vec2(xs[i], ys[j]));
			sum += vec4(one.rgb * one.a, one.a) * wx[i] * wy[j];
		}
	}
	vec4 c = clamp(vec4(sum.rgb / max(sum.a, 0.001), sum.a), 0.0, 1.0);
	float cold = smoothstep(0.0, 0.28, c.b - c.r) * warmth;
	float light = dot(c.rgb, vec3(0.3, 0.45, 0.25));
	c.rgb = mix(c.rgb, gold * light * 1.35, cold);
	c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(lift));
	COLOR = c * COLOR;
}
