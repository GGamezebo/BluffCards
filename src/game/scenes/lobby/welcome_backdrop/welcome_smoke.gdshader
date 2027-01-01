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
/// The buttons of the offer glow too: middle and half size of each, warm light in the smoke around.
uniform vec4 button_color : source_color = vec4(1.0, 0.78, 0.38, 1.0);
uniform vec2 play_at = vec2(360.0, 1000.0);
uniform vec2 play_half = vec2(210.0, 80.0);
uniform vec2 skip_at = vec2(230.0, 1160.0);
uniform vec2 skip_half = vec2(140.0, 46.0);
/// 0 = no glow, 1 = full; the quieter button takes this share of it.
uniform float buttons : hint_range(0.0, 1.0) = 0.0;
uniform float skip_share : hint_range(0.0, 1.0) = 0.6;
uniform float button_round = 38.0;
uniform float button_reach = 46.0;
/// How bright the air at the buttons is, and how much of their light the smoke catches.
uniform float button_halo : hint_range(0.0, 1.0) = 0.30;
uniform float button_smoke : hint_range(0.0, 2.0) = 0.35;
/// The glow slides from under the buttons (lean of the device), design units.
uniform vec2 button_shift = vec2(0.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float around(vec2 at, vec2 middle, vec2 half_size) {
	vec2 from = abs(at - middle - button_shift) - half_size + button_round;
	return exp(-max(length(max(from, 0.0)) - button_round, 0.0) / button_reach);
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
	float glow = (around(UV * area, play_at, play_half) + around(UV * area, skip_at, skip_half) * skip_share)
			* buttons * (0.88 + 0.12 * sin(TIME * 2.2));
	float warm = clamp(glow * glow * button_halo + glow * button_smoke * smoke, 0.0, 0.6);
	alpha = 1.0 - (1.0 - alpha) * (1.0 - warm);
	// A grain hides the steps of dark gradients.
	alpha += (hash(FRAGCOORD.xy) - 0.5) / 160.0 * step(0.004, alpha);
	vec3 white = mix(smoke_color.rgb, vec3(1.0), clamp(core + halo, 0.0, 1.0));
	COLOR = vec4(mix(white, button_color.rgb, clamp(glow, 0.0, 1.0)), clamp(alpha, 0.0, 1.0));
}
