shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx,alpha_to_coverage;
#include "res://walk_detail.gdshaderinc"
uniform sampler2D back_slices:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D middle_slices:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D front_slices:source_color,filter_linear_mipmap,repeat_disable;
uniform vec3 centre;
uniform vec2 radius_height;
global uniform vec4 shrine_weather;
#include "res://canopy_light.gdshaderinc"
varying vec2 uv_first;
varying vec2 uv_high_left;
varying vec2 uv_high_right;
varying float elevation_mix;
varying vec2 uv_second;
varying flat float blend_views;
varying flat float slab;
varying float sun_snow;

vec2 atlas_uv(float az_bin,float level,vec3 location){
	float a=az_bin*PI*.25, elev=level*.68;
	vec3 across=vec3(cos(a),0.,-sin(a));
	vec3 up=vec3(-sin(a)*sin(elev),cos(elev),-cos(a)*sin(elev));
	float vertical_extent=radius_height.y*cos(elev)+radius_height.x*sin(elev);
	vec2 chart=vec2(dot(across,location)/radius_height.x,-dot(up,location)/vertical_extent)*.5+.5;
	float tile=mod(az_bin,8.)+level*8.;
	return (vec2(mod(tile,4.),floor(tile*.25))+clamp(chart,vec2(.0015),vec2(.9985)))*.25;
}
void vertex(){
	slab=UV2.x;
	vec3 eye=normalize(inverse(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(centre,1.)).xyz));
	float a=atan(eye.x,eye.z);
	float elev=clamp(asin(clamp(eye.y,-1.,1.)),-.28,1.28);
	vec3 right=vec3(cos(a),0.,-sin(a));
	vec3 up=vec3(-sin(a)*sin(elev),cos(elev),-cos(a)*sin(elev));
	vec3 forward=vec3(sin(a)*cos(elev),sin(elev),cos(a)*cos(elev));
	float hh=radius_height.y*cos(elev)+radius_height.x*abs(sin(elev));
	float dd=radius_height.x*cos(elev)+radius_height.y*abs(sin(elev));
	vec3 shell=right*((UV.x*2.-1.)*radius_height.x)+up*((1.-UV.y*2.)*hh)
		+forward*((slab-1.)*dd*(2./3.));
	VERTEX=centre+shell;
	vec3 radial=normalize(MODEL_NORMAL_MATRIX*normalize(shell/vec3(radius_height.x,radius_height.y,radius_height.x)+vec3(0.,.25,.001)));
	outward_vs=mat3(VIEW_MATRIX)*radial;
	crown_depth=vec3(.5+.5*dot(radial,garden_sun),.65+.34*abs(slab-1.),.5+.5*radial.y);
	float bin=a*4./PI;
	float lod_elev=0.;
	elevation_mix=smoothstep(.235,.445,elev);
	uv_high_left=atlas_uv(floor(bin),1.,shell);
	uv_high_right=atlas_uv(floor(bin)+1.,1.,shell);
	uv_first=atlas_uv(floor(bin),lod_elev,shell);
	uv_second=atlas_uv(floor(bin)+1.,lod_elev,shell);
	blend_views=smoothstep(.18,.82,fract(bin));
	NORMAL=normalize(vec3(shell.x/radius_height.x,.64+.35*shell.y/radius_height.y,shell.z/radius_height.x)+vec3(.0001));
	sun_snow=.71+.29*smoothstep(.19,.84,(MODEL_NORMAL_MATRIX*NORMAL).y*.65+.39);
}
vec4 dye(vec2 uv, float bias){
	if(slab<.5)return texture(back_slices,uv,bias);
	if(slab<1.5)return texture(middle_slices,uv,bias);
	return texture(front_slices,uv,bias);
}
void fragment(){
	vec4 first=vec4(0.),second=vec4(0.);
	if(elevation_mix<.9999){
		first=dye(uv_first,0.);
		second=dye(uv_second,0.);
	}
	first.rgb*=first.a;
	second.rgb*=second.a;
	if(elevation_mix>.0001){
		vec4 left=dye(uv_high_left,0.),right=dye(uv_high_right,0.);
		first=mix(first,vec4(left.rgb*left.a,left.a),elevation_mix);
		second=mix(second,vec4(right.rgb*right.a,right.a),elevation_mix);
	}
	float area=mix(first.a,second.a,blend_views);
	vec3 pigment=mix(first.rgb,second.rgb,blend_views)/max(.001,area);
	float far_mix=smoothstep(18.,90.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
	ALPHA=area;ALPHA_SCISSOR_THRESHOLD=.34-.056*far_mix;
	ALPHA_ANTIALIASING_EDGE=.205-.074*far_mix;
	ALPHA_TEXTURE_COORDINATE=mix(uv_first,uv_high_left,elevation_mix)*vec2(textureSize(front_slices,0));
	NORMAL=normalize(mix(NORMAL,normalize(outward_vs),.52));
	AO=volume_ao(crown_depth,false);AO_LIGHT_AFFECT=.52;
	pigment*=volume_tint(crown_depth,false);
	pigment=mix(vec3(dot(pigment,vec3(.21,.72,.07))),pigment,.90);
	ALBEDO=mix(pigment*(1.-.18*shrine_weather.x),vec3(.72,.81,.85),sun_snow*shrine_weather.y*.85);
	ROUGHNESS=.61;SPECULAR=.27;
	BACKLIGHT=pigment*(1.-.78*shrine_weather.y)*vec3(.46,.57,.32);
}
