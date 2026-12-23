shader_type spatial;
global uniform vec4 hk_art;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform int kind=0;
uniform sampler2D wood : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mineral : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
varying vec3 place;
varying vec3 orientation;
void vertex(){
	vec3 v=VERTEX;
	if(kind==10){v+=NORMAL*.004;}
	place=(MODEL_MATRIX*vec4(v,1.)).xyz;
	orientation=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	VERTEX=v;
}
void fragment(){
	float up=abs(orientation.y);
	vec2 wall_uv=abs(orientation.z)>abs(orientation.x)?place.xy:place.zy;
	vec2 grain=up>.65?place.xz:wall_uv;
	vec4 grit=texture(mineral,grain*3.4);
	vec4 line=texture(fibres,grain*vec2(.81,1.54));
	float wet=shrine_weather.x;
	if(kind==0 || kind==1 || kind==8){
		bool floorwood=kind==8;
		vec2 chart=up>.65?place.xz*vec2(.31,1.69):vec2(wall_uv.y*.40,wall_uv.x*1.68);
		if(!floorwood && up<.3 && abs(orientation.z)>.7 && place.y<1.36)chart=wall_uv.yx*vec2(.43,2.14);
		vec2 ink_chart=chart;
		vec2 fibre_chart=chart*2.6;
		float plank=floor(place.z/.285);
		float bevel=0.;
		// Sample strictly inside the original scanned boards with natural grain scale (no cross-grid seams).
		if(floorwood && up>.65){
			bool interior=place.z< -14.70;
			float cross_board=interior?place.x/.313:place.z/.272;
			float along=interior?place.z:place.x;
			plank=floor(cross_board);
			float joint=min(fract(cross_board),1.-fract(cross_board));
			bevel=(1.-smoothstep(.001,.012+fwidth(cross_board)*.6,joint))*(1.-smoothstep(.025,.12,fwidth(cross_board)));
			float index=mod(floor(cross_board),8.);
			float centers[8]=float[8](.065,.181,.292,.401,.509,.612,.719,.830);
			float shift=fract(sin(plank*31.73)*437.54);
			ink_chart=vec2(centers[int(index)]+(fract(cross_board)-.5)*.084,along*1.18+shift);
			fibre_chart=vec2(cross_board*.32+shift,along*1.42+shift);
		}
		vec3 cedar=texture(wood,ink_chart).rgb;
		vec4 fibre=texture(fibres,fibre_chart);
		float tone=floorwood?(.971+.058*fract(sin(plank*15.47)*495.78)):(.94+.10*fract(sin(plank*15.47)*495.78));
		if(floorwood){
			cedar=mix(vec3(.285,.163,.092),cedar,.65)*(.99+.018*fibre.b-.055*bevel);
		}
		ALBEDO=cedar*(floorwood?vec3(.63,.53,.48):kind==0?vec3(.71,.62,.51):vec3(1.11,.91,.70))*tone;
		ROUGHNESS=floorwood?mix(.56,.74,fibre.b):mix(.53,.70,fibre.b);
		SPECULAR=floorwood?.18:.24;
		NORMAL_MAP=vec3(fibre.rg,1.);NORMAL_MAP_DEPTH=floorwood?.33:.30;
		if(hk_art.x>.5 && place.z< -9.65 && place.z> -23.2 && abs(place.x)<7.1){
			float sheen=clamp(.50+1.22*(fibre.b-.5),0.,1.);
			ALBEDO*=mix(vec3(.972,.929,.905),vec3(1.232,1.167,1.079),sheen);
			ROUGHNESS=clamp(ROUGHNESS-.131*sheen,.35,.77);
			NORMAL_MAP_DEPTH+=.107;
		}
		AO=.83+.17*fibre.a;AO_LIGHT_AFFECT=.35;
	}else if(kind==2 || kind==3){
		float worn=smoothstep(.38,.78,line.b+grit.a*.21);
		ALBEDO=kind==2?mix(vec3(.24,.117,.032),vec3(.76,.48,.138),worn):mix(vec3(.043,.040,.031),vec3(.139,.115,.081),worn);
		METALLIC=kind==2?.83:.73;ROUGHNESS=mix(.47,.26,worn)-.055*wet;
		NORMAL_MAP=vec3(grit.rg,1.);NORMAL_MAP_DEPTH=.12;
		if(hk_art.x>.5 && place.z< -9.65 && place.z> -23.2 && abs(place.x)<7.1){
			float burnish=smoothstep(.33,.66,line.b*.21+grit.b*.79);
			ALBEDO*=kind==2?vec3(1.112,1.14,1.21):vec3(.812,.889,.956);
			ROUGHNESS=clamp(ROUGHNESS+.048-.14*burnish,.19,.50);
			NORMAL_MAP_DEPTH=.224;
		}
	}else if(kind==4){
		ALBEDO=mix(vec3(.034,.044,.043),vec3(.091,.116,.122),smoothstep(1.45,2.54,place.y));
		ROUGHNESS=.245+.043*line.a;SPECULAR=.48;METALLIC=.11;
	}else if(kind==5){
		ALBEDO=mix(vec3(.126,.142,.139),vec3(.259,.245,.204),grit.b);
		ALBEDO*=1.-.26*wet;ROUGHNESS=.72-.25*wet;SPECULAR=.23;
		NORMAL_MAP=vec3(grit.rg,1.);NORMAL_MAP_DEPTH=.37;
	}else if(kind==6){
		ALBEDO=mix(vec3(.255,.153,.052),vec3(.55,.412,.198),line.b);ROUGHNESS=.86;
	}else if(kind==7){
		ALBEDO=vec3(.84,.812,.717)*(.94+.06*grit.a);ROUGHNESS=.92;BACKLIGHT=vec3(.12,.103,.074);
	}else if(kind==9){
		float foot=1.-smoothstep(.61,1.32,place.y+(grit.a-.5)*.24);
		float mineral_streak=texture(mineral,vec2(wall_uv.x*1.48,wall_uv.y*.40)).b;
		vec3 lime=mix(vec3(.55,.498,.400),vec3(.73,.677,.559),grit.b*.48+mineral_streak*.52);
		ALBEDO=mix(lime,vec3(.192,.205,.119),foot*(.38+.32*mineral_streak));
		NORMAL_MAP=vec3(grit.rg,1.);NORMAL_MAP_DEPTH=.33;ROUGHNESS=.91-.15*foot*wet;SPECULAR=.13;
		AO=.97-.18*foot;AO_LIGHT_AFFECT=.35;
	}else{
		// Harmonize standing seams with weathered temple verdigris copper (no stark tan scratch lines).
		float grain_edge=smoothstep(.45,.82,grit.a+.10*line.g);
		ALBEDO=mix(vec3(.062,.094,.076),vec3(.108,.142,.106),grain_edge)*(1.-.18*wet);
		NORMAL_MAP=vec3(grit.rg,1.);NORMAL_MAP_DEPTH=.16;METALLIC=.26;
		ROUGHNESS=mix(.68,.54,grain_edge)-.12*wet;SPECULAR=.28;
	}
}

