shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://walk_detail.gdshaderinc"
global uniform vec2 kozue_art;
instance uniform float kozue_foot : instance_index(13) = 0.;
global uniform sampler2D ko_andesite_normal : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform sampler2D ko_andesite_ao : filter_linear_mipmap_anisotropic,repeat_enable;

#include "res://surface_relief.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
#include "res://wet_stone_rings.gdshaderinc"
uniform sampler2D stone_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_cover : filter_linear, repeat_disable;
uniform bool fitted=false;
uniform int stair_kind=0;
global uniform vec3 courtyard_fill;
global uniform float nte_noon_mix;
uniform bool stone_lamp=false;
#include "res://water_light.gdshaderinc"
uniform float hall_relief=0.;
uniform bool carved=false;
uniform bool lamp_grain=false;
global uniform vec4 omote_art;
uniform bool shrine_carving=false;
uniform bool gathers_petals=false;
uniform bool moss_cap=false;
uniform bool travelled=false;
uniform sampler2D puddle_view : filter_linear,repeat_disable;
uniform mat4 puddle_project;
uniform float puddle_view_weight=0.;

global uniform float shrine_waterline;
global uniform float river_clip;
#include "res://sakura_litter.gdshaderinc"
global uniform float realistic_mix;
uniform sampler2D mineral_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mineral_detail : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
#include "res://snow_furrow.gdshaderinc"
varying vec3 world_pos;
varying float upward;
#include "res://puddle_filter.gdshaderinc"
varying flat float reflected;

#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float v_up=smoothstep(.45,.92,(MODEL_NORMAL_MATRIX*NORMAL).y);
	if(shrine_weather.y>.05 && stair_kind>0 && v_up>.01){
		float cushion=(.018+.010*(.5+.5*sin(world_pos.x*2.9+world_pos.z*3.4)))*v_up*smoothstep(.05,.65,shrine_weather.y);
		VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,cushion,0.);
	}
    if(shrine_weather.y>.25 && on_snow_track(world_pos)){
        float upward_face=v_up;
        float offset=snow_profile(snow_section(world_pos))*upward_face*shrine_weather.y;
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,offset,0.);
    }
	upward=clamp(normalize(MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
	reflected=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}

float stone_patch(vec2 p){
	vec2 i=floor(p),s=fract(p);
	s=s*s*(3.-2.*s);
	vec4 h=fract(sin(dot(i,vec2(127.1,311.7))+vec4(0.,127.1,311.7,438.8))*43758.5453);
	return mix(mix(h.x,h.y,s.x),mix(h.z,h.w,s.x),s.y);
}

// Convert face coordinates into distances so a 10 mm joint stays 10 mm on both a narrow tread and a large slab.
float edge_distance(vec2 face_uv,vec3 position){
	vec3 px=dFdx(position),py=dFdy(position);
	vec3 area=cross(px,py);
	float footprint=max(length(area),1.e-10);
	vec3 n=area/footprint;
	vec3 du=(cross(py,n)*dFdx(face_uv.x)+cross(n,px)*dFdy(face_uv.x))/footprint;
	vec3 dv=(cross(py,n)*dFdx(face_uv.y)+cross(n,px)*dFdy(face_uv.y))/footprint;
	vec2 dist=max(vec2(0.),min(face_uv,1.-face_uv))/max(vec2(.025),vec2(length(du),length(dv)));
	return min(dist.x,dist.y);
}

void fragment(){
	if(reflected>.5 && world_pos.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec2 ink_uv=UV;
	vec3 base=texture(stone_colour,ink_uv).rgb;
	vec4 finish=texture(stone_surface,ink_uv);
	float code=floor(UV2.x);
	float lot=fract(mod(code,16.)*.618034+.17);
	vec2 face_uv=clamp((vec2(fract(UV2.x),UV2.y)-.025)/.95,0.,1.);
	float edge=edge_distance(face_uv,world_pos);
	vec2 ground=vec2(world_pos.x,-world_pos.z);
	float damp_field=stone_patch(ground*.72+world_pos.y*.39);
	float grain=stone_patch(ground*2.3+vec2(.65,-.45)*world_pos.y);
	float tone=mix(.85,1.14,lot);
	if(lamp_grain){
		vec3 soft_grain=textureLod(stone_colour,ink_uv,max(3.5,textureQueryLod(stone_colour,ink_uv).x)).rgb;
		base=mix(soft_grain,base,.6);
	}
	vec3 col=base*mix(vec3(.93,.977,1.03),vec3(1.058,1.011,.935),lot)*tone;
	float rough=carved?mix(.66,.82,smoothstep(.42,.85,finish.a)):clamp(finish.a,.60,.82);
	float moisture=(1.-smoothstep(.05,.31,face_uv.y))*(1.-smoothstep(.24,.76,upward));
	float facet=1.-smoothstep(.015,.071,edge);
	float worn=0.;
	float recess=0.;
	if(fitted){
		float joint=(1.-smoothstep(.0025,.020+.007*grain,edge))*(.30+.65*damp_field);
		float lip=facet*(1.-joint);
		worn=upward*float(travelled)*(1.-smoothstep(.55,2.18,abs(world_pos.x)))*(.50+.42*grain);
		col*=1.-joint*.33;
		col=mix(col,col*vec3(1.125,1.102,1.072),lip*.44+worn*.045);
		float polished=max(smoothstep(.38,.88,worn),smoothstep(.18,.97,lip));
		// Hand-dressed risers retain a shallow, broken tooling pattern. Its contrast falls away with distance.
		float tool_axis=world_pos.x*183.+world_pos.y*28.+2.6*sin(world_pos.x*8.+lot*6.);
		float tool=(.5+.5*cos(tool_axis))*smoothstep(.31,.68,grain)*(.43+.57*finish.a);
		tool*=1.-smoothstep(.6,2.3,fwidth(tool_axis));
		col*=1.-.093*tool*float(travelled)*(1.-upward);
		float foot_joint=(1.-smoothstep(.008,.052,edge))*smoothstep(.90,1.64,abs(world_pos.x));
		float silt=foot_joint*smoothstep(.43,.75,.59*grain+.41*damp_field)*upward;
		col=mix(col,col*vec3(.69,.76,.61)+vec3(.008,.008,.003),silt*.48);
		// Isotropic natural granite mottling inside each slab (zero directional stripes).
		float bed=.62*stone_patch(ground*1.45+lot*17.)+.38*stone_patch(ground*3.15-lot*9.);
		float mineral_cloud=smoothstep(.20,.82,bed)*(.55+.45*damp_field);
		col*=1.-upward*float(travelled)*(.12*(1.-mineral_cloud));
		float satin=mix(.62,.56,max(worn,lip));
		rough=mix(clamp(rough+.022*(1.-upward),.60,.82),satin,polished);
		recess=joint*.25;
		if(code>=16. && upward<.45){
			vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
			float along=abs(wn.x)>abs(wn.z)?world_pos.z:world_pos.x;
			float row=(world_pos.y+.06)/.31;
			float perp=abs(fract(row+.5)-.5)*.31;
			float course=along/1.12+floor(row)*.5;
			float end=abs(fract(course+.5)-.5)*1.12;
			float gap=1.-smoothstep(.004,.015,min(perp,end));
			col*=1.-gap*.36;rough+=.08*gap;recess=max(recess,gap*.21);
		}
	}
	float patina=moisture*(.24+.58*damp_field);
	if((carved || moss_cap) && stair_kind!=2){
		float flecks=smoothstep(.49,.72,.63*damp_field+.37*grain);
		float moss=moss_cap?(.19+.68*smoothstep(.26,.75,.64*damp_field+.36*finish.a)):(.145*flecks*(.30+.70*upward));
		col=mix(col,col*vec3(.60,.79,.48)+vec3(.011,.018,.005),moss);
		col*=1.-patina*.19;
		rough+=.032*moss+.016*patina;
	}
	rough=clamp(rough,.56,.82);
	if(carved && !fitted && code>=24. && world_pos.y<.889){
		// The submerged carved wall darkens toward the floor; refracted light moves with the basin surface.
		float depth=clamp((.889-world_pos.y)/.23,0.,1.);
		float wave=sin(world_pos.x*13.+TIME*.83+sin(world_pos.z*9.-TIME*.48))+
			cos(world_pos.z*15.-TIME*.56+.61*sin(world_pos.x*6.4+TIME*.55));
		float caustic=(1.-smoothstep(.045,.37,abs(wave+.18)))*depth;
		col=col*mix(vec3(.73,.81,.78),vec3(.47,.64,.59),depth)+vec3(.012,.020,.014)*caustic;
		rough=mix(.43,.61,depth);
	}
	if(realistic_mix>.5){
		vec2 chart=UV*1.13;
		vec3 mineral=texture(mineral_base,chart).rgb;
		vec3 detail=texture(mineral_detail,chart).rgb;
		float value=dot(mineral,vec3(.21,.72,.07));
		float mineral_tone=clamp(.75+1.28*value,.77,1.25);
		col*=mix(1.,mineral_tone,lamp_grain?.60:1.);
		finish.rg=mix(finish.rg,detail.rg,.72);
		rough=clamp(rough+.14*(detail.b-.5),.56,.85);
	}
	if(shrine_carving && realistic_mix>.5){
		float skirt=(1.-smoothstep(.0,.26,COLOR.r))*COLOR.g;
		float soffit=smoothstep(.75,.99,COLOR.r)*COLOR.b;
		float join=max(skirt*.88,soffit)*(1.-.77*upward);
		float moss=join*smoothstep(.38,.71,.56*damp_field+.29*grain+.15*finish.a);
		vec3 patina=mix(col*vec3(.63,.68,.74),vec3(.078,.098,.046),moss*.85);
		col=mix(col,patina,clamp(.35*join+.54*moss,0.,.86));
		recess=max(recess,join*(.29+.12*moss));
		float tool=UV.x*214.+UV.y*17.+grain*3.3;
		float tooling=(.5+.5*cos(tool))*(1.-smoothstep(.35,2.15,fwidth(tool)));
		float pits=smoothstep(.24,.61,finish.a)*(.45+.55*grain);
		finish.rg=clamp((finish.rg-.5)*(1.13+.17*pits)+.5,.08,.92);
		col*=1.-.078*tooling*pits*(1.-upward*.66);
		rough=clamp(rough+.055*moss+.025*pits,.61,.89);
	}
	vec2 cover=texture(roof_cover,(ground+vec2(54.,84.))/vec2(108.,166.)).rg;
	float roof=dot(cover,vec2(65280.,255.)/65535.)*54.-16.;
	float exposed=smoothstep(-.44,-.025,world_pos.y-roof);
	// The open flight and both landings share a single continuous film.
	if(stair_kind>0)exposed=1.;
	float wet=shrine_weather.x*exposed;
	float guard=stair_kind==1?1.-smoothstep(.58,.96,upward):0.;
	float flank=guard*wet;
	if(stone_lamp)col*=1.-wick_line(world_pos.y,world_pos.xz)*(.105+.08*wet);
	if(carved && abs(world_pos.x+9.)<1.15 && abs(world_pos.z-.82)<.88 && world_pos.y<.889)
		col+=net_light(world_pos,TIME,shrine_weather)*vec3(.036,.047,.038)*smoothstep(.0,.08,.889-world_pos.y);
	// Rain collects in connected shallow depressions, with a broken meniscus at the joints.
	float basin=.73*damp_field+.27*grain+.06*(finish.a-.5);
	float shoulder_moss=0.;
	float sharp_rim=0.;
	if(stair_kind==2){
		float edge_aa=clamp(length(fwidth(NORMAL))*2.2,0.,1.);
		sharp_rim=max(1.-smoothstep(.008,.048,edge),smoothstep(.18,.62,edge_aa));
		sharp_rim=max(sharp_rim,1.-smoothstep(.51,.94,upward));
		col*=mix(.86,.92,grain)*vec3(1.016,1.,.983);
		if(moss_cap){
			float outer=smoothstep(2.51,2.85,abs(world_pos.x));
			float fleck=stone_patch(ground*9.4+vec2(grain,damp_field));
			float patchiness=.39*damp_field+.28*grain+.19*fleck+.14*finish.a;
			float tuft=smoothstep(.36,.69,patchiness+.155*outer+.065*facet);
			float wrack=stone_patch(ground*18.3+vec2(3.8*fleck,2.7*grain));
			float clumps=smoothstep(.38,.66,.49*patchiness+.28*fleck+.23*wrack+.085*facet);
			shoulder_moss=mix(.45,.65,clumps)+.23*outer*tuft;
			col=mix(col,vec3(.085,.118,.048)*(.64+.48*fleck+.16*grain+.18*wrack),shoulder_moss);
		}
	}
	float puddle=smoothstep(.43,.65,basin)*smoothstep(.91,.985,upward)*(.32+.68*max(worn,float(travelled)*.86));
	puddle*=smoothstep(.003,.024,edge)*(1.-.92*guard);
	if(stair_kind==2)puddle*=.57*(1.-sharp_rim)*(1.-shoulder_moss);
	col*=1.-wet*(stair_kind>0?(.23+.16*finish.a):(.21+.14*finish.a));
	vec4 micro=surface_grain(ink_uv*8.,distance(world_pos,detail_origin(CAMERA_POSITION_WORLD)));
	rough=mix(clamp(rough+.16*(micro.b-.5),.59,.91),mix(mix(.44,.158,upward),.067,puddle),wet*(.45+.55*upward));
	float snow=shrine_weather.y*(in_haiden(world_pos)?0.:exposed)*smoothstep(.16,.79,upward);
	float mantle=smoothstep(damp_field*.62,damp_field*.62+.37,snow);
	float riser_lip_shadow=0.;
	if(stair_kind>0 && shrine_weather.y>.02){
		float sf=smoothstep(.04,.52,shrine_weather.y)*exposed;
		// Full thick winter snow blanket across ALL 60 treads & curbs from bottom to top.
		float tread_snow=smoothstep(.25,.72,upward)*sf;
		// Overhanging drifted snow lip + lower joint drift + frosted rime on vertical risers
		// so looking UP the 60 stairs shows continuous snow coverage while preserving crisp step edges!
		float riser_mask=(1.-smoothstep(.35,.78,upward))*sf;
		float wave=sin(world_pos.x*2.6+world_pos.z*3.1+lot*5.2)*.075+(damp_field-.5)*.18+(grain-.5)*.08;
		float top_lip=smoothstep(.42+wave,.68+wave,face_uv.y);
		float bot_bank=1.-smoothstep(.16-wave*.6,.42-wave*.6,face_uv.y);
		float mid_rime=(.74+.18*damp_field)*(1.-.18*smoothstep(.30,.58,face_uv.y));
		float riser_snow=riser_mask*max(max(top_lip*.96,bot_bank*.90),mid_rime);
		// Subtle cool crease just under the overhanging snow lip keeps every step clearly sculpted.
		riser_lip_shadow=riser_mask*smoothstep(.26+wave,.44+wave,face_uv.y)*(1.-smoothstep(.46+wave,.64+wave,face_uv.y));
		mantle=max(mantle,max(tread_snow*.99,riser_snow));
	}
	if(gathers_petals && upward>.60){
		vec4 petals=litter_at(world_pos,detail_origin(CAMERA_POSITION_WORLD),wet,false);
		float on_stone=petals.a*smoothstep(.60,.95,upward);
		col=mix(col,petals.rgb,on_stone);
		rough=mix(rough,.77-.13*wet,on_stone);
		puddle*=1.-.78*on_stone;
	}
	vec3 undisturbed=NORMAL;
	vec3 ring=vec3(0.);
	if(upward>.90 && exposed>.5 && puddle>.15 && wet>.01 && shrine_weather.z>.02){
		ring=rain_impact(ground,TIME,shrine_weather.z*exposed*smoothstep(.15,.86,puddle),distance(world_pos,detail_origin(CAMERA_POSITION_WORLD)));
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ring.x,0.,-ring.y)*.39);
		rough=mix(rough,.125,ring.z*.28);
	}
	vec3 snow_albedo=stair_kind>0?mix(vec3(.77,.84,.90),vec3(.64,.74,.84),riser_lip_shadow*.72)*(.94+.06*damp_field):vec3(.74,.82,.88)*(.92+.08*damp_field);
	ALBEDO=mix(col*cinema_cloud(world_pos,TIME),snow_albedo,mantle*(stair_kind>0?.98:.95));
	float seam_depth=1.-smoothstep(.001,.018,edge);
	float lip_light=smoothstep(.002,.009,edge)*(1.-smoothstep(.010,.029,edge));
	recess=clamp(recess+hall_relief*(.24*seam_depth+.065*(1.-finish.a)),0.,.83);
	ALBEDO*=1.+hall_relief*(.055*lip_light-.06*seam_depth)*(1.-wet);
	NORMAL_MAP=vec3(finish.rg+(micro.rg-.5)*.64*(1.-wet*puddle),finish.b);
	NORMAL_MAP_DEPTH=(realistic_mix>.5?(carved?.48:.45):(carved?.28:.26))*(1.+.27*hall_relief)*(1.-.66*mantle)*(1.-.49*puddle*wet);
	if(lamp_grain)NORMAL_MAP_DEPTH*=.60;
	if(stair_kind==1){
		float rim=max(1.-smoothstep(.004,.043,edge),smoothstep(.55,2.04,abs(world_pos.x)+.11*(grain-.5)));
		float worn_rough=mix(.50+.06*grain,.86+.06*damp_field,rim);
		rough=mix(rough,worn_rough,smoothstep(.90,.99,upward)*(1.-smoothstep(.0,.28,wet)));
		// Balance the wet grazing return with range without changing the dry stone or impact normals.
		float distance_tint=smoothstep(4.,36.,distance(world_pos,detail_origin(CAMERA_POSITION_WORLD)));
		rough=mix(rough,max(rough,.108+.066*distance_tint),wet*.58);
	}
	NORMAL_MAP_DEPTH*=1.-.68*flank;
	ROUGHNESS=mix(mix(rough,max(.56,rough),flank),.88,mantle);
	SPECULAR=mix(.16,.48,wet)*(1.-.74*flank)*(1.-float(stair_kind==1)*wet*.17*smoothstep(7.,33.,distance(world_pos,detail_origin(CAMERA_POSITION_WORLD))));
	if(stair_kind==2){
		float tuft=smoothstep(.20,.69,shoulder_moss);
		float sheen=mix(.23+.072*grain,.43+.092*damp_field,tuft);
		NORMAL_MAP.xy+=(micro.rg-.5)*.23*shoulder_moss;
		NORMAL_MAP_DEPTH*=mix(.67,.72,grain)*(1.-.68*sharp_rim);
		ROUGHNESS=mix(mix(rough,mix(sheen,.595,sharp_rim),wet),.88,mantle);
		SPECULAR=mix(.16,.48,wet)*(1.-wet*.17*smoothstep(7.,33.,distance(world_pos,detail_origin(CAMERA_POSITION_WORLD))))*mix(.71,.63,tuft)*(1.-.72*sharp_rim);
	}
	// The court bounce volume ends at z=22. Below the last covered tread
	// the sky takes over specular lighting. Match the rain film in a continuous
	// height interval between the two tread tops, never tint the granite.
	if(stair_kind==1 && wet>0.){
		float open_sky=(1.-smoothstep(-2.49,-2.295,world_pos.y))*smoothstep(20.1,21.85,world_pos.z);
		float film=wet*open_sky*smoothstep(.55,.95,upward)*(1.-mantle);
		// The exposed wet film absorbs more cold fill. Keep the reflection
		// and its normal disturbance independent of the diffuse correction.
		ALBEDO*=mix(vec3(1.),vec3(.847,.753,.615),film);
		SPECULAR*=1.-.072*film;
	}
	if(stair_kind==2 && wet>0.){
		float open_sky=(1.-smoothstep(-2.49,-2.295,world_pos.y))*smoothstep(20.1,21.85,world_pos.z);
		float film=wet*open_sky*smoothstep(.55,.95,upward)*(1.-mantle)*(1.-.55*shoulder_moss);
		ALBEDO*=mix(vec3(1.),vec3(.847,.753,.615),film);
		SPECULAR*=1.-.072*film;
	}
	// Absorb the colour step at the edge of the courtyard's baked bounce.
	// Only the upper flight and its coping. Retain the film and relief normals.
	if(stair_kind>0){
		float upper=smoothstep(13.8,16.4,world_pos.z)*(1.-smoothstep(20.0,24.5,world_pos.z));
		float rock=upper*(1.-mantle)*(1.-.77*shrine_weather.w)*(1.-.55*shoulder_moss);
		vec3 gain=mix(vec3(1.013,1.046,1.092),vec3(1.074,1.142,1.204),wet);
		ALBEDO*=mix(vec3(1.),gain,rock);
	}
	if(puddle_view_weight>.001 && reflected<.5 && wet>.01 && puddle>.01){
		vec4 reflected_point=puddle_project*vec4(world_pos,1.);
		vec2 uv=reflected_point.xy/max(.001,reflected_point.w)*vec2(.5,-.5)+.5;
		vec2 boundary=min(uv,1.-uv);
		float valid=smoothstep(.003,.060,min(boundary.x,boundary.y))*step(.001,reflected_point.w);
		vec3 flat_view_n=undisturbed;
		float fresnel=0.02+0.86*pow(1.0-max(dot(flat_view_n,VIEW),0.0),3.2);
		float reflection=puddle_view_weight*wet*puddle*valid*fresnel*(1.-mantle);
		vec2 drift=(finish.rg-.5)*.011+ring.xy*.014;
		vec3 scenery=filtered_puddle(puddle_view,clamp(uv+drift,.001,.999));
		ALBEDO*=1.-reflection;EMISSION=scenery*reflection*.91;
	}
	AO=1.-recess*(1.-mantle);
	AO_LIGHT_AFFECT=.32;
	if(kozue_foot>.5 && kozue_art.x>.5){
		// The same granite and its wet response carry through the dressed arris.
		float detail_k=(1.-smoothstep(1.5,9.,distance(world_pos,detail_origin(CAMERA_POSITION_WORLD))))*(1.-mantle);
		vec2 tool_uv=ink_uv*vec2(5.,3.);
		vec2 hammer=texture(ko_andesite_normal,tool_uv).rg-.5;
		float pit=1.-texture(ko_andesite_ao,tool_uv).r;
		NORMAL_MAP.xy+=hammer*.89*detail_k;
		ALBEDO*=1.-.37*pit*detail_k;
		ROUGHNESS=clamp(ROUGHNESS+(.02*hammer.y+.075*pit)*detail_k,.08,.99);
	}
	// At the lip of the courtyard GI volume the probes replace open-sky
	// irradiance with interior bounce. Restore a fraction of that missing
	// diffuse term, sampled from the same skylight as the court. Do not
	// re-tint the stone or affect the rain reflection or the night lamps.
	if(stair_kind>0){
		float covered=smoothstep(-2.475,-2.31,world_pos.y)*(1.-smoothstep(21.86,22.1,world_pos.z));
		float sky_loss=mix(.285,.115,smoothstep(.36,1.,nte_noon_mix));
		float daylight=(1.-shrine_weather.w)*(1.-.8*max(wet,shrine_weather.y));
		float receive=covered*daylight*(1.-mantle)*(1.-.6*shoulder_moss);
		EMISSION+=ALBEDO*courtyard_fill*(sky_loss*receive*AO*mix(.95,1.12,upward));
	}
	// Keep the real carved profile and the original granite. Restrict the
	// broader colour bands and softened grain to the court side ornaments.
	if(shrine_carving && stair_kind==0 && omote_art.y>.5 && abs(world_pos.x)>2.22 && world_pos.z<12.9 && world_pos.z> -10.){
		float kg_mix=(1.-mantle)*(1.-.55*shrine_weather.w);
		float kg_base=1.-smoothstep(-.085,.23,world_pos.y);
		float kg_y=dot(ALBEDO,vec3(.245,.67,.085));
		vec3 kg_ink=mix(ALBEDO,vec3(.996,.989,.924)*kg_y,.28);
		kg_ink=mix(kg_ink,vec3(.199,.188,.164)*mix(.88,1.08,upward),.17);
		ALBEDO=mix(ALBEDO,kg_ink*mix(vec3(1.),vec3(.71,.745,.644),kg_base),kg_mix);
		AO*=1.-kg_base*.29*kg_mix;
		NORMAL_MAP_DEPTH*=1.-.33*kg_mix;
		ROUGHNESS=mix(ROUGHNESS,.845,.20*kg_mix*(1.-wet));
		SPECULAR*=1.-.17*kg_mix;
	}
	compact_snow(world_pos,mantle,mat3(VIEW_MATRIX),ALBEDO,NORMAL);
}
