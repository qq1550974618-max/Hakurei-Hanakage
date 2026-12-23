shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

// Medium and distant tree crowns share pigments with the close trees. Their cards
// have no cloth, meadow contact or blossom layers and need only the leaf atlas.
#include "res://walk_detail.gdshaderinc"
uniform sampler2D ink : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool sliced_crown=false;
global uniform vec4 shrine_weather;
global uniform float foliage_wind;
#include "res://canopy_light.gdshaderinc"
varying float cover;
varying float leaf_tone;
varying float snow_up;

#include "res://plant_snow.gdshaderinc"
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 leaf_axis,depth_terms;
	canopy_frame(VERTEX,MODEL_NORMAL_MATRIX,mat3(VIEW_MATRIX),.12,leaf_axis,depth_terms);
	outward_vs=leaf_axis;crown_depth=depth_terms;
	float height=smoothstep(1.,8.,VERTEX.y);
	float phase=dot(world.xz,vec2(.68,.31))+TIME*1.42;
	float breeze=sin(phase)+.37*sin(dot(world.xz,vec2(2.31,-1.))+TIME*2.76);
	VERTEX+=vec3(.024,.004,.013)*height*breeze*foliage_wind*(1.-smoothstep(16.,52.,distance(world,detail_origin(CAMERA_POSITION_WORLD))));
	cover=1.;
	if(sliced_crown){
		vec3 view=normalize(CAMERA_POSITION_WORLD-world);
		cover=smoothstep(.09,.47,abs(dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),view)));
		NORMAL=normalize(vec3(VERTEX.x*.88,.82+VERTEX.y*.09,VERTEX.z*.88));
	}
	leaf_tone=.5+.5*sin(dot(world,vec3(.43,.31,.68)));
	snow_up=branch_load(world,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
}
void fragment(){
	vec4 pigment=texture(ink,UV);
	ALPHA=pigment.a*cover;
	float far_mix=smoothstep(18.,90.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
	ALPHA_SCISSOR_THRESHOLD=(sliced_crown?.37:.42)-far_mix*.064;
	ALPHA_ANTIALIASING_EDGE=(sliced_crown?.19:.30)-far_mix*.092;
	ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(ink,0));
	vec3 col=pigment.rgb*(1.-shrine_weather.x*.18);
	col=mix(vec3(dot(col,vec3(.21,.72,.07))),col,.87)*mix(vec3(.71,.86,.84),vec3(1.11,1.09,.88),leaf_tone);
	NORMAL=normalize(mix(sliced_crown?normalize(mix(VIEW,NORMAL,.54)):NORMAL,normalize(outward_vs),.49));
	if(sliced_crown)col*=vec3(.69,.87,.94);
	col*=volume_tint(crown_depth,false);
	AO=volume_ao(crown_depth,false);AO_LIGHT_AFFECT=.57;
	ALBEDO=col;
	ROUGHNESS=mix(.58,.44,shrine_weather.x);
	SPECULAR=.29;
	BACKLIGHT=col*vec3(.74,.89,.48)*(.43+.55*crown_depth.x)*cover;
	if(snow_up>.001){
		ALBEDO=branch_snow(ALBEDO,snow_up);
		BACKLIGHT=mix(BACKLIGHT,ALBEDO*vec3(.16,.20,.23),snow_up);
		ROUGHNESS=mix(ROUGHNESS,.89,snow_up);
		SPECULAR=mix(SPECULAR,.115,snow_up);
		
	}
}
