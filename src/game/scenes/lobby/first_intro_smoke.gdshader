shader_type canvas_item;

// Smoky haze behind the cards: soft billows with brighter wisps curling through them. Four samples of
// value noise per pixel, no textures or loops; pixels outside the oval cost nothing. Only the noise
// travels with TIME, no amplitude depends on it, so the smoke looks the same however long the app runs.

/// Thin fog between the wisps.
uniform vec4 haze_color : source_color = vec4(0.52, 0.72, 0.71, 1.0);
/// The densest wisps.
uniform vec4 wisp_color : source_color = vec4(0.93, 0.96, 0.95, 1.0);
/// Rise speed, hundreds of design units per second.
uniform float rise : hint_range(0.0, 1.0) = 0.22;
/// Overall opacity.
uniform float strength : hint_range(0.0, 1.0) = 0.8;
/// Opacity of the even fog, of a billow and of a wisp over them.
uniform vec3 density = vec3(0.12, 0.38, 0.75);
/// How far the wisps curl.
uniform float curl : hint_range(0.0, 4.0) = 1.7;
/// Size of the node in design units; `reach` and `clear_top` are measured in them.
uniform vec2 node_size = vec2(480.0, 360.0);
/// Half size of the oval, nothing is left at its edge.
uniform vec2 reach = vec2(228.0, 172.0);
/// Heights over the node's centre where the smoke starts to thin and where it ends (the caption is there).
uniform vec2 clear_top = vec2(50.0, 125.0);
/// Drift upwards while it dissolves.
uniform float dissolve_drift = 40.0;
/// 0 = smoke in place, 1 = gone (the script moves it after the first tap).
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = (UV - 0.5) * node_size;
	float mask = 1.0 - smoothstep(0.4, 1.0, length(at / reach));
	mask *= smoothstep(-clear_top.y, -clear_top.x, at.y);
	if (mask <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = vec2(at.x, at.y + dissolve * dissolve_drift) / 100.0;
		p.y += TIME * rise;
		vec2 bend = vec2(vnoise(p * 1.3 + vec2(0.0, TIME * 0.09)), vnoise(p * 1.3 + vec2(17.2, TIME * 0.13))) - 0.5;
		float billows = smoothstep(0.1, 0.9, vnoise(p * vec2(1.1, 0.8) + bend * curl + 31.7));
		// A ridge of the noise, sharpened into a thread that is thicker inside a billow.
		float wisps = 1.0 - abs(2.0 * vnoise(p * vec2(1.9, 1.1) + bend * curl * 1.6 + 7.3) - 1.0);
		wisps *= wisps * wisps * (0.4 + 0.6 * billows);
		COLOR.rgb = mix(haze_color.rgb, wisp_color.rgb, wisps);
		COLOR.a = min(dot(density, vec3(1.0, billows, wisps)), 1.0) * mask * strength * (1.0 - dissolve);
	}
}
