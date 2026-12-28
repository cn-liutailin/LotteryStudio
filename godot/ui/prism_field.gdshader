shader_type canvas_item;
render_mode unshaded;

// Coordinates are in the same 900-unit design frame as the labels. No hard iris.
uniform sampler2D cabinet : filter_linear, repeat_disable;
uniform float width;
uniform float clock;
uniform float level;
uniform float charge;
uniform float convergence;
uniform float impact;
uniform float lift;
uniform float after;

vec3 pastel(float index) {
	float channel = mod(index,6.0);
	if (channel<1.) return vec3(.93,.96,1.);
	if (channel<2.) return vec3(.65,.89,1.);
	if (channel<3.) return vec3(1.,.72,.93);
	if (channel<4.) return vec3(1.,.94,.65);
	if (channel<5.) return vec3(.71,1.,.85);
	return vec3(.81,.71,1.);
}

// The small second camera only captures the cabinet, never the spinning capsule.
vec4 soft_cabinet(vec2 p) {
	vec2 uv=p/(554.-39.*level)+.5;
	if (any(greaterThan(abs(uv-.5),vec2(.55)))) return vec4(0.);
	vec4 m=texture(cabinet,uv);
	for(int i=0;i<12;i++){
		float k=float(i)+1.;
		float angle=2.39996*k;
		m+=texture(cabinet,uv+vec2(sin(angle),cos(angle))*(.011*sqrt(k)*level));
	}
	return m/13.;
}

float noise1(float x) {
	return fract(52.982*fract(x*.06711056));
}

void fragment(){
	vec2 d=(UV-.5)*vec2(width,900.)+vec2(0.,10.);
	vec4 machine=soft_cabinet(d)*(1.-smoothstep(0.,.3,after));
	vec3 paper=vec3(.980,.973,1.);
	vec3 stage=paper*(1.-machine.a)+machine.rgb;
	vec3 color=mix(stage,vec3(.0863,.0392,.2118),.80);
	vec2 q=d+vec2(0.,lift);
	float r=length(q);
	float angle=atan(q.y,q.x)/TAU+.5;
	float open=max(0.,after);
	float nova=step(0.,after)*exp(-4.7*open);
	float shafts=.14*convergence*(1.-impact)+.79*step(0.,after);
	// Let the first flash recede, lift at reward and settle behind the names.
	float crown=smoothstep(.56,.81,open)*(1.-smoothstep(.87,1.22,open));
	float salute=smoothstep(1.33,1.46,open)*(1.-smoothstep(1.46,1.78,open));
	shafts*=1.-.48*smoothstep(.12,.56,open)+.24*crown+.13*salute-.32*smoothstep(1.49,2.02,open);
	float motion=.15*convergence*(1.-impact)+.85*step(0.,after)-.82*smoothstep(.48,1.46,after);
	float safe=smoothstep(145.,254.,UV.y*900.)*(1.-smoothstep(670.,790.,UV.y*900.));
	float haze=exp(-dot(q/vec2(455.,295.),q/vec2(455.,295.)));
	color+=level*vec3(.095,.06,.25)*haze;
	color+=vec3(.46,.57,.75)*(.14+.16*charge+.15*convergence)*(1.-impact)*exp(-r*r/49000.);
	// Eighteen moving blades with softened ends; leave the title and footer clear.
	float lane=angle*18.+clock*.35;
	float sector=abs(fract(lane)-.75);
	// Screen-space angular footprint, continuous across atan's wrap.
	float pixel_angle=length(fwidth(q))/(TAU*max(r,1.));
	float edge=clamp(18.*pixel_angle,.002,.18);
	float band=(1.-smoothstep(.20-edge,.20+edge,sector))*smoothstep(0.,edge,.25-sector);
	float falloff=exp(-pow(r/548.,2.))*(.24+.76*safe);
	color=mix(color,pastel(floor(lane)),shafts*band*falloff*.86);

	// Narrow perspective streaks enter from the edges, with varying reach.
	float stripe=angle*143.;
	float id=floor(stripe);
	float seed=noise1(id+7.);
	float reach=240.+285.*seed+75.*sin(8.*clock+id);
	float travel=smoothstep(reach,reach+230.,r);
	float stroke=abs(fract(stripe)-.5);
	float weight=(.024+.166*noise1(id*4.))*travel;
	float aa=clamp(143.*pixel_angle,.006,.23);
	float speed=(1.-smoothstep(weight-aa,weight+aa,stroke))*min(1.,weight/aa)*travel*step(.28,seed);
	color=mix(color,pastel(floor(seed*31.)),speed*motion*safe);
	color+=vec3(.47,.68,.95)*nova*exp(-r*r/208000.)*safe;
	color+=vec3(.22,.15,.06)*haze*(crown+.55*salute);
	color*=1.-.43*impact*safe;
	color+=vec3(1.,.76,.28)*exp(-dot(q/vec2(204.,17.),q/vec2(204.,17.)))*impact;
	float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))-.5;
	// Keep the cabinet in view as the hero takes over. Fade to clean paper on exit.
	color+=grain*.003;
	COLOR=after<0.?vec4(mix(stage,color,level),1.):vec4(color,level);
}
