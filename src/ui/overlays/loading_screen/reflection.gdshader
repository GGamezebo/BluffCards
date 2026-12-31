shader_type canvas_item;

uniform vec2 lean;

void fragment() {
    vec2 p = UV - vec2(0.5, 0.45);
    float light = dot(p, vec2(1.0, 0.36)) - dot(lean, vec2(0.32, 0.12));
    float sweep = 1.0 - smoothstep(0.0, 0.13, abs(light));
    float warm = smoothstep(0.08, 0.75, COLOR.r) * smoothstep(0.0, 0.24, COLOR.r - COLOR.b);
    COLOR.rgb += vec3(0.15, 0.135, 0.10) * sweep * warm;
}
