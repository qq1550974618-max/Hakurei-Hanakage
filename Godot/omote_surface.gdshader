shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
global uniform float petal_ground_fraction;
global uniform vec4 omote_art;
uniform vec3 pigment = vec3(.5,.3,.05);
uniform sampler2D relief_tex: hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shadow_tex: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D paper_tex: source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float rough = .54;
uniform float solid = 0.;
uniform int family = 0;
uniform bool floating = false;
uniform bool flower = false;
uniform bool low = false;
uniform bool sheltered = true;
uniform float variant = 0.;
varying vec3 wp;
varying vec3 up_wn;
float pulse(vec2 p) {
	p=fract(p*vec2(.1031,.1173));
	p+=dot(p,p.yx+19.19);
	return fract((p.x+p.y)*p.x);
}
float grain(vec2 p) {
	vec2 q=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(pulse(q),pulse(q+vec2(1.,0.)),f.x),mix(pulse(q+vec2(0.,1.)),pulse(q+1.),f.x),f.y);
}
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up_wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if(flower && !low && !floating){
		// Do not move branch origins. Wind flexes only petals and young leaves.
		float scale=(family==5?.0024:(family==7?.0048:.000));
		float flex=1.-UV.y;
		float phase=dot(wp.xz,vec2(1.41,.82))+TIME*1.69;
		VERTEX+=vec3(.6,.23,.32)*scale*flex*omote_art.z*(sin(phase)+.53*sin(phase*2.14));
	}
}
void fragment(){
	if((low || floating) && (shrine_weather.y>.056 || petal_ground_fraction<.01))discard;
	vec3 color=pigment;
	float ao=1.,rain=shrine_weather.x*(sheltered?.06:1.);
	float glint=.28;
	float softness=rough;
	float metal=solid;
	vec2 uv=UV;
	vec3 relief=vec3(.5,.5,1.);
	float bump=0.;
	vec3 through=vec3(0.);
	if(family==1){
		// Work-hardened edges, recesses hold a little verdigris.
		relief=texture(relief_tex,uv).xyz;
		float well=texture(shadow_tex,uv).r;
		float satin=grain(uv*6.+variant);
		float cut=clamp((1.-well)*1.9+length(relief.xy-.5)*.96,0.,1.);
		color*=mix(.78,1.092,satin)*(.91+.134*well);
		color=mix(color,mix(vec3(.024,.098,.081),color*.54,.74),cut*(.28+.19*variant));
		bump=.52;
		softness=clamp(rough+.07*(1.-satin)+.086*cut,.21,.73);
		ao=mix(.88,1.,well);
		glint=.46;
	}else if(family==2){
		relief=texture(relief_tex,uv).xyz;
		ao=mix(.78,1.,texture(shadow_tex,uv).r);
		color*=.91+.135*ao;
		bump=.94;
		glint=.32;
		through=color*.142;
		RIM=.15;RIM_TINT=.76;
	}else if(family==3 || family==4){
		// Sawn cedar, then concentric growth lines in the turned maple.
		vec2 tree_uv=family==4?vec2(uv.y,uv.x):uv;
		float g=grain(tree_uv*vec2(11.,3.)+variant);
		float heart=grain(tree_uv*vec2(38.,3.9)+vec2(.91*g,variant));
		float line=sin((tree_uv.x+.037*g+.008*heart)*196.6);
		float retain=1.-smoothstep(.4,1.84,fwidth(tree_uv.x)*108.);
		color*=vec3(.91,.86,.83)+(.072+.052*heart)*vec3(1.,1.22,1.37)+(.12*g-.06+.062*line*retain);
		softness=rough+.10*(heart-.47);
		relief=vec3(.5+.11*(heart-.46),.5+.037*line*retain,1.);
		bump=.45;
	}else if(family==5){
		float s=clamp(1.-uv.y,0.,1.);
		float x=abs(uv.x*2.-1.);
		float notch=1.-smoothstep(.00,.09,x);
		float fine=cos(uv.x*20.+.31*sin(s*5.));
		float edge=smoothstep(.22,.96,s);
		vec3 petal=mix(color*vec3(1.,.48,.59),color*vec3(1.,1.02,.99),edge);
		color=petal*(.93+.042*x+.034*fine+.036*notch);
		color+=vec3(.044,.012,.004)*(1.-s);
		glint=.21;
		through=color*(low?.12:.42);
		softness=mix(floating?.35:.64,.43,rain);
		ao=.74+.26*edge;
		if(!low){
			vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
			vec3 shaped=normalize(mix(n,vec3(0.,1.,0.),.25));
			NORMAL=normalize((VIEW_MATRIX*vec4(shaped,0.)).xyz);
		}
	}else if(family==6){
		vec4 brush=texture(paper_tex,uv);
		color=brush.rgb*vec3(1.,.94,.84)*(.965+.051*grain(uv*vec2(217.,2541.)));
		float edge=smoothstep(.078,.21,brush.r);
		color*=mix(.86,1.,edge);
		softness=mix(.57,.81,edge);
		glint=.21;
	}else if(family==7){
		color*=vec3(.71,.59,.51)+vec3(.42,.46,.49)*(1.-uv.y);
		color+=vec3(.154,.079,.018)*(1.-smoothstep(.0,.045,abs(uv.x-.5)));
		through=color*.35;
	}else if(family==8 || family==9){
		// Woven indigo, paired seigaiha overweave and softly lit silk couching.
		bool gold=family==9;
		vec2 yarn=uv*(gold?vec2(2.,.28):vec2(24.,6.));
		relief=texture(relief_tex,yarn).rgb;
		bump=gold?.62:.81;
		vec2 woven=uv*vec2(16.,3.6);
		float pattern=0.;
		for(int i=0;i<2;i++){
			vec2 cell=fract(woven+vec2(float(i)*.5))-.5;
			float rr=length(cell);
			float stitch=1.-smoothstep(.009,.043,abs(fract(rr*7.18+.48)-.5)*.16);
			pattern=max(pattern,stitch*(1.-smoothstep(.449,.486,rr))*smoothstep(-.02,.05,cell.y));
		}
		float thread=1.-smoothstep(.066,.49,max(fwidth(woven.x),fwidth(woven.y)));
		color*=1.+(pattern-.21)*thread*(gold?.079:.285);
		color+=gold?vec3(.058,.030,.008):vec3(.005,.007,.019);
		through=color*.19;
		glint=gold?.38:.225;
		EMISSION=color*(gold?.048:.058)*(1.-.56*shrine_weather.w);
		RIM=.121;RIM_TINT=.48;
	}else if(family==10){
		vec2 q=2.*uv-1.;
		float fibers=grain(uv*vec2(68.,178.));
		float lumen=.89-.286*dot(q,q)+.114*fibers;
		float late=shrine_weather.w;
		float night_light=.208+late*1.685+shrine_weather.x*.167;
		color*=.55+.16*fibers;
		EMISSION=vec3(1.,.632,.287)*lumen*night_light;
		through=vec3(.40,.25,.11);
		glint=.13;
	}else if(family==12){
		// Paper takes on a warm hue in transmitted light at the fold.
		float fold=pow(abs(uv.x-.5)*2.,2.);
		float sliver=abs(fract(uv.y*10.+.5)-.5);
		float valley=smoothstep(.01,.29,sliver);
		float fiber=grain(uv*vec2(86.,517.));
		color*=vec3(.874,.836,.826)+.108*valley+.035*fiber+.022*fold;
		through=color*.241;
		bump=.125;
		relief=texture(relief_tex,uv*vec2(3.,13.)).rgb;
		ao=.83+.17*valley;
		glint=.142;
		softness=.843;
	}
	if(flower && !low && !floating){
		float snow=shrine_weather.y;
		float coat=smoothstep(.10,.86,snow)*(.25+.70*smoothstep(-.26,.85,up_wn.y));
		color=mix(color,vec3(.78,.855,.952),coat);
		softness=mix(softness,.86,coat);
		through*=1.-coat;
	}
	ALBEDO=color*(1.-rain*.088);
	ROUGHNESS=clamp(softness-.151*rain,.16,.96);
	METALLIC=metal;
	SPECULAR=glint;
	NORMAL_MAP=relief;
	NORMAL_MAP_DEPTH=bump;
	AO=ao;
	AO_LIGHT_AFFECT=.46;
	BACKLIGHT=through;
}
