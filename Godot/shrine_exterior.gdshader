shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cover : filter_linear, repeat_disable;
// Sawn cedar, smoked timber, burnished timber, lacquer, copper roof, aged roof, straw.
uniform int family=0;
uniform float straw_tone=1.;
uniform sampler2D joinery_contact : filter_linear_mipmap,repeat_disable;
uniform bool tassels=false;
global uniform float realistic_mix;
uniform sampler2D wood_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wood_detail : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
varying vec3 world;
varying vec3 face_normal;
varying flat float mirrored;

float grain_noise(vec2 p){
	vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	vec4 h=fract(sin(dot(i,vec2(41.7,117.3))+vec4(0.,41.7,117.3,159.))*39817.23);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
vec3 relief_normal(vec3 pos,vec3 n,vec2 chart,vec2 slopes){
	vec3 px=dFdx(pos),py=dFdy(pos);
	vec2 dx=dFdx(chart),dy=dFdy(chart);
	vec3 t=cross(py,n)*dx.x+cross(n,px)*dy.x;
	vec3 b=cross(py,n)*dx.y+cross(n,px)*dy.y;
	float span=max(max(dot(t,t),dot(b,b)),1.e-14);
	return normalize(n-(slopes.x*t+slopes.y*b)*inversesqrt(span));
}
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if(tassels){
		float top=abs(world.x)>1.?3.29:3.05;
		float weight=smoothstep(.0,.30,top-world.y);
		VERTEX.x+=weight*.009*sin(TIME*1.61+world.x*2.);
		VERTEX.z+=weight*.005*cos(TIME*1.14+world.x);
	}
	face_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	mirrored=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
#include "res://surface_relief.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
#include "res://water_light.gdshaderinc"
void fragment(){
	if(mirrored>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec2 cover_uv=(vec2(world.x,-world.z)+vec2(54.,84.))/vec2(108.,166.);
	float roof_h=dot(texture(cover,cover_uv).rg,vec2(65280.,255.)/65535.)*54.-16.;
	float exposed=smoothstep(-.45,-.025,world.y-roof_h);
	float up=max(0.,face_normal.y),wet=shrine_weather.x*exposed;
	vec3 col=vec3(.1);float rough=.76;float metal=0.;float spec=.27;float socket=0.;
	if(family<=3){
		vec2 view_ray=surface_ray(UV2,VERTEX,VIEW,NORMAL);
		vec2 wood_uv=parallax_chart(finish,UV2,view_ray*.009,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)),0);
		vec4 detail=texture(finish,wood_uv);
		float value=detail.r;
		if(COLOR.r>.52){
			float ring_phase=length(UV2*vec2(1.,1.12))*188.+grain_noise(UV2*22.)*.90;
			float rings=.5+.5*cos(ring_phase);
			value=.51+.16*detail.r-.17*smoothstep(.60,.98,rings);
		}
		vec3 shade=vec3(.042,.023,.012),lit=vec3(.345,.207,.105);
		if(family==1){shade=vec3(.025,.017,.010);lit=vec3(.154,.097,.056);}
		if(family==2){shade=vec3(.056,.028,.014);lit=vec3(.317,.179,.082);}
		if(family==3){shade=vec3(.034,.010,.008);lit=vec3(.185,.054,.032);}
		col=mix(shade,lit,clamp((value-.12)*1.35,.04,1.));
		col*=.87+.27*COLOR.g;
		float weathering=grain_noise(world.xz*.76+world.y*.49)*(1.-up)*(.16+.28*(1.-COLOR.b));
		col=mix(col,vec3(dot(col,vec3(.27,.63,.10)))*vec3(.88,.89,.82),weathering);
		rough=clamp(detail.a+(family==1?.075:family==2?-.095:family==3?-.17:.025),.42,.84);
		NORMAL=relief_normal(VERTEX,NORMAL,UV2,(detail.gb-.5)*.54);
	}else if(family<=5){
		vec2 sheet=vec2(world.x,world.z+.57*world.y);
		if(abs(face_normal.x)>abs(face_normal.z)+.28){sheet=vec2(world.z,world.x+.57*world.y);}
		float row=floor(sheet.y/.36);
		vec2 local=fract(vec2(sheet.x/.78+row*.5,sheet.y/.36));
		vec2 d=min(local,1.-local)*vec2(.78,.36);
		vec2 footprint=max(fwidth(sheet),vec2(.0004));
		float lap=1.-smoothstep(.003,.012+footprint.y,d.y);
		float side=(1.-smoothstep(.002,.008+footprint.x,d.x))*.65;
		float edge=max(lap,side)*clamp(.036/max(footprint.x,footprint.y),0.,1.);
		float oxid=grain_noise(sheet*1.78)*.51+grain_noise(sheet*.43)*.49;
		float panel=grain_noise(floor(vec2(sheet.x/.78+row*.5,row))+.18);
		col=mix(vec3(.064,.075,.065),vec3(.158,.190,.146),.70*oxid+.30*panel);
		if(family==5){col*=vec3(.77,.92,.75);}
		col*=1.-.31*edge;
		float fold=smoothstep(.0005,.009,local.y*.36)*(1.-smoothstep(.010,.025+footprint.y,local.y*.36));
		col+=vec3(.021,.018,.013)*fold;
		rough=mix(.62,.81,oxid);metal=.25-.15*oxid;
		NORMAL=relief_normal(VERTEX,NORMAL,sheet,vec2((.5-step(.5,local.x))*side*.086,(.5-step(.5,local.y))*lap*.20));
	}else{
		vec2 chart=tassels?UV*vec2(.94,.88):UV*vec2(.71,.95);
		vec4 fibres=texture(finish,chart);
		float value=.86*fibres.r+.14*grain_noise(world.xz*21.+world.y*28.);
		float fray=smoothstep(.49,.83,fibres.r);
		col=mix(vec3(.185,.106,.042),vec3(.72,.48,.20),value)*mix(.91,1.07,fray)*straw_tone;
		BACKLIGHT=col*.12;
		rough=.79+.09*fibres.a;spec=.19;
		NORMAL=relief_normal(VERTEX,NORMAL,chart,(fibres.gb-.5)*.81);
	}
	if(realistic_mix>.5 && family<=3){
		vec2 chart=UV2*vec2(.82,1.13);
		chart=parallax_chart(wood_detail,chart,surface_ray(chart,VERTEX,VIEW,NORMAL)*.006,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)),2);
		vec3 cedar=texture(wood_base,chart).rgb;
		vec3 cut=texture(wood_detail,chart).rgb;
		col=col*(.77+.81*clamp(cedar,vec3(.03),vec3(.77)));
		NORMAL=relief_normal(VERTEX,NORMAL,chart,(cut.rg-.5)*.49);
		float satin=smoothstep(.32,.64,cedar.r)*(.32+.68*COLOR.g)*(1.-.64*float(COLOR.r>.52));
		rough=clamp(rough+.17*(cut.b-.5)-.081*satin,.49,.85);
		if(COLOR.a<.88){
			socket=texture(joinery_contact,UV).r;
			col*=1.-.27*socket;
			rough=mix(rough,.81,.52*socket);
		}
	}
	if(family<=3){
		vec4 fibre=surface_grain(UV2*8.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
		NORMAL=relief_normal(VERTEX,NORMAL,UV2,(fibre.rg-.5)*mix(.20,.29,hk_art.x*float(world.z< -9.65 && world.z> -23.2 && abs(world.x)<7.1)));
		if(hk_art.x>.5 && world.z< -9.65 && world.z> -23.2 && abs(world.x)<7.1){
			// Differentiate pale heartwood, end grain, and the lacquer along the low rails.
			float quartersawn=smoothstep(.19,.81,fibre.b);
			float polish=(.25+.75*COLOR.g)*smoothstep(.95,2.4,world.y)*(.62+.38*quartersawn);
			vec3 oil=family==3?vec3(1.19,1.008,.96):family==1?vec3(1.066,1.036,.991):vec3(1.126,1.049,.982);
			col*=oil*mix(.864,1.146,quartersawn);
			col*=1.-.125*socket;
			rough=clamp(rough-.114*polish+.018*socket,.34,.87);
			spec+=.051*polish;
		}
		rough+=.15*(fibre.b-.5);
	}
	col*=mix(1.,cinema_cloud(world,TIME),exposed);
	float snow=shrine_weather.y*(in_haiden(world)?0.:exposed)*smoothstep(.35,.87,up);
	if(family<=3 && up<.67){
		float sill=world.z< -11.8?.884:0.;
		float rise=world.y-sill;
		col*=1.-(.14+.09*wet)*wick_line(rise,world.xz)*smoothstep(-.05,.001,rise);
	}
	ALBEDO=mix(col*(1.-wet*.21),vec3(.71,.79,.84),snow*.90);
	if(hk_art.x>.5 && family>5 && world.z< -9.65 && world.z> -23.2 && abs(world.x)<7.1){
		float cord=clamp(dot(normalize(face_normal),normalize(CAMERA_POSITION_WORLD-world)),0.,1.);
		ALBEDO*=mix(vec3(1.11,1.084,1.026),vec3(1.),cord);
		BACKLIGHT=ALBEDO*.078;
	}
	float wet_finish=mix(max(.26,rough-.24),.080+.068*clamp(rough,0.,1.),smoothstep(.77,.99,up)*float(family<=3));
	ROUGHNESS=mix(mix(rough,wet_finish,wet),.89,snow);
	METALLIC=metal*(1.-snow);SPECULAR=mix(spec,.41,wet);
	AO=1.-.30*socket;AO_LIGHT_AFFECT=.40;
}
