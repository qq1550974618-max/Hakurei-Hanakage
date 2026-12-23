shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

// The distant maple leaves have a modeled silhouette. The two pigments share one opaque draw.
#include "res://walk_detail.gdshaderinc"
global uniform vec2 kozue_art;
uniform vec4 sunward : source_color;
uniform vec4 sheltered : source_color;
global uniform vec4 shrine_weather;
global uniform float foliage_wind;
#include "res://canopy_light.gdshaderinc"
uniform vec4 wake_0=vec4(0.0);
uniform vec4 wake_1=vec4(0.0);
uniform vec4 wake_2=vec4(0.0);
uniform vec4 wake_3=vec4(0.0);
uniform float wind_pressure=0.0;
uniform vec3 flight_direction=vec3(0.0,0.0,-1.0);
varying float wood_edge;
varying float leaf_tone;
varying float bend_light;
varying float snow_up;

vec3 crown_gust(vec3 position,vec4 wake,float pressure) {
	vec3 diff=position-wake.xyz;
	float radius=(2.0+wake.w*1.6)*pressure;
	float hit=(1.0-smoothstep(.1,radius,length(diff.xz)))*(1.0-smoothstep(.35,4.1*pressure,abs(diff.y)))*wake.w*pressure;
	vec2 axis=normalize(diff.xz+flight_direction.xz*.54+vec2(.001));
	return vec3(axis.x,-.32,axis.y)*hit;
}

#include "res://plant_snow.gdshaderinc"
void vertex() {
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wood_edge=smoothstep(85.,92.,wp.z)*(1.-smoothstep(103.,116.,wp.z))*(1.-smoothstep(14.,22.,abs(wp.x+6.4)));
	vec3 leaf_axis,depth_terms;
	canopy_frame(VERTEX,MODEL_NORMAL_MATRIX,mat3(VIEW_MATRIX),.12,leaf_axis,depth_terms);
	outward_vs=leaf_axis;crown_depth=depth_terms;
	float anchor=clamp((VERTEX.y-1.5)*.135,0.0,1.0);
	float breeze=sin(wp.x*.68+wp.z*.31+TIME*1.42)+.37*sin(wp.x*2.31-wp.z+TIME*2.76);
	vec3 kick=vec3(0.0);
	if (wake_0.w+wake_1.w+wake_2.w+wake_3.w>.0001) {
		float pressure=mix(1.0,2.45,wind_pressure);
		kick=crown_gust(wp,wake_0,pressure)+.60*crown_gust(wp,wake_1,pressure)+.36*crown_gust(wp,wake_2,pressure)+.20*crown_gust(wp,wake_3,pressure);
	}
	VERTEX+=inverse(mat3(MODEL_MATRIX))*(anchor*(vec3(.025,.004,.013)*breeze*foliage_wind*(1.-smoothstep(16.,52.,distance(wp,detail_origin(CAMERA_POSITION_WORLD))))+.37*kick));
	leaf_tone=.5+.5*sin(.43*wp.x+.68*wp.z+.31*wp.y);
	bend_light=min(1.0,length(kick))*anchor;
	snow_up=branch_load(wp,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
}

void fragment() {
	vec3 col=mix(sunward.rgb,sheltered.rgb,COLOR.r)*(1.0-.18*shrine_weather.x);
	// Solid modeled leaf edges carry no alpha texture. Dampen pigment differences at distance.
	float far_mix=smoothstep(18.,90.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
	col=mix(col,(sunward.rgb+sheltered.rgb)*.5*(1.-.18*shrine_weather.x),.16*far_mix);
	col*=volume_tint(crown_depth,false);
	NORMAL=normalize(mix(NORMAL,normalize(outward_vs),.51));
	AO=volume_ao(crown_depth,false);AO_LIGHT_AFFECT=.54;
	// Copper maples above the south abutment sit within the deep green canopy.
	vec3 dusk=col*vec3(.87,1.07,1.05);
	dusk+=vec3(.012,.024,.022)*(1.-crown_depth.x);
	col=mix(col,dusk,wood_edge*(1.-shrine_weather.w));
	ALBEDO=col*(1.0+.08*bend_light);
	ROUGHNESS=mix(.56,.44,shrine_weather.x);
	SPECULAR=.29;
	BACKLIGHT=col*vec3(.85,.72,.47)*(.43+.52*crown_depth.x);
	if(kozue_art.y>.5){
		vec3 sky_normal=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		NORMAL=normalize(NORMAL+.21*sky_normal+.16*normalize(outward_vs));
		float sky_fill=(.11+.075*crown_depth.y+.025*leaf_tone)*(1.-shrine_weather.w)*(1.-.61*shrine_weather.x);
		EMISSION=col*vec3(1.,.875,.71)*sky_fill*(1.-snow_up);
		BACKLIGHT+=col*vec3(.38,.25,.14)*(.57+.34*crown_depth.z);
		AO=mix(AO,1.,.18);
	}
	if(snow_up>.001){
		ALBEDO=branch_snow(ALBEDO,snow_up);
		BACKLIGHT=mix(BACKLIGHT,ALBEDO*vec3(.16,.20,.23),snow_up);
		ROUGHNESS=mix(ROUGHNESS,.89,snow_up);
		SPECULAR=mix(SPECULAR,.115,snow_up);
		
	}
}
