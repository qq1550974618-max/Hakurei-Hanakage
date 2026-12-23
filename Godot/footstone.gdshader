shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://cinema_cloud.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D weathering : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 surface;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	surface=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 chart=world.xz*.92+world.y*vec2(.38,-.47);
	vec3 mineral=texture(granite,chart).rgb;
	vec3 finish=texture(weathering,chart*4.8).rgb;
	float fleck=dot(mineral,vec3(.22,.68,.10));
	float value=clamp(.095+.40*fleck+.16*(finish.b-.48),.078,.29);
	vec3 col=value*vec3(1.11,1.02,.91);
	float rim=smoothstep(.59,1.,COLOR.r);
	float cleft=(1.-smoothstep(.29,.73,COLOR.g));
	float patch=smoothstep(.35,.67,.63*fleck+.43*finish.b+.29*COLOR.b);
	float moss=clamp(rim*(.30+.65*patch)+.40*cleft,0.,1.);
	col=mix(col,vec3(.070,.088,.045)*(.75+.65*finish.b),moss*.73);
	col=mix(col,vec3(.094,.073,.050),cleft*.59);
	ALBEDO=mix(col*cinema_cloud(world,TIME)*(1.-.24*shrine_weather.x),vec3(.69,.75,.80),shrine_weather.y*smoothstep(.45,.89,surface.y));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(finish.r-.5,0.,finish.g-.5)*.32);
	EMISSION=ALBEDO*vec3(.073,.059,.044)*(1.-.87*shrine_weather.w);
	ROUGHNESS=mix(.74+.09*moss,.34+.19*moss,shrine_weather.x);
	SPECULAR=.23+.16*shrine_weather.x;AO=1.-.38*cleft-.13*rim;AO_LIGHT_AFFECT=.44;
}

