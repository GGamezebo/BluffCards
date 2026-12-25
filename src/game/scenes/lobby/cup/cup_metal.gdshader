shader_type canvas_item;

// Shows the authored trophy picture with its own colours (`metal_mix` 0); a raised `metal_mix`
// re-casts it between `metal_dark` (its shadows, black parts too: keep it near black) and
// `metal_light` (its highlights). A soft diagonal sheen can sweep over it
// (`glint_pos` 0..1, off outside); `dim` darkens a trophy that cannot be entered yet.

uniform vec4 metal_dark : source_color = vec4(0.5, 0.33, 0.06, 1.0);
uniform vec4 metal_light : source_color = vec4(1.0, 0.86, 0.45, 1.0);
/// 0 = the picture's own colours, 1 = fully the metal.
uniform float metal_mix : hint_range(0.0, 1.0) = 0.0;
/// Brightness of the whole cup (a trophy that cannot be entered yet is dimmer).
uniform float dim : hint_range(0.0, 1.0) = 1.0;
uniform float glint_pos = -1.0;
uniform float glint_width : hint_range(0.01, 0.5) = 0.1;
/// Strength of the additive sheen (it takes the picture's own hue, so it never recolours the art).
uniform float glint_power : hint_range(0.0, 1.0) = 0.35;
/// The cup's region of its atlas (x, y, w, h, normalized); (0, 0, 1, 1) for a plain texture.
/// Only the sweep uses it, to get a 0..1 coordinate of this cup; texture sampling is untouched.
uniform vec4 atlas_region = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	// COLOR comes in already multiplied by the texture; sampling it again would square the alpha.
	vec4 tex = COLOR;
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 metal = mix(metal_dark.rgb, metal_light.rgb, smoothstep(0.04, 0.9, lum));
	vec3 rgb = mix(tex.rgb, metal, metal_mix);
	vec2 local = (UV - atlas_region.xy) / max(atlas_region.zw, vec2(0.0001));
	float d = (local.x * 0.7 + local.y * 0.3) - glint_pos;
	float band = exp(-(d * d) / (glint_width * glint_width));
	// Sheen follows the metal's own hue at full brightness: lights it up without bleaching to white.
	vec3 hue = rgb / max(max(max(rgb.r, rgb.g), rgb.b), 0.001);
	rgb += glint_power * band * smoothstep(0.15, 0.8, lum) * hue;
	rgb = clamp(rgb, 0.0, 1.0);
	COLOR = vec4(rgb * dim, tex.a);
}
