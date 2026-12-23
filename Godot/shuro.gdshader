shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
#include "res://cinema_cloud.gdshaderinc"
varying vec3 p;
void vertex(){ p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	float rain=shrine_weather.x;
	float fibres=sin(51.*UV.x+1.6*sin(4.*UV.y))*.028+sin(93.*UV.x+6.*UV.y)*.018;
	vec3 stalk=COLOR.rgb*(.94+fibres+.065*sin(3.*p.y+7.*p.z));
	float snow=shrine_weather.y*(.14+.79*smoothstep(-.12,.74,(mat3(INV_VIEW_MATRIX)*NORMAL).y));
	ALBEDO=mix(stalk*cinema_cloud(p,TIME)*(1.-.21*rain),vec3(.69,.75,.79),snow);
	ROUGHNESS=mix(COLOR.r>.095?.58:.91,.36,rain);
	SPECULAR=.29;
}
