shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
uniform sampler2D bark_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bake_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_micro : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bake_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D own_grain:source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float up;
varying flat float mirror;
#include "res://cinema_cloud.gdshaderinc"
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	up=(MODEL_NORMAL_MATRIX*NORMAL).y;
	mirror=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.0:0.0;
}
void fragment(){
	if(mirror>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip))discard;
	vec2 chart=UV*vec2(1.0,1.05);
	chart.x+=.095*sin(UV.y*10.0+sin(TAU*UV.x))+.037*sin(UV.y*33.0+TAU*UV.x);
	vec3 scan=texture(bark_photo,chart).rgb;
	scan=mix(scan,texture(own_grain,UV).rgb,.20);
	float occlusion=texture(bake_ao,UV).r;
	vec2 relief=texture(bake_normal,UV).rg*2.0-1.0;
	vec2 micro=texture(bark_micro,chart*vec2(1.72,.81)).rg*2.0-1.0;
	float root=0.0;
	vec3 moss=texture(moss_photo,chart*.84).rgb;
	float mottling=smoothstep(.067,.175,moss.g)*(root*.60+.035);
	vec3 colour=scan*vec3(1.15,1.12,1.10)*mix(.70,1.23,occlusion);
	colour=mix(colour,moss*vec3(.73,.74,.64),mottling);
	float wet=clamp(shrine_weather.x+.23*root,0.0,1.0);
	float snow=shrine_weather.y*smoothstep(.29,.88,up)*(.60+.30*occlusion);
	NORMAL_MAP=vec3(clamp(.5+.5*(relief*.87+micro*.34),vec2(.015),vec2(.985)),1.0);
	NORMAL_MAP_DEPTH=mix(1.0,.53,snow);
	ALBEDO=mix(colour*(1.0-.24*wet)*cinema_cloud(world,TIME),vec3(.68,.76,.82),snow);
	AO=mix(.42,1.0,occlusion);AO_LIGHT_AFFECT=.56;
	ROUGHNESS=mix(mix(.92,.78,occlusion)-.26*wet,.92,snow);
	SPECULAR=.23+.09*wet;
}