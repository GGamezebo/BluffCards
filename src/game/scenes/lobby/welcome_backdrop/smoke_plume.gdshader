shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Cigarette smoke as a density map (red channel), drawn small in a SubViewport: `welcome_smoke.gdshader`
// stretches it over the screen and lights it. Each point is traced back along a whirling wind (the curl
// of a noise: the air is neither squeezed nor torn), so rising strands wind into thin silky curls.

const int STEPS = 6;

/// Size of the smoke in design units; the other lengths are measured in them.
uniform vec2 area = vec2(720.0, 1560.0);
/// Where the smoke comes from.
uniform vec2 source = vec2(500.0, 690.0);
/// 0 = no smoke yet, 1 = all over the area.
uniform float spread : hint_range(0.0, 1.0) = 1.0;
/// Offset of the whole smoke (parallax).
uniform vec2 shift = vec2(0.0);
/// Design units per one step of the noise: bigger = larger curls.
uniform float curl_size = 430.0;
/// Rise speed, steps per second.
uniform float rise = 0.075;
/// How far the wind has carried the smoke: more = tighter curls.
uniform float wind = 0.40;
/// How fast the wind changes.
uniform float change = 0.045;
/// Density of the haze, of the soft clouds and of the thin strands.
uniform vec3 density = vec3(0.06, 0.34, 0.80);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float stream(vec2 p) {
	p.y *= 0.72;
	return vnoise(p * 1.3 + vec2(TIME * change, 3.7)) + 0.34 * vnoise(p * 2.9 + vec2(19.1, -TIME * change * 1.6));
}

vec2 whirl(vec2 p) {
	const float gap = 0.04;
	float here = stream(p);
	return vec2(stream(p + vec2(0.0, gap)) - here, here - stream(p + vec2(gap, 0.0))) / gap;
}

float strands(vec2 p) {
	return vnoise(vec2(p.x * 3.4, p.y * 0.55) + 7.3) * 0.5 + vnoise(vec2(p.x * 7.6, p.y * 0.9) + 51.1) * 0.32
			+ vnoise(vec2(p.x * 16.0, p.y * 1.6) + 23.9) * 0.18;
}

void fragment() {
	vec2 at = UV * area;
	vec2 p = (at - shift) / curl_size;
	p.y += TIME * rise;
	float silk = 0.0;
	for (int i = 0; i < STEPS; i++) {
		p -= whirl(p) * wind / float(STEPS);
		// The way it came leaves streaks along the wind.
		if (i >= STEPS - 3) {
			silk += strands(p) / 3.0;
		}
	}
	float plume = vnoise(p * vec2(1.25, 0.6) + 31.7) * 0.68 + vnoise(p * vec2(2.7, 1.1) + 3.3) * 0.32;
	plume = smoothstep(0.24, 0.86, plume);
	plume *= plume;
	// Where the wind tears the map finer than its pixels a strand would break into dashes.
	float whole = 1.0 - smoothstep(4.0, 14.0, length(fwidth(p)) * curl_size / max(length(fwidth(at)), 0.001));
	float body = smoothstep(0.34, 0.82, silk);
	float line = pow(1.0 - abs(2.0 * smoothstep(0.30, 0.72, silk) - 1.0), 2.2);
	float smoke = density.x * (0.4 + 1.6 * plume) + density.y * plume * (0.15 + 1.5 * body * body)
			+ density.z * line * whole * (0.07 + 1.1 * plume) * (0.45 + body);
	// The front creeps out of the source in tongues.
	float way = length((at - source) * vec2(1.0, 0.8)) / length(area) + (vnoise(p * 1.8 + 5.1) - 0.5) * 0.5;
	float front = mix(-0.14, 1.1, spread);
	smoke *= 1.0 - smoothstep(front - 0.32, front, way);
	COLOR = vec4(vec3(clamp(smoke, 0.0, 1.0)), 1.0);
}
