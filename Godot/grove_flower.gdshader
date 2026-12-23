shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode cull_disabled,diffuse_burley;
global uniform vec2 kozue_art;

#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
uniform sampler2D micro : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cavity : filter_linear_mipmap_anisotropic,repeat_disable;
#include "res://field_distance.gdshaderinc"
uniform bool horizon=false;
varying flat float hide_clump;
varying vec3 plant_n;
varying float light_mix;
varying float inner;
varying float strain;
varying flat vec3 tint;
varying float golden;
varying float stem;
void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float d=distance(detail_origin(CAMERA_POSITION_WORLD),center);
	vec2 base=vec2(UV2.x-.5,UV2.y-.5);
	vec3 root=(MODEL_MATRIX*vec4(base.x,0.,base.y,1.)).xyz;
	float seed=INSTANCE_CUSTOM.b;
	bool flowers=INSTANCE_CUSTOM.r>.5;
	float end=flowers && hk_art.y>.5?last_flower_lod(seed):last_grass_lod(seed);
	bool distant=d>=end;
	hide_clump=(horizon!=distant || (horizon && d>=end_of_field(seed,INSTANCE_CUSTOM.a)))?1.:0.;
	// A rejected instance is discarded in both passes. Skip the contact texture,
	// wind, lighting and normal transforms for the invisible copy.
	if(hide_clump<.5){
		float h=max(0.,VERTEX.y);
		vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		float weight=smoothstep(-.025,.58,h);
		if(INSTANCE_CUSTOM.r<.5)weight=smoothstep(-.015,.31,h);
		vec4 push=flower_furrow(root);
		vec4 brush=skirt_push(wp);
		vec2 flutter=cluster_breeze(root.xz,INSTANCE_CUSTOM.b,TIME);
		if(hk_fx.w>.5){
	        vec2 move=vec2(.79,.61);
	        float crest=dot(root.xz,move)*.88-TIME*1.83;
	        float broad=sin(crest+.46*sin(dot(root.xz,vec2(.22,-.51))+.68*TIME));
	        float lobe=smoothstep(-.78,.83,broad);
	        flutter+=move*(.135*lobe+.052*sin(crest*1.9+3.*INSTANCE_CUSTOM.b))*foliage_wind;
	    }
	    vec2 momentum=(push.xy*1.61+brush.xy*1.15+flutter*.91);
		float phi=length(momentum)*weight;
		vec3 axis=vec3(momentum.y,0.,-momentum.x)/max(length(momentum),.0001);
		vec3 dpos=wp-root;
		float c=cos(phi),s=sin(phi);
		wp=root+dpos*c+cross(axis,dpos)*s+axis*dot(axis,dpos)*(1.-c);
		VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
		vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
		float isblade=1.-step(.5,INSTANCE_CUSTOM.r);
		n=normalize(n*c+cross(axis,n)*s+axis*dot(axis,n)*(1.-c));
		vec3 skyward=normalize(vec3(n.x*.66,abs(n.y)*.7+.62,n.z*.66));
		n=normalize(mix(n,skyward,mix(.31,.78,isblade)));
		plant_n=n;
		light_mix=hill_cloud(wp.xz,TIME)*(.88+.20*INSTANCE_CUSTOM.b);
		strain=push.z;
		float kind=INSTANCE_CUSTOM.r;
		tint=vec3(.915,.104,.251);
		if(kind>1.5)tint=vec3(1.,.30,.43);
		if(kind>2.5)tint=vec3(.525,.34,.811);
		if(kind>3.5)tint=vec3(1.,.424,.17);
		if(kind>4.5)tint=vec3(.958,.899,.788);
		tint*=mix(vec3(.91,.86,.92),vec3(1.06,1.12,1.03),INSTANCE_CUSTOM.b);
		inner=clamp(h*1.95,0.,1.);
		golden=smoothstep(.65,.95,INSTANCE_CUSTOM.b);
		stem=isblade;
	}
}
void fragment(){
	if(hide_clump>.5) discard;
	vec2 island=step(vec2(.5),UV);
	float petal=(1.-island.x)*island.y;
	float pollen=island.x*(1.-island.y);
	float leaf=1.-petal-pollen;
	float rib=fract(UV.y*2.);
	float rim=rib;
	vec3 upward=mix(plant_n,vec3(0.,1.,0.),.17*leaf);
	NORMAL=normalize(mat3(VIEW_MATRIX)*upward);
	float weather=shrine_weather.x;
	vec3 foliage=COLOR.rgb*mix(vec3(.64,.75,.84),vec3(1.08,1.02,.89),inner);
	foliage=mix(foliage,foliage*vec3(1.40,1.045,.76),golden*stem*.55);
	vec3 satin=mix(tint*vec3(.72,.57,.66),mix(tint,vec3(1.0,.66,.63),.19),rim);
	satin*=.77+.32*COLOR.r;
	if(hk_art.y>.5){
        vec2 st=fract(2.*UV);
        float lip=(1.-smoothstep(.038,.189,st.y))*petal;
        float throat=smoothstep(.57,.985,st.y)*petal;
        float stitch=(.5+.5*cos(st.x*43.+sin(st.y*8.)))*(1.-smoothstep(.009,.092,fwidth(st.x)));
        satin=mix(satin,tint*vec3(.983,.62,.667),throat*.42);
        satin*=.955+.114*stitch+.058*COLOR.g;
        satin+=vec3(.095,.071,.067)*lip;
        foliage*=mix(vec3(.80,.857,.91),vec3(1.077,1.029,.967),inner);
    }
    vec3 base=1.26*foliage*leaf+satin*petal+COLOR.rgb*pollen;
	float ao=texture(cavity,UV).r;
	float dist=distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD));
	base*=hill_tint(light_mix)*light_mix*(1.-.085*strain);
	ALBEDO=base*(1.-.145*weather)*(.73+.27*ao);
	AO=clamp((1.-(1.-ao)*2.35)*(.73+.27*inner),.56,1.);
	AO_LIGHT_AFFECT=.47;
	NORMAL_MAP=texture(micro,UV).rgb;
	NORMAL_MAP_DEPTH=(.39+.035*leaf)*(1.-smoothstep(4.,16.,dist));
	ROUGHNESS=mix(.86,.675,petal)-.079*weather;
	SPECULAR=mix(.085,.135,petal)*(1.-.25*weather);
	BACKLIGHT=base*(.36+.17*inner+.16*petal);
	if(hk_art.y>.5){
        float relief=1.-smoothstep(1.2,9.5,dist);
        NORMAL_MAP_DEPTH+=.26*relief;
		// Retain the sculpted petal and leaf masks on the same Cycles atlas.
		vec2 param=fract(UV*2.);
		float ko=kozue_art.y*relief*(1.-shrine_weather.y);
		float fold=1.-smoothstep(.024,.15,abs(param.x-.5));
		float cupped=smoothstep(.63,.98,param.y);
		float rimlight=(1.-smoothstep(.0,.175,param.y))*petal;
		ALBEDO*=1.+ko*(.034*fold*leaf+.037*rimlight-.052*cupped*petal-.047*(1.-ao));
		NORMAL_MAP_DEPTH+=ko*(.09*leaf+.112*petal);
		BACKLIGHT*=1.+ko*(.074*rimlight+.048*leaf*fold);
        AO*=mix(1.,.83+.17*ao,relief);
        BACKLIGHT*=1.+.154*petal;
        ROUGHNESS-=relief*(.06*leaf+.12*petal);
    }
    if(hk_fx.w>.5){
        // Anisotropic dew is confined to fine veins and oblique margins, with a soft footprint.
        vec2 u=fract(2.*UV);
        vec2 q=(u-vec2(.26+.46*golden,.169+.136*golden))*vec2(1.,1.72);
        float dd=max(.014,.65*length(fwidth(q)));
        float water=(1.-smoothstep(.029-dd,.062+dd,length(q)))*(1.-smoothstep(.045,.135,dd));
        float tilt=1.-abs(dot(NORMAL,VIEW));
        float dew=water*smoothstep(.22,.85,inner)*(.46+.54*tilt)*(.64+.32*weather)*(1.-shrine_weather.y)*(1.-.78*shrine_weather.w);
        SPECULAR=mix(SPECULAR,.36,dew);
        ROUGHNESS=mix(ROUGHNESS,.18,dew);
        ALBEDO+=vec3(.057,.093,.106)*dew;
    }
    ALBEDO=mix(ALBEDO,vec3(.737,.811,.88),shrine_weather.y*(.73+.19*inner));
	BACKLIGHT*=1.-.85*shrine_weather.y;
}