shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_cover : filter_linear, repeat_disable;
uniform bool fitted=false;
uniform bool carved=false;
uniform bool moss_cap=false;
uniform bool travelled=false;
uniform sampler2D puddle_view : filter_linear,repeat_disable;
uniform mat4 puddle_project;
uniform float puddle_view_weight=0.;

global uniform float shrine_waterline;
global uniform float river_clip;
global uniform vec4 shrine_weather;
varying vec3 world_pos;
varying float upward;
varying flat float reflected;

#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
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
		float satin=mix(.62,.56,max(worn,lip));
		rough=mix(clamp(rough+.022*(1.-upward),.60,.82),satin,polished);
		recess=joint*.16;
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
	vec2 cover=texture(roof_cover,(ground+vec2(54.,84.))/vec2(108.,166.)).rg;
	float roof=dot(cover,vec2(65280.,255.)/65535.)*54.-16.;
	float exposed=smoothstep(-.44,-.025,world_pos.y-roof);
	float wet=shrine_weather.x*exposed;
	// Rain collects in connected shallow depressions, with a broken meniscus at the joints.
	float basin=.73*damp_field+.27*grain+.06*(finish.a-.5);
	float puddle=smoothstep(.43,.65,basin)*smoothstep(.91,.985,upward)*(.32+.68*max(worn,float(travelled)*.86));
	puddle*=smoothstep(.003,.024,edge);
	col*=1.-wet*(.23+.16*finish.a);
	rough=mix(clamp(rough,.76,.91),mix(.44,.105,puddle),wet*(.46+.54*upward));
	float snow=shrine_weather.y*(in_haiden(world_pos)?0.:exposed)*smoothstep(.16,.79,upward);
	float mantle=smoothstep(damp_field*.42,damp_field*.42+.28,snow);
	float h_crease=0.;
	if(shrine_weather.y>.02 && exposed>.05 && !in_haiden(world_pos)){
		float sf=smoothstep(.04,.55,shrine_weather.y)*exposed;
		float riser_m=(1.-smoothstep(.35,.78,upward))*sf;
		float w=sin(world_pos.x*2.9+lot*4.1)*.07+(damp_field-.5)*.16;
		float lip=smoothstep(.45+w,.72+w,face_uv.y);
		float bank=1.-smoothstep(.15-w*.5,.38-w*.5,face_uv.y);
		mantle=max(mantle,max(smoothstep(.25,.72,upward)*sf*.98,riser_m*max(max(lip*.94,bank*.88),.64)));
		h_crease=riser_m*smoothstep(.28+w,.46+w,face_uv.y)*(1.-smoothstep(.48+w,.66+w,face_uv.y));
	}
	vec3 s_col=mix(vec3(.77,.84,.90),vec3(.64,.74,.84),h_crease*.68)*(.94+.06*damp_field);
	ALBEDO=mix(col,s_col,mantle*.97);
	NORMAL_MAP=finish.rgb;
	NORMAL_MAP_DEPTH=(carved?.26:.22)*(1.-.66*mantle)*(1.-.49*puddle*wet);
	ROUGHNESS=mix(rough,.88,mantle);
	SPECULAR=mix(.16,.48,wet);
	if(puddle_view_weight>.001 && reflected<.5 && wet>.01 && puddle>.01){
		vec4 reflected_point=puddle_project*vec4(world_pos,1.);
		vec2 uv=reflected_point.xy/max(.001,reflected_point.w)*vec2(.5,-.5)+.5;
		vec2 boundary=min(uv,1.-uv);
		float valid=smoothstep(.003,.060,min(boundary.x,boundary.y))*step(.001,reflected_point.w);
		float grazing=1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float reflection=puddle_view_weight*wet*puddle*valid*(.11+.75*grazing*grazing)*(1.-mantle);
		vec2 drift=(finish.rg-.5)*.011+vec2(sin(ground.y*24.+TIME*5.),cos(ground.x*22.-TIME*4.))*.00052*shrine_weather.z;
		vec3 scenery=texture(puddle_view,clamp(uv+drift,.001,.999)).rgb;
		ALBEDO*=1.-reflection;EMISSION=scenery*reflection*.91;
	}
	AO=1.-recess*(1.-mantle);
	AO_LIGHT_AFFECT=.32;
}
