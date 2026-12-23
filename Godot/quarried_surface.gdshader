shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 shrine_weather;
uniform int finish=0;
uniform vec4 tint:source_color=vec4(1.);
uniform sampler2D mineral:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D quarry_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D curvature:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D grain:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 point;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){point=VERTEX;world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
#include "res://surface_relief.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
#include "res://water_light.gdshaderinc"
void fragment(){
	vec3 n=normalize(world_n);
	vec2 stone_uv=world_p.xz*.64+world_p.y*vec2(.39,.48);
	if(finish<=2){
		vec3 geometric=normalize(cross(dFdx(world_p),dFdy(world_p)));
		vec3 axis=pow(abs(geometric)+vec3(.001),vec3(4.));axis/=dot(axis,vec3(1.));
		vec2 shifted=parallax_chart(curvature,UV,surface_ray(UV,VERTEX,VIEW,NORMAL)*.009,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)),0);
		vec3 ink=texture(mineral,world_p.yz*.73).rgb*axis.x+texture(mineral,world_p.xz*.73).rgb*axis.y+texture(mineral,world_p.xy*.73).rgb*axis.z;
		float luma=dot(ink,vec3(.22,.64,.14));float flecks=dot(texture(mineral,stone_uv*3.1).rgb,vec3(.21,.70,.09));
		float mineral_band=clamp(.69+.84*sqrt(max(.001,luma))+.37*(flecks-.22),.54,1.32);
		float windward=.5+.5*sin(world_p.x*1.72+.89*sin(world_p.z*3.1)+world_p.z*1.37);
		float ridge=finish==0?texture(curvature,shifted).r:.53;
		float moss=smoothstep(.35,.85,n.y)*smoothstep(.35,.86,windward+(ridge-.50)*.32);
		vec3 stone=mix(vec3(.162,.143,.132),vec3(.372,.360,.320),mineral_band*.65+(ridge-.5)*.21);
		ALBEDO=mix((.69*stone+.31*ink)*mineral_band,vec3(.105,.141,.058)*(.80+.73*flecks),moss*(finish==0?.73:.12));
		ALBEDO=mix(ALBEDO,vec3(.72,.78,.80),shrine_weather.y*smoothstep(.36,.93,n.y));
		if(finish==0){NORMAL_MAP=texture(quarry_normal,shifted).rgb;NORMAL_MAP_DEPTH=.89;}else{
			NORMAL_MAP=texture(grain,stone_uv*2.4).rgb;NORMAL_MAP.xy=.5+(NORMAL_MAP.xy-.5)*.22;NORMAL_MAP.z=1.;NORMAL_MAP_DEPTH=.37;
		}
		float wet=shrine_weather.x*(1.-shrine_weather.y);
		ALBEDO*=1.-wet*mix(.28,.38,clamp(1.-ridge,0.,1.));
		float border=max(smoothstep(19.5,23.8,world_p.z),1.-smoothstep(-2.75,-1.8,world_p.y));
		float shoulder=(1.-smoothstep(14.,18.,abs(world_p.x)))*(1.-smoothstep(40.,44.,world_p.z))*smoothstep(10.,16.,world_p.z);
		float outside_gi=border*shoulder;
		// Reconstruct the small skylight contribution lost on the interior side of the probe.
		float damp_sky=wet*shoulder*(1.-.88*border)*(1.-shrine_weather.w);
		IRRADIANCE=vec4(vec3(.80,.83,.84),.92*damp_sky*smoothstep(.12,.75,n.y));
		ALBEDO*=mix(vec3(1.),vec3(.76,.72,.66),outside_gi*wet*smoothstep(.25,.85,n.y));
		float cover=moss*(finish==0?1.:.16);
		float relief=clamp(ridge,0.,1.);
		ROUGHNESS=mix(.81,mix(.515-.15*relief,.696-.11*relief,cover),wet);
		SPECULAR=mix(.23,mix(.287,.243,cover),wet);
	}else{
		vec2 fibre=point.xy*.88+point.z*vec2(.11,.86);
		vec3 detail=texture(grain,fibre).rgb;
		float bands=.90+.19*detail.r+.055*sin(point.y*86.+point.x*16.+detail.g*7.);
		ALBEDO=tint.rgb*bands;
		ROUGHNESS=finish==4?.48:mix(.80,.66,shrine_weather.x);
		METALLIC=finish==4?.52:0.;SPECULAR=finish==4?.40:.22;
		if(finish==5){ALBEDO*=.64;ROUGHNESS=.47;}
	}	
	vec2 detail_uv=finish<=2?stone_uv*8.:point.xy*7.1+point.z*vec2(.7,6.);
	vec4 micro=surface_grain(detail_uv,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
	if(finish<=2){NORMAL_MAP.xy+=(micro.rg-.5)*.47;}
	else if(finish==3){NORMAL_MAP=vec3(mix(vec2(.5),micro.rg,.5),1.);}
	ROUGHNESS=clamp(ROUGHNESS+.17*(micro.b-.5)*(finish<=2?1.-.95*shrine_weather.x*(1.-shrine_weather.y):1.),.16,.94);
	if((finish==2 || finish==5) && world_p.y<.889)
		ALBEDO+=vec3(.034,.046,.038)*net_light(world_p,TIME,shrine_weather)*smoothstep(0.,.075,.889-world_p.y);
	ALBEDO*=cinema_cloud(world_p,TIME);

}
