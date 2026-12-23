shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D ink : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fold : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cavity : filter_linear_mipmap,repeat_enable;
uniform int family;
varying vec3 w;
varying float level;
varying float lift;
varying float bend;
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	level=VERTEX.y;
	lift=normalize(MODEL_NORMAL_MATRIX*NORMAL).y;
	bend=0.;
	if(family==3 || family==4){
		float grip=smoothstep(0.,family==3?.31:.56,level);
		vec4 wake=flower_furrow(w);
		float breeze=sin(w.z*.89+w.x*.63+TIME*1.28)+.34*sin(w.x*1.97-TIME*2.12);
		vec3 wind=foliage_wind*vec3(.016,0.,.009)*breeze*grip;
		bend=wake.z;
		wind+=wake.xzy*vec3(.25,-.16,.25);
		VERTEX+=inverse(mat3(MODEL_MATRIX))*wind*grip;
	}
}
void fragment(){
	float rain=shrine_weather.x;
	vec3 base=COLOR.rgb;
	bool herbs=family>=3;
	vec2 coords=herbs?UV:UV*vec2(3.5,1.7)+vec2(w.z,w.x)*.33;
	vec3 m=texture(ink,coords).rgb;
	float occlusion=texture(cavity,coords).r;
	float foot=herbs?smoothstep(-.03,.28,level):smoothstep(-.04,.21,level);
	if(family==1)foot=smoothstep(-.023,.066,level);
	if(family==2)foot=smoothstep(-.006,.012,level);
	if(family==5)foot=1.;
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	NORMAL_MAP=texture(fold,coords).rgb;
	NORMAL_MAP_DEPTH=herbs?.34:.45;
	if(herbs){
		bool flower=base.r>base.g*1.16;
		base*=vec3(.91+.125*m.r+.077*m.g+.048*m.b);
		base*=mix(.80,1.04,foot)*(1.-bend*.15);
		BACKLIGHT=base*(flower?.21:.30)*(1.-.84*shrine_weather.y);
	}else{
		base*=.75+.29*m.r+.117*m.g+.099*m.b;
		base*=mix(.62,1.05,foot);
	}
	float cold=shrine_weather.y*smoothstep(.12,.85,lift);
	if(herbs)cold=max(cold,shrine_weather.y*.49);
	float snow=smoothstep(.08,.81,cold*(.75+.31*m.g+.11*m.b));
	ALBEDO=mix(base*(1.-rain*(herbs?.14:.21)),vec3(.76,.821,.882)*(.93+.07*m.r),snow);
	ROUGHNESS=mix((herbs?.765:.87)-.18*rain,.925,snow);
	SPECULAR=mix(herbs?.118:.145,.245,rain);
	AO=mix(.64,1.,occlusion)*mix(.68,1.,foot);
	AO_LIGHT_AFFECT=.13;
	if(family==4){
		float bud=smoothstep(.013,.14,base.r-base.g*.80);
		EMISSION=base*(.014+.074*bud)*(1.-.95*shrine_weather.w)*(1.-snow)*(1.-.56*rain);
	}
}
