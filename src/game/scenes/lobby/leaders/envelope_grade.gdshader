shader_type canvas_item;

// Preserve the seal and the metallic highlights while dyeing the paper and ribbon.
uniform vec4 paper : source_color = vec4(1.0);
uniform vec4 ribbon : source_color = vec4(1.0);
uniform bool graded = false;
void fragment() {
    vec4 src = texture(TEXTURE, UV);
    vec3 ink = src.rgb;
    if (graded) {
        float light = max(ink.r, max(ink.g, ink.b));
        float cloth = smoothstep(0.02, 0.15, ink.r - ink.b) * smoothstep(0.2, 0.55, ink.g / max(ink.r, 0.001));
        float card = smoothstep(0.01, 0.08, max(ink.g,ink.b) - ink.r);
        ink = mix(ink, paper.rgb * light, card);
        ink = mix(ink, ribbon.rgb * light, cloth);
        ink = mix(ink, vec3(1.0), smoothstep(0.80, 1.0, min(src.r,src.g)));
    }
    COLOR = vec4(ink, src.a);
}
