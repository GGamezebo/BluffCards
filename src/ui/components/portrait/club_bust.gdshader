shader_type canvas_item;
uniform vec2 box = vec2(1.);
uniform vec2 lean;
uniform float mono;
uniform float fade;
varying vec2 local;
void vertex() {
	local = VERTEX / box;
}
void fragment() {
	float light = 1.0 - smoothstep(0.0, 0.65, abs(local.x - 0.5 - lean.x * 0.55 + (local.y - 0.4) * lean.y));
	float value = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(value), mono) * (0.95 + 0.19 * light);
	COLOR.a *= 1.0 - smoothstep(1.0 - max(fade, 0.001), 1.0, local.y);
}
