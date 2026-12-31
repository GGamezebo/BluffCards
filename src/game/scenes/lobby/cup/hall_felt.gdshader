shader_type canvas_item;

// Use the weave as a luminance map so even the warm halls retain their colour.
varying vec3 dye;

void vertex() {
	dye = COLOR.rgb;
}

void fragment() {
	float weave = texture(TEXTURE, UV).b;
	float light = smoothstep(0., .35, UV.y);
	COLOR = vec4(mix(vec3(.004,.05,.08), dye * weave, light), 1.);
}
