shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
uniform bool botany_visible=false;
render_mode diffuse_burley;
#include "res://meadow_wind.gdshaderinc"
#include "res://creek_bed.gdshaderinc"
#include "res://sakura_litter.gdshaderinc"
global uniform float realistic_mix;
uniform sampler2D cliff_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cliff_detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_detail : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
uniform sampler2D moss : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D sward : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D upland_grain : filter_linear_mipmap_anisotropic,repeat_enable;
#include "res://snow_furrow.gdshaderinc"
#include "res://woodland_margin.gdshaderinc"
varying vec3 world;
varying vec2 imprint;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(shrine_weather.y>.25 && on_snow_track(world)){
        float upward_face=smoothstep(.45,.92,(MODEL_NORMAL_MATRIX*NORMAL).y);
        float offset=snow_profile(snow_section(world))*upward_face*shrine_weather.y;
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,offset,0.);
    }
	imprint=flower_furrow(world).zw;
}
#include "res://surface_relief.gdshaderinc"
uniform sampler2D gravel_base:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D drift_map:filter_linear,repeat_disable;
void fragment(){
	vec3 a=texture(moss,world.xz*.24).rgb;
	vec2 uv=world.xz*.28+world.y*vec2(.12,.24);
	vec3 b=texture(rock,uv).rgb;
	float grain=clamp(dot(mix(a,b,UV.y),vec3(.27,.60,.13))-.19,-.16,.30);
	float swath=(.5+.5*sin(world.x*.73+world.z*.39+sin(world.z*.86)))*(.5+.5*sin(world.z*.93-world.x*.27));
	float brush=texture(sward,world.xz*.36+vec2(sin(world.z*.21),cos(world.x*.16))*.07).r;
	vec3 col=COLOR.rgb*(.59+.59*brush+.57*grain+.071*swath);
	vec4 relief_data=texture(upland_grain,world.xz*.39+vec2(.14,-.26)*sin(world.z*.093+world.x*.071));
	vec3 land_normal=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float trail=smoothstep(.08,.87,UV.x+(relief_data.b-.50)*.39);
	float extension=max(smoothstep(55.,79.,-world.x),smoothstep(163.,184.,-world.z))*(1.-smoothstep(6.,18.,world.x));
	col=mix(col,vec3(.102,.158,.067)*(.74+.50*brush+.37*grain),extension*(1.-trail)*(1.-smoothstep(.32,.62,UV.y))*.68);
	float deck_dist=length(max(vec2(abs(world.x-3.318)-2.22,abs(world.z+154.85)-4.10),vec2(0.)));
	col=mix(col,mix(vec3(.123,.146,.094),vec3(.186,.168,.137),brush),.72*(1.-smoothstep(3.5,6.,deck_dist)));
	float moss_cover=smoothstep(.36,.72,relief_data.b+.12*(brush-.5))*(1.-trail);
	vec3 topsoil=mix(vec3(.245,.166,.101),vec3(.409,.312,.196),.57*brush+.43*relief_data.a);
	col=mix(col,topsoil,trail*.70);
	col=mix(col,col*vec3(.66,.91,.72)+vec3(.012,.023,.009),moss_cover*.75);
	float north=-world.z;
	float coast=smoothstep(145.,177.,-world.z);
	float stratum=.5+.5*sin(world.y*2.4+sin(world.x*.46+world.z*.38)*1.9+brush*6.1);
	float stone=coast*clamp(UV.y+.40*(1.-smoothstep(-10.7,-6.4,world.y)),0.,1.);
	col=mix(col,mix(vec3(.139,.161,.143),vec3(.258,.267,.218),.18*stratum+.82*brush)*(.80+.95*b),stone*.33);
	// Exposures break into individual outcrops; the bedding only modulates their internal grain.
	float cliff=coast*smoothstep(.10,.50,1.-land_normal.y);
	float ledges=smoothstep(.32,.72,brush*.55+relief_data.a*.28+b.r*.26);
	vec3 shale=mix(vec3(.14,.17,.18),vec3(.28,.255,.205),smoothstep(.30,.70,.47*brush+.36*relief_data.b+.17*stratum));
	col=mix(col,shale*(.82+.39*brush),cliff*(.21+.68*ledges));
	float wash=coast*(1.-smoothstep(.14,1.10,abs(world.y+11.5)));
	col*=mix(vec3(1.),vec3(.48,.56,.59),wash);
	float bank=coast*(1.-smoothstep(-11.45,-10.46,world.y));
	float level=smoothstep(.85,.986,land_normal.y);
	float depression=(1.-smoothstep(.38,.53,relief_data.b))*(.57+.43*relief_data.a);
	float waterfilm=level*max(bank*.84,shrine_weather.x*depression*(.13+.87*trail));
	col*=mix(vec3(1.),vec3(.57,.65,.64),clamp(.28*shrine_weather.x+waterfilm*.53,0.,1.));
	float rear_hill=smoothstep(39.,46.,north)*(1.-smoothstep(76.,90.,north));
	float north_slope=smoothstep(70.,76.,north)*(1.-smoothstep(98.,114.,north))*(1.-smoothstep(16.,44.,abs(world.x)));
	float close_grain=north_slope*(1.-smoothstep(17.,45.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD))));
	float surface_weight=max(rear_hill,close_grain);
    vec4 rear_grain=vec4(.5);
    if(surface_weight>.001){
        rear_grain=surface_grain(world.xz*6.5,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
		if(close_grain>.001){
			vec4 tufts=texture(surface_micro,world.xz*1.68+vec2(.68,.41)*world.y);
			rear_grain=mix(rear_grain,tufts,.64*close_grain);
			col*=1.+.19*(tufts.b-.5)*close_grain;
		}
        vec3 gravel_rgb=texture(gravel_base,world.xz*.93).rgb;
        vec3 forest_soil=texture(loam_base,world.xz*.54).rgb;
        vec3 bed=mix(forest_soil*vec3(.66,.81,.61),gravel_rgb*vec3(.78,.79,.74),.18+.65*trail);
        col=mix(col,bed,rear_hill*mix(.58,.72,trail));
    }
    if(realistic_mix>.5){
		vec3 weight=pow(abs(land_normal),vec3(3.));weight/=max(dot(weight,vec3(1.)),.001);
		vec3 cliff_ink=texture(cliff_base,world.yz*.36).rgb*weight.x+texture(cliff_base,world.xz*.34).rgb*weight.y+texture(cliff_base,world.xy*.36).rgb*weight.z;
		vec3 loam_ink=texture(loam_base,world.xz*.46).rgb;
		vec3 cliff_n=texture(cliff_detail,uv*.91).rgb;
		vec3 loam_n=texture(loam_detail,world.xz*.46).rgb;
		float rock_face=smoothstep(.21,.79,UV.y+.44*cliff+.72*(cliff_n.b-loam_n.b));
		vec3 tint=mix(loam_ink*vec3(.80,.98,.77),cliff_ink*vec3(.92,.93,.94),rock_face);
		col=mix(col,tint,(.28+.29*max(trail,rock_face))*(1.-.85*rear_hill));
		relief_data.rg=mix(loam_n.rg,cliff_n.rg,rock_face);
	}
	float meadow=smoothstep(74.8,84.,north+4.4*(brush-.50))*(1.-smoothstep(228.,248.,north))*(1.-smoothstep(96.,129.,world.x))*(1.-trail)*(1.-smoothstep(.26,.69,UV.y));
	float mottling=.56*relief_data.a+.44*texture(sward,world.xz*.087).g;
	vec3 turf=mix(vec3(.068,.150,.052),vec3(.185,.307,.088),clamp(.55*brush+.27*mottling+.18*relief_data.a,0.,1.));
	vec2 plot=vec2(world.x,north);
	vec2 grain_shift=vec2(mottling-.5,relief_data.b-.5)*.37;
	vec2 atlas_uv=((plot+grain_shift-vec2(-240.,72.))/vec2(384.,192.)*vec2(511.,255.)+.5)/vec2(512.,256.);
	vec3 drift=texture(drift_map,atlas_uv).rgb;
	turf=mix(turf*vec3(.89,1.07,.84),turf*mix(vec3(.56,.75,.62),vec3(.64,.75,.56),drift.g),drift.r*drift.b);
	if(botany_visible && meadow>.001){
        float fine=texture(sward,world.xz*1.07+grain_shift*.46).g;
        float veins=texture(loam_detail,world.xz*.86+vec2(.42,-.31)*grain_shift).b;
        vec3 fern=mix(vec3(.034,.091,.035),vec3(.122,.199,.054),clamp(brush*.51+mottling*.28+fine*.25,0.,1.));
        vec3 carpet=fern*(.76+.33*fine+.27*veins)*mix(1.,.74,drift.r*drift.b);
        turf=mix(turf,carpet,.71*(1.-smoothstep(.001,.14,trail)));
    }
    col=mix(col,turf*(.94+.17*swath),.90*meadow);
	float landing=1.-smoothstep(7.6,12.,length(world.xz-vec2(3.318,-156.3)));
    float track=1.-smoothstep(.94,3.55,abs(world.x-3.318+.55*sin(world.z*.78)));
    float windrows=smoothstep(.32,.74,.56*brush+.44*relief_data.b);
    vec3 scree=mix(vec3(.19,.137,.086),vec3(.33,.273,.187),brush)*(.69+.48*relief_data.a);
    vec3 thatch=mix(vec3(.093,.117,.049),vec3(.23,.215,.103),windrows);
    col=mix(col,mix(thatch,scree,.34+.66*max(track,windrows)),landing*(1.-cliff)*.91);
    col=forest_margin(world.xz,col,hill_join(world.xz));
    float cloud_shade=mix(hill_cloud(world.xz,TIME),cinema_cloud(world,TIME),hill_join(world.xz));
	col*=hill_tint(cloud_shade)*cloud_shade*(1.-.32*imprint.x+.095*imprint.y);
	vec4 petals=litter_at(world,CAMERA_POSITION_WORLD,shrine_weather.x,true);
	col=mix(col,petals.rgb,petals.a*smoothstep(.61,.89,land_normal.y));
	float mountain_face=smoothstep(.10,.51,1.-land_normal.y)*(1.-trail)*(1.-.82*meadow);
	vec2 erosion_uv=world.xz*.23+vec2(world.y*.39,-world.y*.13);
	vec4 erosion=texture(cliff_detail,erosion_uv);
	float ravine=smoothstep(.32,.72,erosion.b*.66+.34*relief_data.b);
	col=mix(col,col*vec3(.75,.82,.87)+vec3(.030,.029,.024)*ravine,mountain_face*(.34+.40*(1.-ravine)));
	float coast_joint=coast*smoothstep(.12,.52,1.-land_normal.y);
	float seam=smoothstep(.30,.77,relief_data.b*.73+brush*.34);
	col=mix(col,col*mix(vec3(.68,.82,.80),vec3(1.07,.99,.88),seam),.63*coast_joint);
	ALBEDO=mix(col,vec3(.72,.79,.80),shrine_weather.y*(.90-.25*UV.y));
	vec2 micro=(relief_data.rg*2.-1.)*(.54+.31*stone)*(1.-waterfilm*.80);
	micro+=(rear_grain.rg-.5)*surface_weight*(.91+.57*close_grain);
    NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(land_normal+vec3(micro.x,0.,micro.y)));
    float path_x=-7.5+5.2*sin((north-69.)*.074)+2.6*sin((north-76.)*.157)+.122*(north-76.);
	float cross_path=world.x-path_x;
	float worn=1.-smoothstep(.09,.38,abs(abs(cross_path+.075*sin(north*.72))-.45));
	float tread=trail*smoothstep(76.,81.,north)*(1.-smoothstep(150.,158.,north));
	vec4 grit=texture(upland_grain,world.xz*1.37);
	ALBEDO*=1.-tread*(.14*worn-.15*(grit.a-.5));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grit.r-.5,0.,grit.g-.5)*(.47*tread+.32*landing));
	float dry=mix(.88,.71,trail*(.45+.55*brush));
	ROUGHNESS=mix(dry,mix(.48,.145,waterfilm),max(waterfilm,shrine_weather.x*.42));
	SPECULAR=mix(.16,.44,waterfilm);AO=1.-.11*moss_cover*(1.-relief_data.a);float crowns=smoothstep(.24,.77,.66*rear_grain.b+.34*relief_data.b);
    crowns=mix(crowns,smoothstep(.26,.71,rear_grain.b*.57+grit.b*.27+relief_data.b*.16),close_grain);
    AO=mix(AO,.52+.48*crowns,surface_weight);
    AO_LIGHT_AFFECT=mix(.28,.62,surface_weight);
    ROUGHNESS=mix(ROUGHNESS,mix(.92,.51,crowns),rear_hill*(1.-shrine_weather.x));
	float d=creek_distance(world.xz);
	if(d<12.8){
		float rough=ROUGHNESS,spec=SPECULAR,cavity=AO;
		creek_finish(world.xz,world.y,d,normalize(CAMERA_POSITION_WORLD-world),shrine_weather.x,col,micro,rough,cavity,spec);
		ALBEDO=mix(col,vec3(.73,.79,.82),shrine_weather.y*.82);
		NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(land_normal+vec3(micro.x,0.,micro.y)));
		ROUGHNESS=rough;SPECULAR=spec;AO=cavity;
	}
	if(hk_art.w>.5 && world.z< -136.){
		// Cliff faces are nearly vertical here. Blend oriented stone strata across both axes.
		float outcrop=(1.-smoothstep(.42,.817,land_normal.y))*smoothstep(136.,159.,-world.z);
		vec2 rock_uv_x=world.zy*vec2(.174,.293);
		vec2 rock_uv_z=world.xy*vec2(.174,.293);
		float wx=smoothstep(.17,.72,abs(land_normal.x));
		vec4 cleft=mix(texture(cliff_detail,rock_uv_z),texture(cliff_detail,rock_uv_x),wx);
		vec3 ledge=mix(texture(cliff_base,rock_uv_z).rgb,texture(cliff_base,rock_uv_x).rgb,wx);
		float salt=(1.-smoothstep(-11.42,-9.44,world.y+.44*cleft.z));
		float face=outcrop*(1.-shrine_weather.y*.52);
		ALBEDO=mix(ALBEDO,ledge*mix(vec3(.97,.955,.858),vec3(.34,.401,.368),salt)*mix(.64,1.17,cleft.b),.56*face);
		vec3 nudge=mat3(VIEW_MATRIX)*vec3(cleft.x-.5,cleft.y-.5,.34*(cleft.x-.5));
		NORMAL=normalize(NORMAL+.47*nudge*face);
		ROUGHNESS=mix(ROUGHNESS,.79-.42*salt,.68*face);
	}
	if(abs(world.x+158.)<32. && abs(north-230.)<10.){
		// Garden lane and the adjoining tea clearing share the hillside's soil maps.
		// World projection keeps the pores stationary on a low fly-by.
		float a=world.x+158., b=north-230.;
		float dy=abs(b-1.67*sin(a*.163));
		float path=min(dy/1.31,min(length(vec2(a,b-3.75))/2.16,length(vec2(a,b-clamp(b,0.,3.6)))/1.14));
		vec2 plot=world.xz+vec2(.11,-.16)*world.y;
		mat2 turn=mat2(vec2(.8,.6),vec2(-.6,.8));
		vec2 earth_uv=plot*.97+vec2(.08,.06)*sin(plot.yx*1.16);
		vec2 pore_uv=turn*plot*2.07;
		vec3 soil=texture(loam_base,earth_uv).rgb;
		vec3 profile=texture(loam_detail,earth_uv).rgb-.5;
		vec4 pore=texture(surface_micro,pore_uv)-.5;
		float wear=path+.36*(brush-.5)+.26*profile.b+.19*(grit.a-.5);
		float imprint_path=(1.-smoothstep(.56,1.15,wear))*(1.-smoothstep(24.,30.6,abs(a)));
		float lane=imprint_path*(1.-shrine_weather.y);
		float grain_near=1.-smoothstep(6.,23.,length(VERTEX));
		float rain=shrine_weather.x;
		float hollows=clamp(.46+profile.b*1.52+.93*pore.b+.32*(grit.b-.5),0.,1.);
		// Suppress the baked leaf colours in this scan. Keep only the dry earth values.
		float value=clamp(dot(soil,vec3(.31,.56,.13))-.247,-.145,.185);
		float pressure=1.-smoothstep(.13,.96,wear+.35*(relief_data.b-.5));
		vec3 earth_tint=topsoil*mix(vec3(.646,.696,.635),vec3(.83,.845,.767),pressure);
		earth_tint*=1.+(1.51-.44*pressure)*value+.22*(relief_data.b-.5);
		earth_tint*=hill_tint(cloud_shade)*cloud_shade*(1.-.32*imprint.x+.095*imprint.y);
		earth_tint*= (.94+.135*hollows+.18*(grit.b-.5)+(.41*pore.b+.26*pore.a)*grain_near)*(1.-.28*rain);
		float border=(1.-smoothstep(3.2,8.8,abs(b)))*(1.-smoothstep(23.,31.,abs(a)))*(1.-shrine_weather.y);
		float verge=border*(1.-lane);
		ALBEDO*=1.+verge*(.76*value+.29*pore.b*grain_near+.20*profile.b);
		ALBEDO=mix(ALBEDO,earth_tint,lane*.95);
		vec2 slope=profile.rg*.72+transpose(turn)*pore.rg*(.58*grain_near)+.27*(grit.rg-.5);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y)*(lane*(1.-.22*pressure)+.46*verge)*(1.-.36*rain));
		AO=mix(AO,.788+.212*hollows,lane+.52*verge);
		AO_LIGHT_AFFECT=mix(AO_LIGHT_AFFECT,.48,lane);
		ROUGHNESS=mix(ROUGHNESS,mix(.955-.102*hollows,.28+.31*hollows,rain),lane);
		SPECULAR=mix(SPECULAR,mix(.135,.36,rain),lane);
	}
	compact_snow(world,shrine_weather.y*smoothstep(.36,.79,land_normal.y),mat3(VIEW_MATRIX),ALBEDO,NORMAL);
}
