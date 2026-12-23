shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://cinema_cloud.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D weathering : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D schist:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D cavity:hint_default_white,repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool roadside_inlay=false;
varying vec3 world;
varying vec3 surface;
void vertex(){
	// The gravel skin covers the original inlay. Offset its draw origin as a unit;
	// keep the same mesh, normals and collision. Lowest seating depth is 28.27 mm.
	if(roadside_inlay){
		MODELVIEW_MATRIX[3]+=VIEW_MATRIX*vec4(0.,.041,0.,0.);
	}
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	surface=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	// The old roadside inlay ends at a natural gap before the north sill (68.84..69.04).
	if (roadside_inlay && world.z>68.94){discard;}
	vec2 chart=world.xz*.92+world.y*vec2(.38,-.47);
	vec3 mineral=texture(granite,chart).rgb;
	vec3 finish=texture(weathering,chart*4.8).rgb;
	float fleck=dot(mineral,vec3(.22,.68,.10));
	float rim=smoothstep(.21,.92,surface.y);
	float cleft=1.-smoothstep(-.65,.23,surface.y);
	float patch=smoothstep(.44,.76,texture(weathering,chart*.81).b+.22*finish.g);
	float moss;
	float damp;
	vec3 col;
	if(roadside_inlay){
		float value=clamp(.24+.38*fleck+.125*(finish.b-.48),.22,.44);
		moss=patch*(1.-smoothstep(.3,.86,surface.y));
		col=mix(value*vec3(.85,.95,1.06),vec3(.09,.115,.067),.16*moss);
		col*=1.-.18*cleft;
		IRRADIANCE=vec4(mix(vec3(.55,.63,.71),vec3(.36,.48,.62),shrine_weather.w),.28);
		damp=1.-.28*shrine_weather.x;
	}else{
		float value=clamp(.095+.40*fleck+.16*(finish.b-.48),.078,.29);
		col=value*vec3(1.11,1.02,.91);
		moss=rim*(.065+.64*patch);
		col=mix(col,vec3(.070,.088,.045)*(.75+.65*finish.b),moss*.73);
		col=mix(col,vec3(.094,.073,.050),cleft*.59);
		damp=1.-.24*shrine_weather.x;
	}
	ALBEDO=mix(col*cinema_cloud(world,TIME)*damp,vec3(.69,.75,.80),shrine_weather.y*smoothstep(.45,.89,surface.y));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(finish.r-.5,0.,finish.g-.5)*.32);
	EMISSION=ALBEDO*vec3(.073,.059,.044)*(1.-.87*shrine_weather.w);
	ROUGHNESS=mix(.74+.09*moss,.34+.19*moss,shrine_weather.x);
	SPECULAR=.23+.16*shrine_weather.x;AO=(1.-.24*cleft-.063*rim)*mix(.75,1.,texture(cavity,UV).r);
	NORMAL_MAP=texture(schist,UV).rgb;NORMAL_MAP_DEPTH=.24;AO_LIGHT_AFFECT=.44;
}
