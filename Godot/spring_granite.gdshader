shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fine_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bake_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bake_ao : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D moss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float up;
#include "res://cinema_cloud.gdshaderinc"
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	up=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.0,1.0);
}
void fragment(){
	vec2 chart=UV*vec2(3.0,1.8);
	vec3 mineral=texture(granite,chart).rgb;
	vec3 flecks=texture(fine_grain,chart*1.72+vec2(.19,.32)).rgb;
	vec3 lichen=texture(moss,chart*.85).rgb;
	float floor_band=1.0-smoothstep(.16,.30,UV.y);
	float lichen_mask=floor_band*smoothstep(.065,.21,lichen.g)*.53;
	float ao=texture(bake_ao,UV).r;
	float across=abs(fract(UV.x-.59335+.5)-.5);
	float runoff=(1.0-smoothstep(.010,.036,across))*smoothstep(.16,.39,UV.y);
	float damp=max(runoff,smoothstep(.58,.77,UV.y));
	float wet=clamp(damp+.63*shrine_weather.x+.14*floor_band,0.0,1.0);
	vec3 colour=mix(mineral,flecks,.34)*vec3(.74,.76,.735);
	colour=mix(colour,lichen*.67,lichen_mask)*mix(.74,1.03,ao);
	float snow=shrine_weather.y*smoothstep(.32,.86,up)*(1.0-damp)*.92;
	vec2 relief=(texture(bake_normal,UV).rg-.5)*1.6+(texture(rock_normal,chart*1.72).rg-.5)*.44;
	NORMAL_MAP=vec3(clamp(.5+relief,vec2(.015),vec2(.985)),1.0);
	NORMAL_MAP_DEPTH=mix(.98,.54,wet);
	ALBEDO=mix(colour*(1.0-.35*wet)*cinema_cloud(world,TIME),vec3(.73,.80,.83),snow);
	ROUGHNESS=mix(mix(.89,.77,ao),.31,wet);
	SPECULAR=mix(.27,.50,wet);
	CLEARCOAT=.22*wet;CLEARCOAT_ROUGHNESS=.16;AO=mix(.37,1.0,ao);AO_LIGHT_AFFECT=.47;
}