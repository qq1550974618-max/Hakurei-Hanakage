shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D rush_normal : hint_normal, repeat_disable, filter_linear_mipmap;
uniform sampler2D rush_ao : repeat_disable, filter_linear_mipmap;
uniform sampler2D rush_detail : repeat_disable, filter_linear_mipmap;
varying float stem;
varying float push;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	stem=smoothstep(.001,.35,VERTEX.y);
	vec4 wake=flower_furrow(p);
	push=wake.z;
	vec3 sway=foliage_wind*vec3(.031,0.,.018)*sin(TIME*1.45+p.x*.82+p.z*.44)*stem;
	VERTEX+=inverse(mat3(MODEL_MATRIX))*(sway+vec3(wake.x*.30,-wake.z*.21,wake.y*.30))*stem;
}
void fragment(){
	vec3 detail=texture(rush_detail,UV).rgb;
	vec3 c=COLOR.rgb*(.78+.22*stem)*(.92+.13*detail.g+.065*detail.r+.08*detail.b);
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	NORMAL_MAP=texture(rush_normal,UV).rgb;
	NORMAL_MAP_DEPTH=.38;
	ALBEDO=mix(c*(1.-.25*push)*(1.-.16*shrine_weather.x),vec3(.68,.75,.79),shrine_weather.y*(.59+.31*stem));
	AO=mix(.64,1.,stem)*mix(.80,1.,texture(rush_ao,UV).r);
	ROUGHNESS=.85-.18*shrine_weather.x;
	BACKLIGHT=c*.28*(1.-.85*shrine_weather.y);
}
