shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 lean;

void fragment() {
    vec2 aspect = 1.0 / SCREEN_PIXEL_SIZE;
    aspect /= min(aspect.x, aspect.y);
    vec2 lamp = vec2(0.5, 0.0) + vec2(lean.x * 0.23, 0.034 + lean.y * 0.011) / aspect;
    vec2 p = (UV - lamp) * aspect;
    float d = length(p);
    float lens = 1.0 - smoothstep(0.009, 0.016, length(p * vec2(1.0, 1.8)));
    float glow = 0.8 * exp(-d * 31.0) + 0.22 * exp(-d * 8.0);
    float width = 0.012 + max(p.y, 0.0) * 0.42;
    float axis = abs(p.x + p.y * lean.x * 0.58) / width;
    float beam = (1.0 - smoothstep(0.25, 1.25, axis)) * smoothstep(0.0, 0.02, p.y);
    beam *= 0.18 * (1.0 - smoothstep(0.0, 0.74, UV.y));
    COLOR = vec4(vec3(1.0, 0.81, 0.49) * (glow + beam) + vec3(lens), COLOR.a);
}
