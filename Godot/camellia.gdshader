shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://cinema_cloud.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform float foliage_wind;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.xz+=foliage_wind*vec2(.012,.008)*sin(world.x*2.1+world.z*.74+TIME*1.85)*smoothstep(.07,.64,VERTEX.y);
}
void fragment(){
	vec3 col=COLOR.rgb*cinema_cloud(world,TIME);
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	ALBEDO=mix(col*(1.-.19*shrine_weather.x),vec3(.7,.75,.80),shrine_weather.y*(.65+.26*smoothstep(.48,.78,COLOR.g*2.7)));
	BACKLIGHT=col*(1.-.82*shrine_weather.y)*vec3(.32,.40,.19);ROUGHNESS=mix(.66,.31,shrine_weather.x);SPECULAR=.27;
	// Water beads collect on the waxy upper leaf face. Keep woody stems matte.
	float film=shrine_weather.x*(1.-shrine_weather.y)*smoothstep(.003,.048,COLOR.g-COLOR.r*.81);
	CLEARCOAT=.26*film*(FRONT_FACING?1.:.37);
	CLEARCOAT_ROUGHNESS=.33;
}
