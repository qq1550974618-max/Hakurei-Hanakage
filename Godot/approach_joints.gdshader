shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D land_cover : filter_linear_mipmap, repeat_disable;
uniform sampler2D brush : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_cover : filter_linear, repeat_disable;
uniform bool path_surface=false;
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
global uniform float shrine_waterline;
global uniform float river_clip;
#include "res://snow_furrow.gdshaderinc"
varying vec3 world;
varying float up;
varying flat float mirrored;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(shrine_weather.y>.25 && on_snow_track(world)){
        float upward_face=smoothstep(.45,.92,(MODEL_NORMAL_MATRIX*NORMAL).y);
        float offset=snow_profile(snow_section(world))*upward_face*shrine_weather.y;
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,offset,0.);
    }
	up=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
	mirrored=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment() {
	if(mirrored>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec2 p=vec2(world.x,-world.z);
	vec3 zones=texture(land_cover,vec2((p.x+245.)/490.,(240.-p.y)/480.)).rgb;
	vec4 fine=texture(brush,p*.225);
	vec4 broad=texture(brush,mat2(vec2(.80,.60),vec2(-.60,.80))*p*.026+vec2(.37,.19));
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
	float lane=(1.-smoothstep(2.3,3.15,dist+.35*(broad.a-.5)))*smoothstep(42.5,44.,-p.y)*(1.-smoothstep(79.6,82.,-p.y));
	if(path_surface){lane=1.;}
	vec3 path_col=mix(packed.rgb,sand.rgb,.22+.44*grains);
	// Foot traffic wears a meandering centre; soil and seedling margins blend into the real road verge.
	float track_edge=smoothstep(.62,2.89,dist+.55*(broad.b-.5)+.28*(fine.a-.5));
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
	float puddle=smoothstep(.66,.80,.69*broad.a+.31*fine.b)*smoothstep(.95,.996,up);
	float rough=mix(.88,mix(.63,.17,puddle),wet);
	float snow=shrine_weather.y*exposed*smoothstep(.16,.79,up);
	float mantle=smoothstep(grains*.62,grains*.62+.37,snow);
	vec3 mapped_normal=vec3(mix(fine.rg,broad.rg,.27),1.);
	float relief=mix(.18,.095,court);
	if(realistic_mix>.5 && !joint_bed){
		vec2 tuv=p*.47+vec2(.37,.19)*broad.a;
		vec3 stone=texture(gravel_base,tuv).rgb;
		vec3 soil=texture(soil_base,tuv*.72).rgb;
		vec3 dn=texture(gravel_detail,tuv).rgb;
		vec3 sn=texture(soil_detail,tuv*.72).rgb;
		float placement=max(lane*(1.-track_edge*.79),court*(.63+.19*traveled));
		float pebbles=smoothstep(.29,.77,placement+.81*(dn.b-sn.b)+.23*(broad.b-.5));
		float shoulder=smoothstep(.74,1.56,dist)*smoothstep(.64,.82,verge)*(.40+.60*edge_growth);
		vec3 photos=mix(soil*vec3(.94,.86,.75),stone*vec3(1.07,.98,.84),pebbles);
		photos=mix(photos,texture(moss_base,tuv*.81).rgb,clamp(.51*shoulder+.43*bank_cover,0.,.78));
		col=mix(col,photos,.63);
		mapped_normal=vec3(mix(sn.rg,dn.rg,pebbles),1.);
		relief=mix(.33,.44,pebbles);
		rough=mix(clamp(.83-.32*mix(sn.b,dn.b,pebbles),.53,.84),mix(.62,.21,puddle),wet);
		AO=.91+.09*mix(sn.b,dn.b,pebbles);AO_LIGHT_AFFECT=.25;
	}
	col*=1.-wet*(.19+.12*grains);
	vec4 petals=litter_at(world,CAMERA_POSITION_WORLD,wet,false);
	float leaf_cover=petals.a*smoothstep(.62,.91,up);
	col=mix(col,petals.rgb,leaf_cover);
	rough=mix(rough,.76-.14*wet,leaf_cover);
	ALBEDO=mix(col,vec3(.70,.79,.85)*(.91+.09*grains),mantle*.94);
	NORMAL_MAP=mapped_normal;
	NORMAL_MAP_DEPTH=relief*(1.-.66*mantle)*(1.-.7*wet*puddle);
	ROUGHNESS=mix(max(rough,.77*(1.-wet)),.88,mantle);
	SPECULAR=mix(.16,.42,wet);
	compact_snow(world,mantle,mat3(VIEW_MATRIX),ALBEDO,NORMAL);
}
