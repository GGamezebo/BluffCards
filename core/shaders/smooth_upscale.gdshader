shader_type canvas_item;

// A small picture shown larger than it is: smoother and a little sharper than the plain filter (Catmull-Rom).
// Its colours stay as they are.

// `COLOR` of a fragment already holds the texture: the tint of the node comes from here.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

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
	COLOR = c * tint;
}
