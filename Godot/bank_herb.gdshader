shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
varying float pressed;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec4 wake=flower_furrow(p);pressed=wake.z;
	VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(wake.x*.37,-wake.z*.24,wake.y*.37)*UV.y;
	VERTEX.xz+=foliage_wind*vec2(.043,.024)*sin(TIME*1.45+p.x*.82+p.z*.44)*UV.y*UV.y;
}
void fragment(){
	vec3 c=COLOR.rgb*(1.-.33*pressed)*mix(.28,.73,UV.y);
	ALBEDO=mix(c,vec3(.64,.74,.75),shrine_weather.y*(.60+.31*UV.y));
	AO=mix(.54,1.,UV.y);BACKLIGHT=c*.35;ROUGHNESS=.87;
	BACKLIGHT*=1.-.83*shrine_weather.y;
}
