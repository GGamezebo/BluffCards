shader_type canvas_item;
uniform vec2 lean;
uniform float aspect = 1.77778;
uniform int hall;
uniform float sweep = -1.0;
uniform sampler2D previous : source_color, filter_linear;
uniform float blend = 1.0;

float band(float x, float a, float b) {
	return smoothstep(a,a+0.018,x)*(1.0-smoothstep(b-0.018,b,x));
}

void fragment() {
	// Keep the trophy at its native proportions. Let the room fill the sides.
	vec2 p = UV - 0.5;
	float scale = max(1., aspect * .5625);
	float distance_x = abs(p.x) * scale;
	float side = max(0., distance_x - .21);
	float falloff = 1. / .29 - 1. / (.5 * scale - .21);
	p.x = sign(p.x) * (min(distance_x, .21) + side / (1. + side * falloff));
	p = p * .974 + .5;
	float x = p.x;
	float y = p.y;
	float glass = 0.0;
	if (hall == 2) {
		glass = (band(x,.754,.884)+band(x,.902,1.02))*band(y,.102,.529);
	} else if (hall == 0) {
		glass = (band(x,.75,.851)+band(x,.881,.99))*band(y,.06,.33);
	} else if (hall == 5) {
		glass = (band(x,.781,.814)+band(x,.828,.852))*band(y,.206,.428);
	}
	float sides = smoothstep(.24,.40,abs(x-.5));
	vec2 uv = p + lean * (0.004 - sides*.006 - glass*.009);
	vec4 c = texture(TEXTURE,uv);
	float shine = band(x,.29,.71)*band(y,.13,.79)*max(0.,1.-abs(x+y*.24-sweep)*15.);
	c.rgb += shine*c.rgb*vec3(.52,.44,.28);
	if (hall == 3) {
		c.rgb *= 1.+band(x,-.1,.35)*(.05*sin(TIME*4.)+.04*sin(TIME*7.));
	}
	// A small pool of reflected light, tinted by each room.
	vec2 lamp = vec2(.09,.32);
	if (hall == 1) { lamp = vec2(.5,.08); }
	if (hall == 2) { lamp = vec2(.92,.125); }
	if (hall == 4 || hall == 5) { lamp = vec2(.44,.12); }
	float glow = 1.-smoothstep(.0,.23,length((p-lamp)*vec2(1.75,1.)));
	c.rgb += c.rgb*glow*(.08+.065*sin(TIME*1.6));
	if (blend < 1.) {
		c = mix(texture(previous,p),c,blend);
	}
	// Dissolve into the lobby, with a shorter fade over the cup than over the scenery.
	vec2 edge = min(UV, 1. - UV);
	float mask = smoothstep(.0, .19, edge.x) * smoothstep(0., mix(.09, .32, sides), edge.y);
	COLOR = vec4(c.rgb, c.a * mask);
}
