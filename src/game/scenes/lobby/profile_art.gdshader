shader_type canvas_item;
uniform float aspect = 1.235;
uniform vec2 lean = vec2(0.0);

void fragment() {
	// The dark strip below the clouds separates sky and skyline.
	float depth = 0.20 + 0.46 * smoothstep(0.19, 0.30, UV.y)
		+ 0.34 * smoothstep(0.62, 0.88, UV.y);
	vec2 uv = (UV - 0.5) * 0.942 + vec2(0.482, 0.5);
	uv += lean * vec2(0.022, 0.016) * depth;
	// Keep the moon round across viewports. Blend only in the gap above the skyline.
	float sky = 1.0 - smoothstep(0.20, 0.29, UV.y);
	uv.y = mix(uv.y, 0.135 + (uv.y - 0.135) * min(1.0, 1.25 / aspect), sky);
	uv.x = abs(uv.x);
	float river = smoothstep(0.89, 0.925, uv.y);
	float ripple = sin(uv.y * 410.0 + TIME * 1.5 + uv.x * 17.0)
		+ 0.6 * sin(uv.y * 274.0 - TIME * 1.9);
	uv.x += river * 0.0016 * ripple;
	vec4 art = texture(TEXTURE, uv);
	float shade = smoothstep(0.53, 0.67, UV.x) * (1.0 - smoothstep(0.69, 0.91, UV.y));
	art.rgb *= (1.0 - 0.69 * shade) * (1.0 + river * ripple * 0.08);
	COLOR = art;
}
