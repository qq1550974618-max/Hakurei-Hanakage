shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,fog_disabled;
uniform float age=0.;
void fragment(){
	float x=abs(2.*UV.y-1.);
	float core=exp(-8.*x*x);
	float halo=exp(-3.5*x*x)*(1.-smoothstep(.69,1.,x));
	float flick=.5+.5*sin(29.*UV.x-5.2*age);
	float star=COLOR.r;
	vec3 gold=mix(vec3(.46,.77,1.),vec3(1.,.73,.34),clamp(.77*core+.23*flick,0.,1.));
	ALBEDO=mix(gold,gold*1.5+vec3(.14,.11,.04),star);
	ALPHA=COLOR.a*(.18*halo+.52*core)*mix(.67,1.,flick);
}
