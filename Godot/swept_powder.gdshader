shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_never;
uniform int grain_kind=0;
varying float visibility;
varying float seed;
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	seed=fract(dot(MODEL_MATRIX[3].xyz,vec3(.03,.04,.05))+INSTANCE_CUSTOM.x);
	float dist=length(center);
	visibility=smoothstep(.75,2.1,dist)*smoothstep(0.,.09,INSTANCE_CUSTOM.y)*(1.-smoothstep(.43,1.,INSTANCE_CUSTOM.y));
	if(grain_kind!=2 && in_haiden(MODEL_MATRIX[3].xyz))visibility=0.;
	vec2 extent=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*extent,0.),1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float a=atan(p.y,p.x);
	float plume=length(p)+.10*sin(3.*a+seed*11.)+.07*cos(5.*a-seed*9.);
	float soft=pow(1.-smoothstep(.05,1.,plume),2.);
	vec3 colour=vec3(.81,.89,1.03);float opacity=.62;
	if(grain_kind==1){
		soft=(1.-smoothstep(.07,.92,abs(p.x)+abs(p.y)*.73))*(.71+.29*sin(5.*a));
		colour=mix(vec3(.74,.89,1.),vec3(1.42,1.46,1.5),seed);opacity=.82;
	}else if(grain_kind==2){colour=vec3(.46,.36,.24);opacity=.22;}
	ALBEDO=colour;ALPHA=soft*opacity*visibility;
}
