shader_type canvas_item;

uniform vec2 lean;
uniform bool wide;
uniform float aspect = 1.78;
uniform float sweep = -1.0;
uniform sampler2D previous : source_color, filter_linear;
uniform float blend = 1.0;
uniform sampler2D city : source_color, filter_linear;
uniform sampler2D room : source_color, filter_linear;
uniform vec4 tone : source_color = vec4(1.0);

float glow(vec2 delta, vec2 radius) {
	vec2 d = delta / radius;
	return max(0., 1. - length(d));
}

void fragment() {
	// Only the scenery widens on short screens. Keep the prize centred on the rail.
	vec2 p = vec2(UV.x * 941., 162. + UV.y * 558.);
	vec2 sky = (p - vec2(-170.,64.) + lean * vec2(47.,23.)) / vec2(1320.,660.);
	vec3 scene = texture(city, sky).rgb * vec3(.76,.84,.98);
	vec2 moon = p - vec2(776.,254.) + lean * vec2(54.,30.);
	moon.x *= aspect / 1.69;
	float crescent = (1. - smoothstep(21.,23.,length(moon))) * smoothstep(21.,23.,length(moon+vec2(7.,5.)));
	scene += vec3(1.,.86,.65)*crescent + vec3(.07,.13,.2)*glow(moon,vec2(74.));
	vec2 pane = p + lean * vec2(15.,8.);
	float bars = min(abs(pane.y-584.), min(abs(pane.x-696.),abs(pane.x-916.)));
	bars = min(bars, min(abs(pane.x-596.),abs(pane.x-220.)));
	scene = mix(vec3(.008,.046,.081),scene,smoothstep(5.,7.,bars));
	scene *= .35 + .65 * smoothstep(180.,600.,p.x);
	scene += vec3(.33,.14,.03)*glow(p-vec2(52.,380.),vec2(269.,241.));
	vec4 near_layer = texture(room, p / vec2(941.,720.));
	scene = mix(scene, near_layer.rgb, near_layer.a);
	scene = mix(scene, tone.rgb * scene.b * 1.6, .65*smoothstep(.01,.22,scene.b-scene.r));
	scene = mix(vec3(.004,.05,.08),scene,smoothstep(162.,295.,p.y));

	vec2 q = vec2(.5+(UV.x-.5)*aspect*558./512.,(p.y-192.)/480.);
	vec2 uv = clamp(q,vec2(0.),vec2(1.));
	vec4 prize = texture(TEXTURE,uv);
	if (blend < 1.) {
		prize = mix(texture(previous,uv),prize,blend);
	}
	float in_bounds = step(0.,min(q.x,q.y))*step(max(q.x,q.y),1.);
	// The reflection contracts towards the stem. Vertical tilt moves the pool of light.
	float radius = max(.32,1.-smoothstep(.32,.71,q.y));
	float u = (q.x-.5)/radius;
	float dx = u - .085 - lean.x*.29 - lean.y*.05;
	float shine = glow(vec2(dx,q.y-.36-lean.y*.21),vec2(.15,.49));
	float strip = max(0.,1.-abs(dx)*38.);
	float flash = max(0.,1.-abs(q.x+.16*q.y-sweep)*14.);
	float metal = smoothstep(.09,.53,max(prize.r,prize.g));
	prize.rgb += vec3(1.,.89,.68)*metal*(shine*(.23+.35*strip)+.44*flash);
	prize.rgb += vec3(.52,.65,.85)*metal*glow(vec2(u+.28+lean.x*.17,q.y-.31),vec2(.062,.28));
	scene = mix(scene,prize.rgb,prize.a*in_bounds);
	scene += vec3(.45,.34,.18)*glow(p-vec2(470.-lean.x*280.,684.+lean.x*lean.x*6.),vec2(98.,4.));
	float edge = wide ? smoothstep(0., .10, min(UV.x, 1.-UV.x)) : 1.;
	COLOR = vec4(scene,edge * (1.-smoothstep(.973,1.,UV.y)));
}
