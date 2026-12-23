shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://wet_stone_rings.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
uniform sampler2D stone_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_cover : filter_linear, repeat_disable;
uniform bool fitted=false;
uniform bool carved=false;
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

void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(shrine_weather.y>.25 && on_snow_track(world_pos)){
        float upward_face=smoothstep(.45,.92,(MODEL_NORMAL_MATRIX*NORMAL).y);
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
	vec3 base=texture(stone_colour,UV).rgb;
	vec4 finish=texture(stone_surface,UV);
	float code=floor(UV2.x);
	float lot=fract(mod(code,16.)*.618034+.17);
	vec2 face_uv=clamp((vec2(fract(UV2.x),UV2.y)-.025)/.95,0.,1.);
	float edge=edge_distance(face_uv,world_pos);
	vec2 ground=vec2(world_pos.x,-world_pos.z);
	float damp_field=stone_patch(ground*.72+world_pos.y*.39);
	float grain=stone_patch(ground*2.3+vec2(.65,-.45)*world_pos.y);
	float tone=mix(.85,1.14,lot);
	vec3 col=base*mix(vec3(.93,.977,1.03),vec3(1.058,1.011,.935),lot)*tone;
	float rough=carved?mix(.66,.82,smoothstep(.42,.85,finish.a)):clamp(finish.a,.60,.82);
	float moisture=(1.-smoothstep(.05,.31,face_uv.y))*(1.-smoothstep(.24,.76,upward));
	float facet=1.-smoothstep(.015,.071,edge);
	float worn=0.;
	float recess=0.;
	if(fitted){
		float joint=(1.-smoothstep(.0025,.018+.006*grain,edge))*(.25+.64*damp_field);
		float lip=facet*(1.-joint);
		worn=upward*float(travelled)*(1.-smoothstep(.55,2.18,abs(world_pos.x)))*(.50+.42*grain);
		col*=1.-joint*.26;
		col=mix(col,col*vec3(1.108,1.088,1.062),lip*.35+worn*.045);
		float polished=max(smoothstep(.38,.88,worn),smoothstep(.18,.97,lip));
		// Hand-dressed risers retain a shallow, broken tooling pattern. Its contrast falls away with distance.
		float tool_axis=world_pos.x*183.+world_pos.y*28.+2.6*sin(world_pos.x*8.+lot*6.);
		float tool=(.5+.5*cos(tool_axis))*smoothstep(.31,.68,grain)*(.43+.57*finish.a);
		tool*=1.-smoothstep(.6,2.3,fwidth(tool_axis));
		float foot_joint=(1.-smoothstep(.008,.048,edge))*smoothstep(.90,1.64,abs(world_pos.x));
		float silt=foot_joint*smoothstep(.43,.75,.59*grain+.41*damp_field)*upward;
		col=mix(col,col*vec3(.69,.76,.61)+vec3(.008,.008,.003),silt*.45);
		col*=1.-.093*tool*float(travelled)*(1.-upward);
		float satin=mix(.62,.56,max(worn,lip));
		rough=mix(clamp(rough+.022*(1.-upward),.60,.82),satin,polished);
		recess=joint*.31;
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
	if(carved || moss_cap){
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
		col*=clamp(.79+1.20*value,.81,1.22);
		finish.rg=mix(finish.rg,detail.rg,.29);
		rough=clamp(rough+.12*(detail.b-.5),.57,.84);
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
	float wet=shrine_weather.x*exposed;
	if(wet>0. && upward>.92)NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.));
	// Rain collects in connected shallow depressions, with a broken meniscus at the joints.
	float basin=.73*damp_field+.27*grain+.06*(finish.a-.5);
	float puddle=smoothstep(.36,.74,basin)*smoothstep(.91,.985,upward)*(.32+.68*max(worn,float(travelled)*.86));
	puddle*=smoothstep(.003,.024,edge);
	col*=1.-wet*(.23+.16*finish.a);
	rough=mix(clamp(rough,.76,.91),mix(mix(.42,.155,upward),.067,puddle),wet*(.46+.54*upward));
	float snow=shrine_weather.y*exposed*smoothstep(.16,.79,upward);
	float mantle=smoothstep(damp_field*.62,damp_field*.62+.37,snow);
	if(gathers_petals && upward>.60){
		vec4 petals=litter_at(world_pos,CAMERA_POSITION_WORLD,wet,false);
		float on_stone=petals.a*smoothstep(.60,.95,upward);
		col=mix(col,petals.rgb,on_stone);
		rough=mix(rough,.77-.13*wet,on_stone);
		puddle*=1.-.78*on_stone;
	}
	vec3 undisturbed=NORMAL;
	vec3 ring=vec3(0.);
	if(upward>.90 && exposed>.5 && puddle>.15 && wet>.01 && shrine_weather.z>.02){
		ring=rain_impact(ground,TIME,shrine_weather.z*exposed*smoothstep(.15,.86,puddle),length(VERTEX));
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ring.x,0.,-ring.y)*.39);
		rough=mix(rough,.125,ring.z*.28);
	}
	ALBEDO=mix(col*cinema_cloud(world_pos,TIME),vec3(.70,.79,.85)*(.91+.09*damp_field),mantle*.94);
	NORMAL_MAP=finish.rgb;
	NORMAL_MAP_DEPTH=(realistic_mix>.5?(carved?.40:.255):(carved?.26:.22))*(1.-.66*mantle)*(1.-.49*puddle*wet);
	float rim=max(1.-smoothstep(.006,.052,edge),smoothstep(.55,1.91,abs(world_pos.x)+.13*(grain-.5)));
	float wear=mix(.50+.06*grain,.86+.06*damp_field,rim);
	rough=mix(rough,wear,smoothstep(.92,.99,upward)*(1.-smoothstep(.0,.24,wet)));
	ROUGHNESS=mix(rough,.88,mantle);
	SPECULAR=mix(.16,.48,wet);
	if(puddle_view_weight>.001 && reflected<.5 && wet>.01 && puddle>.01){
		vec4 reflected_point=puddle_project*vec4(world_pos,1.);
		vec2 uv=reflected_point.xy/max(.001,reflected_point.w)*vec2(.5,-.5)+.5;
		vec2 boundary=min(uv,1.-uv);
		float valid=smoothstep(.003,.060,min(boundary.x,boundary.y))*step(.001,reflected_point.w);
		vec3 flat_view_n=upward>.92 ? normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)) : undisturbed;
		float fresnel=0.02+0.86*pow(1.0-max(dot(flat_view_n,VIEW),0.0),3.2);
		float reflection=puddle_view_weight*wet*puddle*valid*fresnel*(1.-mantle);
		vec2 drift=(finish.rg-.5)*.011+ring.xy*.014;
		vec3 scenery=filtered_puddle(puddle_view,clamp(uv+drift,.001,.999));
		ALBEDO*=1.-reflection;EMISSION=scenery*reflection*.91;
	}
	AO=1.-recess*(1.-mantle);
	AO_LIGHT_AFFECT=.32;
	compact_snow(world_pos,mantle,mat3(VIEW_MATRIX),ALBEDO,NORMAL);
}
