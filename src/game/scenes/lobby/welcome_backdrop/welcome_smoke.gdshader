shader_type canvas_item;
render_mode unshaded;

// The smoke of `smoke_plume.gdshader` over the whole screen, white, and the light behind the cards: near
// them the smoke and the air shine brightest white, farther away it stays a calm veil.

uniform vec4 smoke_color : source_color = vec4(0.93, 0.96, 0.96, 1.0);
/// Opacity of the smoke away from the light.
uniform float strength : hint_range(0.0, 1.5) = 0.6;
/// Size of the node in design units; the lengths below are measured in them.
uniform vec2 area = vec2(720.0, 1560.0);
/// Middle and half size of the lit cards.
uniform vec2 light_at = vec2(500.0, 690.0);
uniform vec2 light_half = vec2(130.0, 62.0);
/// 0 = no light, 1 = full.
uniform float light : hint_range(0.0, 1.0) = 0.0;
/// Corners of the light are this round.
uniform float light_round = 58.0;
/// How far the bright core and the soft halo go from the cards.
uniform float core_reach = 42.0;
uniform float halo_reach = 120.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float smoke = texture(TEXTURE, UV).r;
	vec2 from_cards = abs(UV * area - light_at) - max(light_half - light_round, 0.0);
	float far = max(length(max(from_cards, 0.0)) - light_round, 0.0);
	float core = exp(-far / core_reach) * light;
	float halo = exp(-far / halo_reach) * light;
	float veil = smoke * strength;
	float lit = core * core * (0.86 + 0.5 * smoke) + halo * (0.12 + 1.35 * smoke);
	float alpha = 1.0 - (1.0 - clamp(veil, 0.0, 1.0)) * (1.0 - clamp(lit, 0.0, 1.0));
	// A grain hides the steps of dark gradients.
	alpha += (hash(FRAGCOORD.xy) - 0.5) / 160.0 * step(0.004, alpha);
	COLOR = vec4(mix(smoke_color.rgb, vec3(1.0), clamp(core + halo, 0.0, 1.0)), clamp(alpha, 0.0, 1.0));
}
