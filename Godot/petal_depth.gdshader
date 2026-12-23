shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
global uniform vec4 shrine_weather;
uniform float rain_visibility=1.;
uniform vec2 face_uv=vec2(-3.);
uniform vec2 protected_radius=vec2(.075,.115);
varying float seed;
void vertex(){seed=INSTANCE_CUSTOM.r;}
void fragment(){
	vec2 p=2.*UV-1.;
	p.x+=.12*sin(p.y*2.+seed*3.);
	float tip=.83-.18*p.y;
	float shape=length(vec2(p.x/tip,p.y*1.07))+.19*smoothstep(.17,.74,p.y)*exp(-p.x*p.x*42.);
	float edge=1.-smoothstep(.86,.97,shape);
	float clear=smoothstep(.91,1.25,length((SCREEN_UV-face_uv)/protected_radius));
	ALBEDO=mix(vec3(.95,.66,.73),vec3(1.08,.92,.93),.36+.28*seed+.24*UV.y);
	ALPHA=rain_visibility*edge*clear*.82*(1.-.88*shrine_weather.w);
}
