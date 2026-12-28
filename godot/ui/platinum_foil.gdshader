shader_type spatial;
render_mode unshaded,cull_back;

// Local foil follows the mesh. The spectral reflection stays in camera space.
uniform float seconds = 0.0;
uniform bool badge = false;
uniform bool companion = false;
uniform bool underside = false;
uniform float heat = 0.0;
varying vec3 local;
varying vec3 axis;

void vertex() {
	local = VERTEX;
	axis = MODELVIEW_MATRIX[2].xyz;
}

vec3 spectrum(float film) {
	return .74 + .26 * cos(TAU * (vec3(.0,.66,.33) + film));
}

float shine(float distance_to_band, float width){
	float pixel = fwidth(distance_to_band);
	float filtered = sqrt(width*width+.24*pixel*pixel);
	float x = distance_to_band / filtered;
	return exp(-x*x)*width/filtered;
}

float glitter(vec2 surface){
	vec2 cell = floor(surface);
	float key = fract(sin(dot(cell,vec2(43.7,19.3)))*4375.81);
	vec2 p = abs(fract(surface)-.5);
	float a = pow(max(0.,cos(key*TAU+seconds*(3.+4.*key))),10.);
	float tip = max(p.x,p.y) + min(p.x,p.y)*4.8;
	float footprint = length(fwidth(surface));
	float aa = min(.32,footprint*1.6);
	return a*(1.-smoothstep(.02-aa,.45+aa,tip))*smoothstep(.35,.8,key)*(1.-smoothstep(.14,.61,footprint));
}

void fragment(){
	vec3 n = normalize(NORMAL);
	vec3 up = normalize(axis);
	float light = dot(n,normalize(vec3(-.38,.74,.59)));
	float shadow = 1.-smoothstep(.04,.08,light);
	float deep = 1.-smoothstep(-.56,-.50,light);
	float rim = pow(1.-max(0.,n.z),3.);
	float flash = pow(max(0.,dot(n,normalize(vec3(-.42,.47,.78)))),70.);
	vec3 c;
	if (companion) {
		// Keep the smaller faces gold, even as they turn away from the light.
		float sweep=dot(local.xy,vec2(1.,-.58))+.46*up.x+.54*sin(5.*seconds);
		c=mix(vec3(1.,.76,.18),vec3(1.,.92,.47),clamp(.5+.8*local.y,0.,1.));
		c=mix(c,vec3(1.,.97,.72),.64*shine(sweep,.105));
		c=mix(c,vec3(1.,.65,.12),.28*shadow);
	} else if (badge) {
		float sweep = dot(local.xy,vec2(1.0,-.58)) + .46*up.x + .54*sin(5.*seconds);
		float stripe = shine(sweep,.11) + .56*shine(sweep-.18,.022);
		vec3 foil = spectrum(.55*sweep+.38*local.y + up.x*.39);
		vec3 gold = mix(vec3(1.,.65,.15),vec3(1.,.93,.52),smoothstep(-.42,.34,local.y));
		c = mix(gold,foil,.25+stripe*.4);
		c += .34*stripe + .45*glitter(local.xy*12.);
		if (local.z<-.048) {
			c=mix(vec3(.81,.75,1.),vec3(1.,.96,.89),smoothstep(-.016,.016,local.y-.55*local.x));
		}
		c *= 1.-.29*shadow;
	} else {
		float sweep = dot(n.xy,vec2(.66,.82))+.18*n.z+.16*sin(2.8*seconds)+.25*local.x;
		vec3 film = spectrum(.96*sweep+.18*n.y+.13*seconds);
		float band = shine(sweep-.23,.135)+.64*shine(sweep-.49,.034);
		c = mix(vec3(.91,.94,1.),film,.69+.19*sin(7.*sweep));
		c += vec3(.25,.26,.27)*band;
		c = mix(c,c*vec3(.7,.73,.91),shadow);
		c = mix(c,vec3(.51,.56,.76),.59*deep);
		c += .43*glitter(local.xy*23.);
		if (underside) {
			c=mix(vec3(.945,.961,1.),vec3(.659,.698,.847),shadow);
			c=mix(c,vec3(.451,.49,.659),deep);
		}
		c+=heat*shine(local.y,.048)*vec3(.92,.62,.19);
	}
	ALBEDO=clamp(c + (companion ? .2 : 1.)*(.22*rim + .53*flash),vec3(0.),vec3(1.));
}
