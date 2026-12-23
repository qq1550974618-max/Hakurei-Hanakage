shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float power;
uniform float travel_m;
uniform bool swept=true;
void fragment(){
	float t=UV.x;
	float center=exp(-5.*pow(2.*UV.y-1.,2.));
	float passage=.40+.60*smoothstep(-.6,.8,sin(t*12.-travel_m*.95));
	ALBEDO=vec3(.74,.86,.88);
	ALPHA=power*COLOR.a*center*passage*smoothstep(0.,.09,t)*(1.-smoothstep(.37,.99,t));
}
