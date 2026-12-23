shader_type spatial;
render_mode diffuse_burley;
#include "res://hill_cloud.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind=0; // cypress wood, dressed stone, then wild mossy rock
varying vec3 world;
varying vec3 face;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float top=clamp(face.y,0.,1.);
	vec2 uv=UV*vec2(1.04,.55);
	if(kind!=0){
		// World projection keeps the scale continuous across the separate profiles of the lantern.
		vec3 axis=abs(face);
		uv=axis.y>max(axis.x,axis.z)?world.xz:(axis.x>axis.z?world.zy:world.xy);
		uv*=kind==1?.94:.63;
	}
	vec3 albedo=texture(colour,uv).rgb;
	vec2 ridge=texture(grain,uv).rg*2.-1.;
	vec4 mask=texture(relief,world.xz*.35+world.y*vec2(.13,.26));
	float moss=kind==0?0.:smoothstep(.32,.68,mask.b+.24*top)*(kind==2?.81:.28)*(.28+.72*top);
	vec3 base=COLOR.rgb*albedo;
	if(kind==0){base=mix(base,vec3(.275,.156,.075)*(.45+dot(albedo,vec3(.75,1.1,.65))),.37);}
	else{base=mix(base,base*vec3(.58,.92,.53)+vec3(.016,.032,.007),moss);}
	if(kind==2){float tone=dot(base,vec3(.25,.60,.15));base=mix(vec3(tone),base,.68)*1.13+vec3(.012,.014,.015);}
	float rain=shrine_weather.x;
	float film=rain*smoothstep(.77,.98,top)*(1.-smoothstep(.40,.61,mask.b))*(1.-moss*.72);
	float damp=clamp(.39*rain+.59*film,0.,1.);
	base*=mix(vec3(1.),vec3(.56,.64,.62),damp);
	float snow=shrine_weather.y*smoothstep(.30,.91,top+.14*(mask.b-.5));
	ALBEDO=mix(base*hill_cloud(world.xz,TIME),vec3(.71,.78,.81),snow*.91);
	vec3 dp1=dFdx(world),dp2=dFdy(world);
	vec2 du=dFdx(uv),dv=dFdy(uv);
	vec3 b1=cross(dp2,face),b2=cross(face,dp1);
	vec3 t=b1*du.x+b2*dv.x,b=b1*du.y+b2*dv.y;
	float scale=inversesqrt(max(1.e-12,max(dot(t,t),dot(b,b))));
	float relief_depth=(kind==0?.27:(kind==1?.21:.43))*(1.-.78*film)*(1.-.7*snow);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(face+(t*ridge.x+b*ridge.y)*scale*relief_depth));
	ROUGHNESS=mix(mix(kind==0?.70:.77,.88,moss),mix(.46,.18,film),max(film,rain*.38));
	SPECULAR=mix(kind==0?.24:.21,.45,film);
}
