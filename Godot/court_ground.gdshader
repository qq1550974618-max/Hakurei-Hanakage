shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://surface_relief.gdshaderinc"
#include "res://creek_bed.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
#include "res://wet_stone_rings.gdshaderinc"
#include "res://woodland_margin.gdshaderinc"
#include "res://puddle_filter.gdshaderinc"
#include "res://walk_detail.gdshaderinc"
uniform sampler2D loam_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_ao : hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D loam_emit : hint_default_black,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grove_micro : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sill_clearance : repeat_disable, filter_linear;
uniform mat4 puddle_project;
uniform sampler2D puddle_view : filter_linear,repeat_disable;
uniform float puddle_view_weight=0.;
uniform sampler2D land_cover : filter_linear_mipmap, repeat_disable;
uniform sampler2D brush : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_cover : filter_linear, repeat_disable;
uniform sampler2D bank_coverage : filter_linear,repeat_disable,hint_default_black;
#include "res://bamboo_light.gdshaderinc"
global uniform vec3 garden_sun;
global uniform sampler2D backtrail_sockets;
uniform bool path_surface=false;
// Global so both the road mesh and the adjacent terrain switch on the same frame.
// 0: V23A2. 1: warm umber. 2: pale fine grit.
uniform bool joint_bed=false;
uniform vec4 sand : source_color=vec4(.72,.625,.49,1.);
uniform vec4 packed : source_color=vec4(.64,.52,.393,1.);
uniform vec4 moss : source_color=vec4(.425,.52,.305,1.);
uniform vec4 earth : source_color=vec4(.51,.435,.33,1.);
#include "res://sakura_litter.gdshaderinc"
global uniform float realistic_mix;
uniform sampler2D gravel_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D gravel_detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D soil_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D soil_detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D moss_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
global uniform vec4 omote_art;
uniform sampler2D kg_rake:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D kg_rake_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D kg_rake_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D kg_bed:filter_linear_mipmap,repeat_disable;
uniform bool omote_precinct=false;
uniform sampler2D omote_patch: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D omote_fold: hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D omote_contact: repeat_enable,filter_linear_mipmap_anisotropic;
global uniform float shrine_waterline;
global uniform float river_clip;
#include "res://snow_furrow.gdshaderinc"
varying vec3 world;
varying float up;
varying vec3 terrain_normal;
varying flat float mirrored;
#include "res://haiden_shelter.gdshaderinc"
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(shrine_weather.y>.05 && !joint_bed){
        vec2 site=vec2(world.x,-world.z);
        vec2 roof_pair=textureLod(roof_cover,(site+vec2(54.,84.))/vec2(108.,166.),0.).rg;
        float overhead=dot(roof_pair,vec2(65280.,255.)/65535.)*54.-16.;
        float open_air=smoothstep(-.44,-.025,world.y-overhead);
        float upward_face=smoothstep(.40,.89,(MODEL_NORMAL_MATRIX*NORMAL).y);
        float yard=(1.-smoothstep(15.,23.,abs(site.x)))*smoothstep(-23.,-18.,site.y)*(1.-smoothstep(12.,21.,site.y));
        float front_court=(1.-smoothstep(13.5,18.,abs(site.x)))*smoothstep(-14.5,-11.5,site.y)*(1.-smoothstep(11.5,14.8,site.y));
        float side=smoothstep(2.00,2.14,abs(site.x));
        float wave=.50+.25*sin(site.x*1.73+site.y*.65)+.25*cos(site.y*1.19-site.x*.57);
        float pile=mix(.042+.032*wave,.098+.068*wave,max(yard,front_court));
        pile=mix(pile,.158,max(yard,front_court)*(1.-smoothstep(2.14,2.62,abs(site.x))));
        pile*=mix(1.,side,max(yard,front_court));
        float offset=pile;
        if(on_snow_track(world))offset+=max(-pile*.89,snow_profile(snow_section(world))*1.35);
        if(in_haiden(world))open_air=0.;
        offset*=open_air*upward_face*smoothstep(.05,.90,shrine_weather.y);
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,offset,0.);
    }
	terrain_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	up=clamp(terrain_normal.y,0.,1.);
	mirrored=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment() {
	// The original terrain is continuous below both approach aprons. Where
	// a sill crosses it, render just the terrain through the intersection.
	if(path_surface && !joint_bed && world.z>=41. && world.z<80. && world.x>=-12. && world.x<6.){
		vec2 uv=vec2((world.x+12.)/18.,(80.-world.z)/39.);
		if(textureLod(sill_clearance,uv,0.).r<.56)discard;
	}
	if(world.z< -24. && world.z> -70. && abs(world.x)<16. && texture(backtrail_sockets,(world.xz+vec2(16.,70.))/vec2(32.,46.)).r>.5){discard;}
	if(mirrored>.5 && (world.y<shrine_waterline-mix(.025,.015,river_clip) || !FRONT_FACING || creek_distance(world.xz)<1.85)){discard;}
	vec2 p=vec2(world.x,-world.z);
	vec4 fine=texture(brush,p*.225);
	vec4 broad=texture(brush,mat2(vec2(.80,.60),vec2(-.60,.80))*p*.026+vec2(.37,.19));
	float precinct=(1.-smoothstep(15.,23.,abs(p.x)))*smoothstep(-23.,-18.,p.y)*(1.-smoothstep(12.,21.,p.y));
	float broken_line=(broad.r-.5)*8.+(fine.a-.5)*2.8;
	float steps_margin=smoothstep(3.,24.,world.z+broken_line)*(1.-smoothstep(43.,46.,world.z))*smoothstep(2.2,3.5,abs(p.x));
	float woodland=max(steps_margin,smoothstep(60.,74.,p.y));
	vec2 paint=(p+(broad.ba-.5)*5.2*woodland+(fine.ba-.5)*1.4*woodland)+((broad.ba-.5)*4.6+(fine.ab-.5)*.92)*precinct;
	vec3 zones=texture(land_cover,vec2((paint.x+245.)/490.,(240.-paint.y)/480.)).rgb;
	vec2 roof=texture(roof_cover,(p+vec2(54.,84.))/vec2(108.,166.)).rg;
	float grains=.66*broad.b+.34*fine.a;
	float verge=smoothstep(.34,.65,.58*broad.b+.42*fine.b);
	float moss_mask=smoothstep(.10,.90,zones.r+.37*(grains-.5));
	vec3 floor_col=mix(earth.rgb,moss.rgb,moss_mask*(.59+.39*verge));
	floor_col=mix(floor_col,mix(earth.rgb,sand.rgb,.35),zones.g*(.46+.48*grains));
	float court=smoothstep(.035,.92,zones.b+.29*(broad.b-.5));
	float traveled=1.-smoothstep(2.0,5.9,abs(p.x)+2.3*(broad.a-.5));
	vec3 court_col=mix(packed.rgb,sand.rgb,.23+.64*grains);
	court_col=mix(court_col,moss.rgb,verge*(1.-traveled)*.66);
	// Within the precinct, the existing cover map also locates the soil beneath planted beds.
	float lateral=smoothstep(2.06,2.36,abs(p.x))*(1.-smoothstep(14.1,15.8,abs(p.x)));
	float yard=lateral*smoothstep(-18.,-15.7,p.y)*(1.-smoothstep(9.55,11.,p.y));
	float bed=zones.g*yard*(.81+.19*verge);
	court_col=mix(court_col,mix(earth.rgb,moss.rgb,.50+.28*verge),bed*.78);
	float seam=(1.-smoothstep(.04,.64,abs(abs(p.x)-2.02)+.32*(fine.b-.5)))*smoothstep(-16.,-15.,p.y)*(1.-smoothstep(9.,9.65,p.y));
	// A thumb-wide packed lip with broken moss traces joins soil to the actual stone curb.
	float damp_lip=seam*(.32+.40*verge+.28*fine.a);
	court_col=mix(court_col,court_col*vec3(.77,.78,.77),damp_lip*.65);
	court_col=mix(court_col,moss.rgb,seam*verge*.44);
	float t=clamp((-43.-p.y)/25.,0.,1.);
	float dist=abs(p.x+6.4*t*t*(3.-2.*t));
	float grove=smoothstep(41.,43.3,world.z)*(1.-smoothstep(76.,79.,world.z));
	// Shared across the soil and both aprons. Break up the footprint with
	// a slow wandering edge and smaller local intrusions, in world metres.
	float historic=!joint_bed?grove*(1.-smoothstep(3.18,5.35,dist+.44*(broad.a-.5))):0.;
	float bend=.23*sin(p.y*.91+p.x*.62)+.19*cos(p.y*1.68-p.x*.41)
		+.56*(fine.b-.5)+.28*(broad.a-.5)+.19*(fine.a-.5);
	float forest_dist=dist+grove*bend*smoothstep(.74,1.78,dist);
	// The V17A gravel/soil footprint is shared by the bed and both sills.
	float lane=(1.-smoothstep(2.3,3.15,dist+.35*(broad.a-.5)))*smoothstep(42.5,44.,-p.y)*(1.-smoothstep(79.6,82.,-p.y));
	if(path_surface && world.z<40.5){lane=1.;}
	lane=mix(lane,1.-smoothstep(1.48,3.93,forest_dist),grove*(1.-historic));
	vec3 path_col=mix(packed.rgb,sand.rgb,.22+.44*grains);
	float track_edge=mix(smoothstep(2.55,3.64,dist+.15*(broad.b-.5)),smoothstep(.87,3.20,forest_dist+.25*(broad.b-.5)),grove);
	track_edge=mix(track_edge,smoothstep(.62,2.89,dist+.55*(broad.b-.5)+.28*(fine.a-.5)),historic);
	float path_axis=smoothstep(39.,43.5,-p.y)*(1.-smoothstep(80.,84.,-p.y));
	float edge_growth=track_edge*path_axis*(.37+.63*verge);
	float aggregate=smoothstep(.57,.75,fine.b+.12*(fine.a-.5));
	path_col=mix(path_col,mix(earth.rgb,moss.rgb,.32+.48*verge),edge_growth*.83);
	path_col*=.96+.09*broad.a-.11*edge_growth;
	path_col=mix(path_col,path_col*vec3(.77,.78,.77),aggregate*(.14+.26*edge_growth));
	vec3 col=mix(mix(floor_col,court_col,court),path_col,lane);
	float loam=smoothstep(.22,.76,.77*fine.b+.23*broad.a);
	col*=mix(vec3(1.),mix(vec3(.87,.843,.815),vec3(1.072,1.042,.989),loam),court*(1.-lane*.35));
	float brushstroke=fine.a-.5;
	float shallow_ridge=smoothstep(.32,.77,fine.b);
	float scuff=smoothstep(.23,.76,broad.b)*(.34+.66*shallow_ridge);
	col*=.76+.32*broad.b+.16*fine.b+.24*brushstroke;
	col=mix(col,col*vec3(.79,.87,.91),scuff*(.19+.16*traveled));
	col=mix(col,moss.rgb*.91,verge*.27*(1.-traveled*.72)*court);
	if(joint_bed){
		float damp_seam=(.23+.59*verge)*smoothstep(.83,1.82,abs(p.x));
		col=mix(vec3(.24,.202,.15),vec3(.147,.149,.091),damp_seam)*(.86+.22*grains);
	}
	float slope_zone=smoothstep(55.,63.,p.y)*(1.-smoothstep(77.,85.,p.y))*(1.-smoothstep(12.,32.,abs(p.x)));
	float bank_cover=slope_zone*smoothstep(.34,.69,broad.b*.57+fine.b*.43)*(1.-traveled*.66);
	col=mix(col,moss.rgb*vec3(.66,.90,.67)*(.64+.39*broad.a),bank_cover*.70);
	float top=dot(roof,vec2(65280.,255.)/65535.)*54.-16.;
	float exposed=smoothstep(-.44,-.025,world.y-top);
	float wet=shrine_weather.x*exposed;
	float puddle=smoothstep(.573,.694,.69*broad.a+.31*fine.b)*smoothstep(.95,.996,up);
	float rough=mix(.88,mix(.63,.17,puddle),wet);
	float snow=shrine_weather.y*(in_haiden(world)?0.:exposed)*smoothstep(.16,.79,up);
	float mantle=smoothstep(grains*.62,grains*.62+.37,snow);
	if(shrine_weather.y>.05)mantle=max(mantle,smoothstep(.028+grains*.27,.56+grains*.21,snow));
	vec3 mapped_normal=vec3(mix(fine.rg,broad.rg,.27),1.);
	float relief=mix(.18,.095,court);
	if(realistic_mix>.5 && !joint_bed){
		vec2 tuv=p*.47+vec2(.37,.19)*broad.a;
		vec2 pixel_x=dFdx(tuv),pixel_y=dFdy(tuv);
		float gravel_filter=mix(1.,1.20,grove*smoothstep(2.,13.,distance(world,detail_origin(CAMERA_POSITION_WORLD))));
		vec3 stone=textureGrad(gravel_base,tuv,pixel_x*gravel_filter,pixel_y*gravel_filter).rgb;
		vec3 soil=texture(soil_base,tuv*.72).rgb;
		vec3 dn=textureGrad(gravel_detail,tuv,pixel_x*gravel_filter,pixel_y*gravel_filter).rgb;
		vec3 sn=texture(soil_detail,tuv*.72).rgb;
		float placement=max(lane*(1.-track_edge*.79),court*(.63+.19*traveled));
		float pebbles=smoothstep(.29,.77,placement+.81*(dn.b-sn.b)+.23*(broad.b-.5));
		float shoulder=smoothstep(.74,1.56,dist)*smoothstep(.64,.82,verge)*(.40+.60*edge_growth);
		vec3 photos=mix(soil*vec3(.94,.86,.75),stone*vec3(1.07,.98,.84),pebbles);
		photos=mix(photos,texture(moss_base,tuv*.81).rgb,clamp(mix(.48*(.35+.65*track_edge),.51,grove)*shoulder+.43*bank_cover,0.,.78));
		col=mix(col,photos,.63-.21*precinct);
		float shoulder_mix=grove*smoothstep(1.20,2.68,forest_dist)*(1.-smoothstep(3.85,5.45,forest_dist));
		vec3 loam_edge=mix(soil*vec3(.84,.78,.69),moss.rgb*vec3(.74,.81,.68),
			smoothstep(1.59,4.04,forest_dist)*(.25+.52*verge));
		col=mix(col,loam_edge,shoulder_mix*.57*(1.-historic));
		mapped_normal=vec3(mix(sn.rg,dn.rg,pebbles),1.);
		relief=mix(.33,.44,pebbles);
		rough=mix(clamp(.83-.32*mix(sn.b,dn.b,pebbles),.53,.84),mix(.62,.21,puddle),wet);
		float relief_mask=smoothstep(.29,.74,mix(sn.b,dn.b,pebbles)+.30*(length(mapped_normal.xy-.5)-.12));
		// Inside the southern bamboo road (grove), keep V17A/V20A's exact luminous fine-grain AO (.91..1.0).
		AO=mix(mix(.55,1.,relief_mask),.91+.09*mix(sn.b,dn.b,pebbles),grove);
		AO_LIGHT_AFFECT=mix(.62,.25,grove);
	}
	if(!joint_bed){
		float value=dot(col,vec3(.22,.69,.09));
		vec3 soil=mix(vec3(.88,.94,.90),vec3(1.09,1.005,.91),.26+.62*grains)*value;
		soil*=vec3(.93,.94,.93)*(.88+.26*broad.b);
		col=mix(col,soil,precinct*(.49+.26*court)*(1.-.66*moss_mask));
		col=mix(col,col*vec3(.72,.79,.72),precinct*verge*(1.-traveled*.55)*.32);
	}
	float near_m=distance(world,detail_origin(CAMERA_POSITION_WORLD));
	float slope=1.-smoothstep(.68,.90,up);
	vec2 micro_uv=world.xz*6.5;
	vec4 micro=surface_grain(micro_uv,near_m);
	float old_grain=grove*(1.-historic)*(1.-smoothstep(2.8,4.2,dist));
	if(old_grain>.001 && near_m<12.){
		vec4 pores=texture(grove_micro,micro_uv);
		micro=mix(micro,mix(pores,vec4(.5),smoothstep(3.,12.,near_m)),old_grain);
	}
	if(slope>.001 && !joint_bed){
		vec3 axis=pow(abs(normalize(terrain_normal)),vec3(4.));axis/=max(.001,dot(axis,vec3(1.)));
		vec3 rock=texture(gravel_base,world.zy*.54).rgb*axis.x+texture(gravel_base,world.xz*.54).rgb*axis.y+texture(gravel_base,world.xy*.54).rgb*axis.z;
		vec4 side_x=surface_grain(world.zy*6.5,near_m),side_z=surface_grain(world.xy*6.5,near_m);
		micro=side_x*axis.x+micro*axis.y+side_z*axis.z;
		float strata=.85+.15*smoothstep(.2,.81,fine.b+.19*sin(world.y*5.+broad.b*3.));
		col=mix(col,rock*vec3(.88,.82,.71)*strata,slope*(.48+.20*realistic_mix));
		rough=mix(rough,.85-.18*wet,slope*.70);
	}
	mapped_normal.xy+=(micro.rg-.5)*(.68+.36*slope);
	rough+=.18*(micro.b-.5);
	if(!joint_bed){
		float soft_edge=max(seam*.85,edge_growth*smoothstep(.76,1.65,dist))*smoothstep(.53,.83,verge);
		col=mix(col,col*vec3(.79,.98,.76),soft_edge*.21);
		col*=1.+(grains-.5)*.095*soft_edge;
	}
	if(!joint_bed && world.x>12. && world.x<104. && world.z> -76. && world.z<91.){
		vec3 bank=texture(bank_coverage,(world.xz-vec2(12.,-76.))/vec2(92.,167.)).rgb;
		vec3 mineral=mix(vec3(.097,.107,.083),vec3(.235,.222,.172),grains);
		vec3 bank_moss=mix(vec3(.052,.092,.041),vec3(.157,.209,.084),.55*fine.b+.45*broad.b);
		col=mix(col,mineral*(.82+.34*fine.b),bank.b*.73);
		col=mix(col,bank_moss,bank.r*(.68+.27*verge));
		col*=mix(vec3(1.),vec3(.44,.59,.53),bank.g);
		rough=mix(rough,.48+.07*grains,bank.g);
	}
	// Preserve the archived diffuse, normal and micro-roughness through the
	// later bank pass. Both apron and hillside use the same world-space sample.
	vec3 old_soil=col;
	vec2 old_normal=mapped_normal.xy*2.-1.;
	vec3 old_surface=vec3(rough,AO,relief);
    float rear=joint_bed?0.:smoothstep(19.,24.,-world.z);
    float rear_path=path_surface?1.:.24+.25*zones.g;
    float trail_t=clamp((world.z-90.195)/12.6,0.,1.);
    float track=abs(world.x+6.4-.53*sin(trail_t*4.8)*sin(trail_t*2.5))+.20*(broad.b-.5)+.10*(fine.a-.5);
    float continuation=(1.-smoothstep(1.14,1.76,track))*smoothstep(89.85,90.31,world.z)*(1.-smoothstep(101.72,103.55,world.z));
    // Gravel tongue to the front stoop. Keep the bridge and the north path intact.
    vec2 path_origin=world.xz-vec2(-6.55,100.58);
    vec2 branch=vec2(-2.91,1.333);
    float walk=length(path_origin-branch*clamp(dot(path_origin,branch)/dot(branch,branch),0.,1.))+.32*(broad.b-.5);
    continuation=max(continuation,1.-smoothstep(.87,1.57,walk));
    track=min(track,walk);
    float fine_road=max(rear,continuation);
    vec3 south_bed=vec3(0.);
    if(!joint_bed && fine_road>.001){
        float shoulder=mix(smoothstep(1.25,3.3,dist),1.-rear_path,rear);
        shoulder=mix(shoulder,smoothstep(.64,1.61,track),continuation);
        vec3 gravel=texture(gravel_base,world.xz*.93).rgb;
        vec3 mud=texture(soil_base,world.xz*.54).rgb;
        vec3 bed=mix(gravel*vec3(.76,.78,.75),mud*vec3(.59,.62,.58),.36+.45*shoulder);
        bed=mix(bed,bed*vec3(.80,1.02,.71),rear*shoulder*verge*.47);
        col=mix(col,bed,fine_road*(.70+.14*shoulder));
        south_bed=mix(vec3(.35,.245,.14)*(.80+.34*fine.b),bed*vec3(1.25,1.18,1.08),.53);
        south_bed*=mix(vec3(1.),vec3(.62,.78,.53),shoulder*.85);
    }
    // Clothe outer southern/lateral backdrop slopes in deep wooded hillside greens instead of bare tan earth.
    float south_hill=smoothstep(74.,96.,world.z+(broad.b-.5)*14.);
    float side_hill=smoothstep(44.,76.,abs(world.x)+(broad.a-.5)*16.)*smoothstep(-32.,18.,world.z);
    float outer_slope=(1.-continuation)*max(south_hill,side_hill)*(1.-lane*.95)*(1.-precinct);
    if(!joint_bed && outer_slope>.001){
        float canopy_mottle=smoothstep(.22,.82,.60*broad.b+.40*fine.b);
        vec3 hill_forest=mix(vec3(.078,.138,.062),vec3(.182,.252,.108),canopy_mottle)*(.84+.30*grains);
        col=mix(col,hill_forest,outer_slope*.84);
        rough=mix(rough,.90-.10*wet,outer_slope*.80);
    }
    float fringe=(1.-smoothstep(3.2,16.,abs(p.x)+(broad.b-.5)*6.))*steps_margin;
	col=forest_margin(world.xz,col,max(hill_join(world.xz),fringe*.74));
	mapped_normal.xy+=(fine.rg-.5)*.25*woodland;
	// Off-road duff only. Keep both road surfaces, the stream and grove outside this blend.
	if(!path_surface && !joint_bed && world.z<41. && world.z> -72.){
		float verge_x=abs(p.x)+.64*(broad.a-.5);
		float lateral=mix(smoothstep(4.8,8.5,verge_x),smoothstep(2.8,4.55,verge_x),smoothstep(9.,16.,world.z));
		float clearing=1.-smoothstep(21.,34.,verge_x+broken_line);
		float rear_strip=smoothstep(6.8,10.5,verge_x)*(1.-smoothstep(.15,.54,lane));
		float woodmask=mix(lateral,rear_strip,smoothstep(0.,19.,-world.z))*clearing
			*smoothstep(-72.,-62.,world.z)*(1.-smoothstep(36.,41.,world.z));
        float belt=smoothstep(2.95,3.52,abs(world.x))*smoothstep(14.,15.6,world.z)*(1.-smoothstep(39.,41.,world.z))*(1.-smoothstep(21.,25.,abs(world.x)));
        if(p.y>22. && p.y<74.){
            // Piecewise centreline, with a conservative margin through switchbacks.
            float axis=4.56;
            axis += 0.300*clamp((p.y-24.630)/2.370,0.,1.);
            axis += 0.953*clamp((p.y-27.000)/2.340,0.,1.);
            axis += 1.667*clamp((p.y-29.340)/5.060,0.,1.);
            axis += -0.460*clamp((p.y-34.400)/3.200,0.,1.);
            axis += -1.360*clamp((p.y-37.600)/4.000,0.,1.);
            axis += -4.090*clamp((p.y-41.600)/2.850,0.,1.);
            axis += -2.820*clamp((p.y-44.450)/2.950,0.,1.);
            axis += -0.746*clamp((p.y-47.400)/4.431,0.,1.);
            axis += 0.383*clamp((p.y-51.831)/3.375,0.,1.);
            axis += -2.611*clamp((p.y-55.206)/3.125,0.,1.);
            axis += -2.821*clamp((p.y-58.331)/3.136,0.,1.);
            axis += -0.425*clamp((p.y-61.467)/5.633,0.,1.);
            float offset=length(vec2(p.x-axis,max(0.,p.y-67.1)));
            belt=smoothstep(2.48,3.20,offset)*(1.-smoothstep(15.,19.,offset))*smoothstep(22.,24.,p.y)*(1.-smoothstep(70.,74.,p.y));
        }
        if(woodmask>.001 || belt>.001){
			vec2 qa=mat2(vec2(.86,.51),vec2(-.51,.86))*p*.56;
			vec2 qb=mat2(vec2(.42,-.907),vec2(.907,.42))*p*1.39;
			vec3 crumb=mix(texture(soil_base,qa).rgb,texture(soil_base,qb).rgb,.31+.32*verge);
			vec3 fleck=mix(texture(soil_detail,qa).rgb,texture(soil_detail,qb).rgb,.52);
			float patch=smoothstep(.45,.73,.65*broad.a+.22*fine.b+.13*fleck.b);
			vec3 moss_fiber=texture(moss_base,qb*.39).rgb;
			vec3 humus=vec3(.118,.074,.039)*(.62+clamp(dot(crumb,vec3(.92,1.61,.47)),.05,.87));
			humus=mix(humus,moss_fiber*vec3(.56,.62,.40),patch*.65);
			humus*=.76+.40*fleck.b+.12*fine.a;
			col=mix(col,humus,woodmask*.82);
			mapped_normal.xy=mix(mapped_normal.xy,fleck.rg,woodmask*.69);
			rough=mix(rough,.89-.16*wet,woodmask);
			AO=mix(AO,clamp(.51+.53*fleck.b,.56,1.),woodmask);
            if(belt>.001){
                // Seamless vibrant NTE emerald-chartreuse meadow underlay matching VelvetTurf roots (zero bare mud gaps!).
                float grey=dot(moss_fiber,vec3(.24,.62,.14));
                float sun_mottle=smoothstep(.22,.78,broad.b*.58+fine.a*.28+fleck.b*.14);
                vec3 turf_cool=vec3(.062,.142,.046);
                vec3 turf_warm=vec3(.165,.265,.068);
                vec3 floor_green=mix(turf_cool,turf_warm,sun_mottle)*(.84+.34*fleck.b+.26*(grey-.12));
                vec3 compost=humus*(.72+.28*grains);
                vec3 underlay=mix(compost,floor_green,.84+.12*sun_mottle);
                col=mix(col,underlay,belt*.96);
                rough=mix(rough,.90-.12*wet,belt);
            }
		}
	}
	col*=cinema_cloud(world,TIME);
	col*=1.-wet*(.19+.12*grains);
	vec4 petals=litter_at(world,detail_origin(CAMERA_POSITION_WORLD),wet,false);
	float leaf_cover=petals.a*smoothstep(.62,.91,up);
	col=mix(col,petals.rgb,leaf_cover);
	rough=mix(rough,.76-.14*wet,leaf_cover);
	// Inside the southern bamboo grove (z>40.5), compute shore & summit_track strictly from world.xz so Lower road & Terrain match identically with zero edge line!
	float shore=(joint_bed || (path_surface && world.z<40.5))?999.:creek_distance(world.xz);
	// Blend the bank material, never its distance to a sentinel value.
	float preserve_track=grove*(1.-smoothstep(1.75,4.84,forest_dist))*
		smoothstep(.36,2.1,shore);
	vec3 tread_rgb=col;
	float shore_spec=mix(.16,.42,wet);
	float cavity=AO;
	vec2 bank_n=mapped_normal.xy*2.-1.;
	float summit_track=max((path_surface && world.z<40.5)?1.:0.,smoothstep(25.,42.,-world.z));
	float dry_detail=joint_bed?0.:max(continuation,max(woodland,summit_track));
	float grain_crown=smoothstep(.29,.72,.54*micro.b+.46*fine.b+.27*length(micro.rg-.5));
	float grain_rough=mix(.88+.07*fine.a,.46+.12*broad.a,grain_crown);
	rough=mix(max(rough,.77*(1.-wet)),grain_rough,(1.-wet)*dry_detail*realistic_mix);
	cavity=mix(cavity,min(cavity,.55+.45*grain_crown),dry_detail*realistic_mix);
	rough=mix(rough,grain_rough,(1.-wet)*rear);
    cavity=mix(cavity,.50+.50*grain_crown,rear);
    AO_LIGHT_AFFECT=mix(mix(.62,.65,rear),.25,grove);
	vec2 tread_n=bank_n;
	vec3 tread_surface=vec3(rough,cavity,shore_spec);
	if(preserve_track<.99999){
		creek_finish(world.xz,world.y,shore,normalize(CAMERA_POSITION_WORLD-world),wet,col,bank_n,rough,cavity,shore_spec);
		col=mix(col,tread_rgb,preserve_track);
		bank_n=mix(bank_n,tread_n,preserve_track);
		rough=mix(rough,tread_surface.r,preserve_track);
		cavity=mix(cavity,tread_surface.g,preserve_track);
		shore_spec=mix(shore_spec,tread_surface.b,preserve_track);
	}
	// The bank pass includes a broad riparian green fringe. Keep it to the
	// outside of the compacted tread, after the wet-bank wash and before snow.
	if(continuation>.001 && !joint_bed){
		col=mix(col,south_bed*(1.-wet*.34)*cinema_cloud(world,TIME),continuation*.97);
		bank_n=mix(bank_n,texture(gravel_detail,world.xz*.93).xy*2.-1.,continuation);
		cavity=mix(cavity,.57+.43*grain_crown,continuation);
	}
	if(historic>0.){
		vec3 rock=mix(old_soil*cinema_cloud(world,TIME)*(1.-wet*(.19+.12*grains)),petals.rgb,leaf_cover);
		col=mix(col,rock,historic);
		bank_n=mix(bank_n,old_normal,historic);
		float old_rough=max(mix(old_surface.x,.76-.14*wet,leaf_cover),.77*(1.-wet));
		rough=mix(rough,old_rough,historic);
		cavity=mix(cavity,old_surface.y,historic);
		relief=mix(relief,old_surface.z,historic);
		// World-locked, millimetre-scale material. Feather into the original verge.
		float path_layer=historic*(1.-smoothstep(2.05,3.48,forest_dist))*smoothstep(.74,.95,up)*(1.-mantle);
		float fine_layer=path_layer*(1.-smoothstep(3.8,13.,near_m))*(1.-leaf_cover);
		vec2 sediment_uv=p/1.56+.18*(broad.ba-.5);
		vec3 fill=texture(loam_emit,sediment_uv).rgb;
		float pore=texture(loam_ao,sediment_uv).r;
		vec2 bump=texture(loam_normal,sediment_uv).rg*2.-1.;
		float pale=smoothstep(.03,.69,fill.r);
		float shoulder=smoothstep(.82,2.95,forest_dist+.6*(broad.b-.5));
		float sunlit_dust=(1.-shrine_weather.w)*(1.-wet);
		col*=1.+path_layer*(.16*sunlit_dust-.043*shoulder+.085*(broad.a-.52));
		col*=1.+fine_layer*(.29*pale+.21*(fill.g-.49)+.115*(fill.b-.50)-.52*(1.-pore));
		col=mix(col,col*vec3(.94,1.017,1.064),fine_layer*pale);
		float fold=fine_layer*(1.-.47*wet);
		bank_n=clamp(bank_n+.82*fold*bump,vec2(-.96),vec2(.96));
		relief=mix(relief,max(.46,relief),fold);
		cavity*=mix(1.,pore,fine_layer*.54);
		rough=clamp(rough+fine_layer*(.018-.093*pale-.036*shoulder*wet),.15,1.);
		AO_LIGHT_AFFECT=mix(AO_LIGHT_AFFECT,.25,historic);
	}
	mapped_normal.xy=.5+.5*bank_n;AO=cavity;
	relief=mix(relief,1.18,(1.-smoothstep(3.,5.3,shore))*(1.-preserve_track));
	ALBEDO=mix(col,vec3(.70,.79,.85)*(.91+.09*grains),mantle*.94);
	if(puddle>.35 && wet>.01 && exposed>.5 && shrine_weather.z>.02 && up>.95 && rain_classic_mix<.5 && !joint_bed){
		float collected=max(court*(1.-smoothstep(.12,.48,bed))*(1.-smoothstep(.73,.91,zones.r)),lane*(1.-edge_growth))*(1.-bank_cover)*(1.-leaf_cover);
		float film=clamp(collected,0.,1.)*smoothstep(.35,.85,puddle)*wet*(1.-mantle);
		rough=mix(rough,.087,film);
		shore_spec=mix(shore_spec,.53,film);
		relief*=1.-.91*film;
		ALBEDO*=1.-.19*film;
		vec3 splash=rain_impact(p,TIME,shrine_weather.z*film,distance(world,detail_origin(CAMERA_POSITION_WORLD)));
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(splash.x,0.,-splash.y)*.41);
		// Share the approach capture only within exposed patches of pooled water.
		if(mirrored<.5 && film>.005 && puddle_view_weight>.01 && abs(world.y)<.16){
			vec4 rp=puddle_project*vec4(world,1.);
			vec2 puv=rp.xy/max(.001,rp.w)*vec2(.5,-.5)+.5;
			vec2 edge=min(puv,1.-puv);
			float valid=step(.001,rp.w)*smoothstep(.004,.063,min(edge.x,edge.y));
			float fresnel=.02+.86*pow(clamp(1.-dot(NORMAL,VIEW),0.,1.),3.2);
			float share=.91*film*fresnel*valid*puddle_view_weight;
			ALBEDO*=1.-share;
			EMISSION=filtered_puddle(puddle_view,clamp(puv+splash.xy*.014,.001,.999))*share;
		}
	}
	NORMAL_MAP=mapped_normal;
	NORMAL_MAP_DEPTH=relief*(1.-.66*mantle)*(1.-.7*wet*puddle);
	ROUGHNESS=mix(rough,.88,mantle);
	SPECULAR=shore_spec;
	float side_x=smoothstep(1.94,2.16,abs(world.x))*(1.-smoothstep(12.2,15.0,abs(world.x)+(broad.a-.5)*1.2));
	float side_z=smoothstep(-13.4,-10.6,world.z)*(1.-smoothstep(12.4,14.1,world.z+(broad.b-.5)*.55));
	float side_court=side_x*side_z*smoothstep(.80,.94,up)*(joint_bed?0.:1.);
	if(shrine_weather.y>.04 && side_court>.01){
		// Deeper, plush opaque winter snow blanket on both front courtyard strips flanking the stone sando,
		// including gentle wind-drifted snow right up against low stone lantern pedestals (no bare yellow rings!).
		float lantern_drift=step(top,2.25)*(1.-step(world.z,-11.8));
		float court_exp=in_haiden(world)?0.:max(exposed,lantern_drift*.95);
		float court_mantle=smoothstep(.04,.32,shrine_weather.y*court_exp*smoothstep(.16,.79,up)+(.18*grains))*side_court*court_exp;
		mantle=max(mantle,court_mantle);
	}
	if(shrine_weather.y>.05 && mantle>.0){
		float frost=mantle*smoothstep(.05,.50,shrine_weather.y);
		float sparkle=smoothstep(.76,.93,fine.a)*smoothstep(.56,.80,fine.g);
		sparkle*=1.-smoothstep(2.,10.,distance(world,detail_origin(CAMERA_POSITION_WORLD)));
		vec3 plush_snow=mix(vec3(.72,.81,.87),vec3(.80,.87,.92),side_court)*(.955+.045*grains);
		ALBEDO=mix(ALBEDO,plush_snow,frost*mix(.52,.92,side_court));
		BACKLIGHT=vec3(.062,.096,.145)*frost*(1.+.45*side_court);
		ROUGHNESS=mix(ROUGHNESS,.89,frost*side_court)-frost*.38*sparkle;
		SPECULAR+=.24*frost*sparkle;
		if(side_court>.05){
			vec2 drift_n=vec2(cos(world.x*1.73-world.z*.65)*.14,sin(world.z*1.19+world.x*.57)*.14)*frost*side_court;
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(drift_n.x,0.,drift_n.y));
		}
	}
	// Match the archived gravel under the present grove lighting.
	// Limit the diffuse response to the lane. Direct tree shadows and moving
	// wet highlights still come from the scene's normal light pass.
	if(historic>0. && mantle<1.){
		float moon=clamp(shrine_weather.w,0.,1.);
		float road=historic*(1.-mantle);
		vec3 noon=vec3(.895,1.055,1.23)*0.0385;
		vec3 overcast=vec3(.48,.50,.51);
		vec3 pigment=mix(mix(noon,overcast,wet),vec3(1.67,1.66,1.48),moon);
		vec3 response=mix(vec3(1.),pigment,road);
		ALBEDO*=response;
		// Ease the red cast of sunlit gravel without changing the lamp-lit night pigment.
		float dry_day=(1.-smoothstep(0.,1.,moon))*(1.-smoothstep(0.,.72,max(wet,shrine_weather.y)));
		float excess_red=max(0.,ALBEDO.r-ALBEDO.g);
		float red_shift=(.20*excess_red+.025*ALBEDO.r)*road*dry_day;
		ALBEDO+=red_shift*vec3(-1.,.287,.102);
		// Keep the V17 photograph's grain relief below the pixel footprint.
		// Both samples follow the same derivatives. Grazing and distant views
		// fall back to the native anisotropic mip, without a sharpened horizon.
		vec2 photo_uv=p*.47+vec2(.37,.19)*broad.a;
		vec2 dx=dFdx(photo_uv),dy=dFdy(photo_uv);
		vec2 atlas=vec2(textureSize(gravel_base,0));
		float pixel_span=max(length(dx*atlas),length(dy*atlas));
		float resolved=1.-smoothstep(.75,2.50,pixel_span);
		if(resolved>.001){
			vec3 fine_rgb=textureGrad(gravel_base,photo_uv,dx,dy).rgb;
			vec3 soft_rgb=textureGrad(gravel_base,photo_uv,dx*4.6,dy*4.6).rgb;
			vec3 weights=vec3(.2126,.7152,.0722);
			float detail=dot(fine_rgb-soft_rgb,weights)/max(.045,dot(soft_rgb,weights));
			ALBEDO*=1.+clamp(detail,-.53,.53)*mix(.12,.49,moon)*resolved*road*(1.-wet);
		}
		// Interpolate reflected energy through the shoulder feather.
		float covered=road*dot(pigment,vec3(.2126,.7152,.0722))/dot(response,vec3(.2126,.7152,.0722));
		float skylight=covered*(1.-moon)*(1.-.85*wet);
		if(skylight>0.)IRRADIANCE=vec4(vec3(.92,1.,1.06)*4.6800,.90*skylight);
	}
	compact_snow(world,mantle,mat3(VIEW_MATRIX),ALBEDO,NORMAL);
	// Permanent luminous anime sand finish on the two flat courtyard strips flanking the front stone sando
	// (bamboo road keeps authentic restored V20A gravel). Fade out under deep winter snow to avoid bright yellow patches under eaves/lanterns.
	float paper_mask=side_court*(1.-mantle)*(1.-.38*wet)*(1.-smoothstep(.10,.42,shrine_weather.y));
	if(paper_mask>.001){
		float moon=shrine_weather.w;
		// Slightly richer warm anime cream-ochre so permanent Cinema bloom never blows out the courtyard ground.
		vec3 day_ochre=vec3(.495,.405,.218);
		// Clean moonlit cool slate-sand (eliminates lavender/pink night cast while keeping warm lantern pools golden).
		vec3 night_ochre=vec3(.185,.218,.258);
		vec3 ochre=mix(day_ochre,night_ochre,moon)*(.93+.075*broad.b);
		// Paint loose groups of light petals under the actual planted crowns and along the stone border.
		float under_tree=texture(sakura_density,(world.xz+24.)/vec2(96.,48.)).r;
		float road_edge=1.-smoothstep(.12,1.20,abs(abs(world.x)-2.34));
		float drift=clamp(under_tree*.96+road_edge*.23,0.,1.);
		vec2 petal_uv=mat2(vec2(.94,.34),vec2(-.34,.94))*world.xz*.48;
		vec4 marks=texture(fallen_petals,petal_uv+(broad.ba-.5)*.14);
		float scatter=smoothstep(.79-.31*drift,.86-.31*drift,marks.r)*
			smoothstep(.12,.59,marks.a)*smoothstep(.035,.30,drift);
		float litter=scatter*smoothstep(.01,.20,petal_ground_fraction)*exposed;
		vec3 day_petals=mix(vec3(.84,.55,.66),vec3(.94,.79,.85),marks.g);
		vec3 night_petals=mix(vec3(.26,.31,.37),vec3(.39,.44,.50),marks.g);
		vec3 paper_petals=mix(day_petals,night_petals,moon);
		float petal_w=mix(max(leaf_cover*.90,litter*.84),max(leaf_cover*.42,litter*.38),moon);
		if(omote_precinct && omote_art.y>.5){
			// Shallow sweeps of graded om_sand between the crowns. Leave a clean apron next to the paving.
			vec2 om_pos=world.xz;
			vec2 om_sweep=vec2(.973*om_pos.x-.23*om_pos.y,.23*om_pos.x+.973*om_pos.y);
			vec2 om_st=om_sweep*1.48+(broad.ar-.5)*.031;
			vec3 om_quartz=texture(gravel_base,om_st).rgb;
			vec3 om_cutting=texture(gravel_detail,om_st).rgb;
			float om_fine_grit=dot(om_quartz,vec3(.273,.56,.167));
			float om_sweep_body=smoothstep(.31,.797,.51*broad.a+.31*micro.b+.18*grains);
			float om_stone_lip=1.-smoothstep(.015,.29,abs(om_pos.x)-2.108);
			float om_thin=smoothstep(.16,.94,drift);
			float om_bleached=clamp(1.04-.22*om_thin-.20*om_stone_lip-.09*om_sweep_body,0.,1.);
			vec3 om_warm=mix(vec3(.296,.206,.126),vec3(.493,.398,.247),om_bleached);
			vec3 om_dark=mix(vec3(.078,.094,.124),vec3(.179,.204,.232),om_bleached);
			vec3 om_sand=mix(om_warm,om_dark,moon);
			om_sand*=clamp(.914+.65*(om_fine_grit-.11)+.18*(om_cutting.b-.38)+.19*(fine.a-.46),.67,1.29);
			om_sand*=1.-wet*(.075+.052*om_sweep_body);
			om_sand*=1.-om_stone_lip*.094;
			vec2 om_petal_loc=mat2(vec2(.87,.49),vec2(-.49,.87))*om_pos*.905+(broad.ba-.5)*.068;
			vec3 om_landed=texture(omote_patch,om_petal_loc).rgb;
			vec2 om_crimp=texture(omote_fold,om_petal_loc).xy;
			float om_relief_ao=texture(omote_contact,om_petal_loc).r;
			float om_bank=smoothstep(.22,.91,.65*drift+.26*broad.a+.38*om_sweep_body+.18*road_edge);
			float om_gutter=smoothstep(.02,.31,abs(om_pos.x)-2.);
			float om_broken=om_bank*smoothstep(.01,.24,petal_ground_fraction)*om_gutter*exposed;
			float om_cover=om_broken*om_landed.r;
			vec3 om_rose=mix(vec3(.756,.252,.351),vec3(.926,.662,.766),om_landed.b);
			vec3 om_shell=mix(vec3(.98,.594,.677),vec3(.998,.899,.884),om_landed.b);
			vec3 om_imprint=mix(om_rose,om_shell,om_landed.g)*mix(vec3(1.),vec3(.44,.50,.62),moon);
			om_sand*=1.-.48*om_broken*(1.-om_relief_ao);
			ochre=mix(om_sand,om_imprint,om_cover*(1.-wet*.21));
			vec2 om_surface_nt=mix(mix(fine.rg,om_cutting.rg,.65),om_crimp,om_cover);
			NORMAL_MAP=mix(NORMAL_MAP,vec3(om_surface_nt,1.),paper_mask);
			NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,.43+.36*om_cover,paper_mask);
			ROUGHNESS=mix(ROUGHNESS,mix(.893,.714,om_cover)-.188*wet,paper_mask);
			AO=mix(AO,(1.-.172*om_stone_lip)*mix(1.,om_relief_ao,.56*om_broken),paper_mask);
			SPECULAR=mix(SPECULAR,.144+.064*om_cover+.061*wet,paper_mask);
			// Keep the central paving untouched. Unevenly swept sand gives way to
			// compacted soil in shade and to small moss lips around the root flares.
			vec2 kg_p=world.xz;
			mat2 kg_rot=mat2(vec2(.941,.338),vec2(-.338,.941));
			vec2 kg_uv=kg_rot*kg_p/1.70+(broad.ar-.5)*.019;
			vec3 kg_mark=texture(kg_rake,kg_uv).rgb;
			vec3 kg_folds=texture(kg_rake_n,kg_uv).rgb;
			float kg_depth=texture(kg_rake_ao,kg_uv).r;
			vec3 kg_c=texture(kg_bed,(kg_p+16.)/32.).rgb;
			vec2 kg_off=vec2(.062*sin(kg_p.y*6.24+1.03*kg_p.x),.058*cos(kg_p.x*7.1+2.33*kg_p.y));
			vec3 kg_r=texture(kg_bed,(kg_p+16.+kg_off+(kg_mark.rb-.44)*.068)/32.).rgb;
			float kg_outer=smoothstep(8.0,13.6,abs(kg_p.x)+.54*cos(kg_p.y*1.71)+.27*sin(kg_p.y*4.35));
			float kg_broad=.41*sin(kg_p.y*1.07+.63*kg_p.x)+.39*sin(dot(kg_p,vec2(1.73,-.71)))+.20*cos(dot(kg_p,vec2(2.7,2.41)));
			float kg_soil=clamp(.87*kg_r.g+.33*kg_outer+kg_broad*.054,0.,1.);
			float kg_patch=clamp(kg_r.b+kg_outer*.36+(kg_mark.r-.17)*.17+.073*kg_broad,0.,1.);
			float kg_green=smoothstep(.25,.88,kg_patch)*(.91-.18*kg_mark.r);
			vec3 kg_sand=om_sand*vec3(.885,.904,.997);
			kg_sand*=.952+.106*kg_broad+.085*(kg_mark.b-.41)+.095*kg_mark.g;
			// Broken, shallow broom passes beside the four lantern bases.
			vec2 kg_local=vec2(abs(kg_p.x),kg_p.y)-(kg_p.y>0.?vec2(4.,8.7):vec2(3.62,-7.8));
			float kg_arc=length(kg_local*vec2(1.,.94))+.023*kg_broad;
			float kg_ripple=sin(kg_arc*52.+kg_local.x*1.9+kg_mark.r*.51);
			float kg_band=smoothstep(.60,.93,kg_arc)*(1.-smoothstep(1.03,1.76,kg_arc));
			kg_band*=smoothstep(-.33,.64,kg_broad+.47*kg_mark.g-.21*kg_local.x);
			kg_sand*=1.+.043*kg_band*kg_ripple*(1.-smoothstep(.019,.056,fwidth(kg_arc)));
			kg_sand*=mix(.84,1.,kg_depth)*(.985+.078*kg_mark.r);
			vec3 kg_loam=mix(vec3(.169,.123,.071),vec3(.078,.077,.071),moon);
			vec3 kg_moss=mix(vec3(.106,.139,.045),vec3(.056,.076,.059),moon);
			vec3 kg_base=mix(kg_sand,kg_loam,kg_soil*.84);
			kg_base=mix(kg_base,kg_moss*(.79+.47*kg_mark.b+.10*kg_broad),kg_green);
			kg_base*=(1.-.37*kg_c.r)*(1.-.093*wet*kg_soil);
			float kg_petals=om_cover*(1.-.21*wet);
			ochre=mix(kg_base,om_imprint*(.935-.18*kg_c.r),kg_petals);
			vec2 kg_n=transpose(kg_rot)*(kg_folds.rg-.5);
			NORMAL_MAP.xy+=kg_n*vec2(.79,.79)*(1.-kg_petals)*paper_mask;
			NORMAL_MAP_DEPTH=mix(NORMAL_MAP_DEPTH,.54+.28*kg_petals,paper_mask);
			AO*=1.-paper_mask*clamp(.53*kg_c.r+.116*kg_soil+.27*(1.-kg_depth),0.,.67);
			SPECULAR*=1.-.16*kg_soil;
		}else{
			ochre=mix(ochre,paper_petals,petal_w);
			NORMAL_MAP_DEPTH*=1.-.92*paper_mask;ROUGHNESS=mix(ROUGHNESS,.93,paper_mask);
			AO=mix(AO,1.,paper_mask);SPECULAR*=1.-.88*paper_mask;
		}
		ALBEDO=mix(ALBEDO,ochre,paper_mask*mix(.91,.88,moon));
		EMISSION+=mix(vec3(.011,.009,.004),vec3(.004,.008,.014),moon)*paper_mask*(1.-.55*wet);
		IRRADIANCE=vec4(mix(vec3(.56,.62,.74),vec3(.16,.23,.34),moon),paper_mask*mix(.055,.16,moon)*(1.-.50*wet));
	}
}
