shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform float foliage_wind;
uniform int species=0;
uniform bool canopy=true;
uniform bool on_ground=false;
uniform sampler2D pigment:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D micro:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_colour:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_detail:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 wake_0=vec4(0.,-200.,0.,0.);
uniform vec4 wake_1=vec4(0.);
uniform vec4 wake_2=vec4(0.);
uniform vec4 wake_3=vec4(0.);
uniform vec3 flight_direction=vec3(0.,0.,-1.);
#include "res://cinema_cloud.gdshaderinc"
#include "res://canopy_light.gdshaderinc"
varying float sun_patch;
varying vec3 local_p;
varying vec3 local_n;
varying float view_gap;
varying float paint_gap;
varying float cloud;
varying float pack_ice;
vec2 wake(vec3 p,vec4 mark){
	vec3 diff=p-mark.xyz;
	float f=mark.w*(1.-smoothstep(.9,7.2,length(diff.xz)))*(1.-smoothstep(1.,5.5,abs(diff.y)));
	return (diff.xz+flight_direction.xz*.5)*f/max(length(diff.xz),.72);
}
#include "res://plant_snow.gdshaderinc"
void vertex(){
	vec3 leaf_axis,depth_terms;
	canopy_frame(VERTEX,MODEL_NORMAL_MATRIX,mat3(VIEW_MATRIX),.18,leaf_axis,depth_terms);
	outward_vs=leaf_axis;crown_depth=depth_terms;
	local_p=VERTEX;local_n=NORMAL;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	pack_ice=branch_load(p,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
	sun_patch=cinema_cloud(p,TIME);view_gap=distance(p,CAMERA_POSITION_WORLD);paint_gap=distance(p,detail_origin(CAMERA_POSITION_WORLD));
	cloud=.5+.5*sin(p.x*1.17-p.z*.69+sin(p.y*2.2));
	if(canopy){
		float sway=smoothstep(2.,8.,VERTEX.y);
		vec2 gust=wake(p,wake_0)+.57*wake(p,wake_1)+.29*wake(p,wake_2)+.14*wake(p,wake_3);
		vec2 d=(foliage_wind*(1.-smoothstep(13.,44.,paint_gap))*vec2(.055,.028)*sin(p.z*.63+p.x*.47+TIME*1.27)+gust*.36)*sway;
		VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(d.x,0.,d.y);
	}
}
void fragment(){
	if(canopy){
		vec3 n=normalize(local_n);
		vec3 surface_n=normalize(cross(dFdx(local_p),dFdy(local_p)));
		vec3 weights=pow(abs(surface_n)+vec3(.001),vec3(4.));weights/=dot(weights,vec3(1.));
		vec3 paint=texture(pigment,UV*1.54,0.).rgb;
		if(paint_gap<21.)paint=mix(paint,texture(pigment,local_p.yz*.70,0.).rgb*weights.x
			+texture(pigment,local_p.xz*.70,0.).rgb*weights.y+texture(pigment,local_p.xy*.70,0.).rgb*weights.z,1.-smoothstep(16.,21.,paint_gap));
		// Minor gaps in each spray pass sunlight through the same geometry that is rendered.
		if(species==0 && paint_gap<28. && dot(paint,vec3(.26,.60,.14))<.144*(1.-smoothstep(22.,28.,paint_gap)))discard;
		NORMAL=normalize(mix(NORMAL,normalize(outward_vs),species==0?.62:.48));
		AO=volume_ao(crown_depth,species==0);AO_LIGHT_AFFECT=.5;
		float side=crown_depth.z;
		float tone=mix(.76,1.14,side)*mix(.80,1.12,COLOR.r)*(.94+.11*cloud);
		float camera_noise=fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		if(view_gap<2.7 && camera_noise>smoothstep(.32,2.7,view_gap))discard;
		if(species==0){
			float petal=dot(paint,vec3(.31,.56,.13));
			vec3 c=mix(vec3(.66,.341,.385),vec3(1.,.835,.837),smoothstep(.16,.85,petal));
			ALBEDO=c*tone;EMISSION=c*(.042+.085*side)*mix(1.,.12,shrine_weather.w)*(1.-.39*shrine_weather.x);
			BACKLIGHT=vec3(.61,.32,.27)*(.65+.4*petal);
		}else{
			vec3 c=paint*(species==1?vec3(.68,.96,.81):vec3(.99,1.19,.87));
			ALBEDO=c*tone;BACKLIGHT=c*vec3(.92,1.10,.51);
		}
		ALBEDO=branch_snow(ALBEDO*volume_tint(crown_depth,species==0),pack_ice);
		NORMAL_MAP=texture(micro,UV*2.).rgb;NORMAL_MAP_DEPTH=species==0?.155:.25;
		ROUGHNESS=mix(.59,.47,shrine_weather.x);SPECULAR=.285;
		BACKLIGHT=mix(BACKLIGHT,ALBEDO*.16,pack_ice);EMISSION*=1.-pack_ice;ROUGHNESS=mix(ROUGHNESS,.88,pack_ice);
	}else{
		vec3 detail=texture(bark_detail,vec2(UV.x*2.4,UV.y*.74)).rgb;
		vec2 bark_uv=vec2(UV.x*2.75,UV.y*.68);
		vec3 scan=texture(bark_colour,bark_uv).rgb;
		float grain=dot(scan,vec3(.25,.62,.13));
		float grooves=.73+.92*sqrt(max(grain,.005))+.21*detail.r;
		float lenticel=smoothstep(.91,.985,sin(local_p.y*64.+2.2*detail.r+local_p.x*.85))*smoothstep(.52,.71,detail.g);
		float root=(1.-smoothstep(.04,.81,local_p.y))*smoothstep(.20,.72,detail.b);
		vec3 c=species==0?vec3(.231,.143,.12):(species==1?vec3(.145,.092,.061):vec3(.186,.139,.091));
		ALBEDO=mix(c*grooves*(.94+.27*COLOR.r)+.29*scan+vec3(.066,.045,.043)*lenticel,vec3(.114,.133,.066),root*.62);
		AO=mix(.28,1.,smoothstep(.18,.64,detail.r));AO_LIGHT_AFFECT=.78;
		NORMAL_MAP=vec3(.5+(detail.r-.5)*.33,.5+(detail.g-.5)*.22,1.);
		ROUGHNESS=mix(.88,.67,shrine_weather.x);SPECULAR=.16;
	}
	ALBEDO*=sun_patch;EMISSION*=mix(1.,sun_patch,.69);
}
