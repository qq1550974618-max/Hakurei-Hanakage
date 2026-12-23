shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D scene_color : hint_screen_texture,repeat_disable,filter_linear;
uniform sampler2D scene_depth : hint_depth_texture,repeat_disable,filter_nearest;
uniform sampler2D current_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D bank_view : hint_default_black,filter_linear,repeat_disable;
uniform mat4 bank_project;
uniform float mirror_amount=0.;
uniform float wake_clock=0.;
uniform sampler2D wave_state : hint_default_black,filter_linear,repeat_disable;
uniform vec2 wave_origin;
uniform bool wave_active=false;
uniform vec4 cut_origin_axis=vec4(0.);
uniform vec3 cut_profile=vec3(0.);
vec4 bow_wave(vec2 point){
	vec2 d=point-cut_origin_axis.xy;
	float aft=-dot(d,cut_origin_axis.zw);
	vec2 cross_axis=vec2(-cut_origin_axis.w,cut_origin_axis.z);
	float side=dot(d,cross_axis), width=1.28*(.62+.36*clamp(aft,0.,5.));
	float gate=smoothstep(-.68,.0,aft)*(1.-smoothstep(1.4,5.6,aft));
	float v=side/width;
    float hollow=1./(1.+1.7*v*v+1.16*v*v*v*v);
    float sigma=.33+.096*max(0.,aft);
    float u=(side-width)/sigma, l=(side+width)/sigma;
    float right=exp(-u*u), left=exp(-l*l);
    float wall=right+left;
    float height=-min(.34,cut_profile.x)*hollow+cut_profile.y*wall;
    float cross_slope=cut_profile.x*(3.4*v+4.64*v*v*v)*hollow*hollow/width
        -2.*cut_profile.y*(u*right+l*left)/sigma;
    return vec4(height,wall*.94,cross_axis*cross_slope)*gate;
}
vec4 field_at(vec2 p){
	vec2 uv=(p-wave_origin)/52.;
	vec2 margin=min(uv,1.-uv);
	if(!wave_active || min(margin.x,margin.y)<.008)return vec4(0.);
	vec4 s=textureLod(wave_state,uv,0.);
	vec2 e=vec2(1./256.,0.);
	vec2 slope=vec2(textureLod(wave_state,uv+e,0.).r-textureLod(wave_state,uv-e,0.).r,
		textureLod(wave_state,uv+e.yx,0.).r-textureLod(wave_state,uv-e.yx,0.).r)*(256./104.);
	return vec4(s.r,s.b,slope)*smoothstep(.008,.055,min(margin.x,margin.y));
}
global uniform vec4 shrine_weather;
#include "res://cinema_cloud.gdshaderinc"
#include "res://wet_stone_rings.gdshaderinc"
global uniform vec3 garden_sun;
global uniform vec4 horizon_scatter;
varying vec3 surface;
varying vec4 wake_data;
varying vec2 field_slope;
uniform sampler2D shelf_tide : filter_linear_mipmap,repeat_disable;
varying float bathymetry;
void vertex(){
	surface=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	bathymetry=UV.x>8.?UV.x-16.:8.;
	wake_data=field_at(surface.xz);
	field_slope=wake_data.zw;
	if(cut_profile.z>0. && distance(surface.xz,cut_origin_axis.xy)<6.){
		vec4 cut=bow_wave(surface.xz);
		wake_data.x=clamp(wake_data.x*.42+cut.x,-min(.34,cut_profile.x),cut_profile.y);
		wake_data.y=max(wake_data.y,cut.y);
		wake_data.zw=wake_data.zw*.48+cut.zw;
	}
	if(UV.x>8.){
		float deep=smoothstep(.12,3.,bathymetry);
		float swell=.16*sin(dot(surface.xz,vec2(.082,.21))-TIME*.76)
			+.075*sin(dot(surface.xz,vec2(-.15,.107))-TIME*.53);
		wake_data.x+=swell*deep;
		wake_data.zw+=deep*(vec2(.082,.21)*.16*cos(dot(surface.xz,vec2(.082,.21))-TIME*.76)+vec2(-.15,.107)*.075*cos(dot(surface.xz,vec2(-.15,.107))-TIME*.53));
	}
	vec2 drift=textureLod(current_map,surface.xz*.08+vec2(TIME*.018,0.),1.).rg-.5;
	VERTEX.y+=wake_data.x+.009*(drift.x+drift.y);
	surface.y+=wake_data.x;
}
vec3 world_below(vec2 uv,mat4 inv_proj,mat4 inv_view){
	float d=texture(scene_depth,uv).r;
	vec4 p=inv_proj*vec4(uv*2.-1.,d,1.);return (inv_view*vec4(p.xyz/max(p.w,.00001),1.)).xyz;
}
float hash(vec2 p){return fract(sin(dot(p,vec2(41.31,67.15)))*17451.143);}
#include "res://water_light.gdshaderinc"
void fragment(){
	vec2 p=surface.xz;
	float t=TIME;
	bool cutting=cut_profile.z>0. && distance(p,cut_origin_axis.xy)<6.;
	vec4 near_cut=cutting?bow_wave(p):vec4(0.);
	float channel=clamp(-near_cut.x/max(.02,cut_profile.x),0.,1.);
	float wall=clamp(near_cut.y+length(near_cut.zw)*.58,0.,1.);
	float churn=max(wall,channel);
	// Local flow mostly follows the river's east-west course; use short, anisotropic capillary ripples.
	vec2 flow=vec2(p.x+.12*p.y,p.y-.12*p.x);
	flow+=churn*near_cut.x*vec2(.31,.46);
	vec2 drift=vec2(-t*.21,t*.024);
	vec2 fine=texture(current_map,(flow+drift)*vec2(.85,2.2)).rg-.5;
	vec2 silk=texture(current_map,(flow+drift*.73)*vec2(1.9,4.8)+.37).gr-.5;
	vec2 grain=texture(current_map,(flow+drift*1.24)*vec2(4.2,8.5)+.61).rg-.5;
	float distance_fade=1.-.83*smoothstep(9.,62.,length(CAMERA_POSITION_WORLD-surface));
	vec2 slope=(fine*vec2(.112,.164)+silk*vec2(.067,.092)+grain*.055)*distance_fade;
	vec2 wave_slope=wake_data.zw;
	if(cutting){
		// Re-evaluate the two flanks per fragment. Interpolated vertex slopes
		// change sign on mesh diagonals and draw a seam through the trough.
		wave_slope=field_slope*(1.-.68*churn)+near_cut.zw;
		slope*=1.-.67*churn;
	}
	slope-=wave_slope;
	if(shrine_weather.z>.02 && rain_classic_mix<.5){
		vec3 ripples=rain_impact(surface.xz,TIME,shrine_weather.z,distance(detail_origin(CAMERA_POSITION_WORLD),surface));
		slope+=ripples.xy*.19;
	}else if(shrine_weather.z>.035){
		vec2 cell=p*1.52,grid=floor(cell);float sample_id=hash(grid);
		float clock=t*.94+sample_id*11.;vec2 seed=grid+floor(clock);
		vec2 delta=fract(cell)-(.19+.61*vec2(hash(seed+.5),hash(seed+9.3)));
		float age=fract(clock),r=length(delta),s=r-(.018+.245*age);
		slope+=delta/max(.01,r)*s*exp(-s*s/.00054)*(1.-age)*shrine_weather.z*3.2;
	}
	// The trough silhouette deforms in the vertex stage. Its analytical slope already includes both banks.
	// Two sets of travelling swells, only on the ocean. The river still reads the original wake field.
	vec2 roll=vec2(0.);
	float sea_distance=0.;
	float distance_wind=0.;
	if(UV.x>8. && hk_art.w>.5){
		// Crossed capillary trains use metres in the cove, independent of the chase camera.
		sea_distance=length(CAMERA_POSITION_WORLD-surface);
		distance_wind=1.-smoothstep(19.,139.,sea_distance);
		vec2 a=vec2(.347,.9378),b=vec2(-.786,.6182);
		vec2 basin=vec2(dot(p,a),dot(p,b));
		vec2 shift=texture(cloud_density_fbm,p*.021+vec2(.007,-.011)*t).rr;
		shift.y=texture(cloud_density_fbm,p.yx*.034+vec2(-.014,.008)*t).r;
		shift-=.45;
		vec2 phase=basin*vec2(.907,1.447)-t*vec2(1.89,2.195)+shift*vec2(3.2,4.1);
		phase+=vec2(.86,1.03)*sin(basin.yx*vec2(.51,.39)+p*vec2(.13,-.52)-vec2(.67,.64)*t);
		roll=cos(phase+.26*sin(phase.yx*.86));
		vec2 luff=normalize(vec2(-.17,1.));
		vec2 surf=vec2(dot(p,luff),dot(p,vec2(.881,.473)));
		vec2 ripple=surf*vec2(3.026,5.73)-vec2(3.892,4.69)*t+roll*1.87+6.7*shift;
		vec2 comb=cos(ripple+sin(basin.yx*vec2(1.21,2.84)-t)*.7);
		vec2 cross_chop=vec2(-.63,.776);
		vec2 seam=vec2(dot(p,cross_chop),dot(p,vec2(.776,.63)));
		vec2 tide=texture(current_map,basin.yx*vec2(.058,.152)+vec2(-.013,-.173)*t+.062*roll).rg-.5;
		vec2 breeze=texture(current_map,seam.yx*vec2(.21,.37)+vec2(.013,-.245)*t+.051*comb).gr-.5;
		float patch_wind=clamp(.67+.94*shift.x+.66*shift.y+shrine_weather.x*.18,.32,1.12);
		float coastal=smoothstep(.06,1.49,bathymetry);
		vec2 swell=.067*a*roll.x+.043*b*roll.y;
		vec2 chop=(.034*luff*comb.x+.022*vec2(.881,.473)*comb.y+vec2(.126,.193)*tide);
		// Preserve the bow trough and wake gradient when skimming the sea.
		slope=slope*(.61+.228*distance_wind)
		     +mix(.49,1.,coastal)*(swell*(.51+.47*distance_wind)+patch_wind*(chop*(.37+.63*distance_wind)+breeze*vec2(.12,.176)*distance_wind))*(1.-.81*churn);

	}
	vec3 normal=normalize(vec3(slope.x,1.,slope.y));
	vec3 eye=normalize(CAMERA_POSITION_WORLD-surface);
	vec3 bottom_pos=world_below(SCREEN_UV,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX);
	float depth=clamp(surface.y-bottom_pos.y,0.,16.);
	depth=max(depth,channel*.36);
	vec2 inset=min(SCREEN_UV,1.-SCREEN_UV);
	vec3 flat_view=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
	vec3 view_n=(VIEW_MATRIX*vec4(normal,0.)).xyz;
	vec2 refract_uv=clamp(SCREEN_UV+(view_n-flat_view).xy*.0075*min(depth,1.1)*smoothstep(.001,.038,min(inset.x,inset.y)),.001,.999);
	vec3 displaced=world_below(refract_uv,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX);
	if(displaced.y>surface.y+.015)refract_uv=SCREEN_UV;
	vec3 bottom=texture(scene_color,refract_uv).rgb;
	float optical=min(12.,depth/max(.42,dot(eye,vec3(0.,1.,0.))));
	vec3 attenuation=exp(-optical*vec3(2.09,1.18,.95));
	float light=(1.-shrine_weather.w*.91)*(1.-shrine_weather.x*.24);
	vec3 water_color=mix(vec3(.038,.154,.134),vec3(.016,.064,.098),smoothstep(.2,1.35,depth))*light;
	vec3 sun=normalize(garden_sun);
	float bed_light=0.;
	if(depth<1.4 && sun.y>0.){
		vec2 bed=displaced.xz;
		vec2 c1=texture(current_map,bed*vec2(.61,1.04)+vec2(-t*.087,t*.043)+fine*.08).rg-.5;
		vec2 c2=texture(current_map,bed.yx*vec2(1.17,.78)+vec2(t*.061,t*.079)-c1*.19).gr-.5;
		float caustic=1.-smoothstep(.018,.124,abs(c1.x+c2.y*.74));
		bed_light=caustic*(.54+.46*(1.-smoothstep(.06,.24,abs(c2.x-c1.y))))*sun.y*light*(1.-shrine_weather.z*.83)*(1.-smoothstep(.05,1.4,depth));
	}
	if(depth<1.35)bed_light+=net_light(vec3(p.x,-depth,p.y),TIME,shrine_weather)*.16*sun.y*(1.-smoothstep(.18,1.35,depth));
	vec3 transmitted=bottom*attenuation*(1.+vec3(1.02,1.17,.91)*bed_light)+water_color*(1.-attenuation);
	vec4 proj=bank_project*vec4(surface,1.);
	vec2 uv=proj.xy/max(.001,proj.w)*vec2(.5,-.5)+.5;
	vec2 margin=min(uv,1.-uv);
	float mirror=mirror_amount*step(.01,proj.w)*smoothstep(.004,.064,min(margin.x,margin.y));
	float spray_glass=(UV.x>8.?hk_art.w:0.);
	uv=clamp(uv+normal.xz*mix(vec2(.015,-.019),vec2(.051,-.113),spray_glass),.002,.998);
	vec3 reflected=texture(bank_view,uv).rgb;
	vec3 sky=mix(mix(vec3(.145,.242,.33),vec3(.018,.027,.047),shrine_weather.w),horizon_scatter.rgb,mix(.46,.84,smoothstep(128.,189.,-p.y)));
	vec3 reflection=mix(sky,reflected,mirror);
	float fresnel=.025+.88*pow(1.-max(0.,dot(eye,normal)),4.2);
	float wake_glass=mix(min(.22,length(wave_slope)*1.18),.135,churn);
	vec3 glass=mix(transmitted,reflection,clamp(fresnel+wake_glass,0.,1.));
	float half_angle=max(0.,dot(reflect(-sun,normal),eye));
	float glint=pow(half_angle,260.);
	float cloud=cinema_cloud(surface,TIME);
    float facets=smoothstep(.04,.26,abs(grain.y)+abs(grain.x)*.37);
    float solar=pow(half_angle,135.);
    glass=glass*cloud+vec3(.57,.48,.33)*light*(glint*(.69+1.03*facets)+solar*facets*.31)*cloud;
	vec2 advection=vec2(.32*t,0.);
	float bubbles=texture(current_map,p*vec2(2.8,4.1)+advection).a;
	if(cutting){
		// Project onto the vertical faces as the wave turns over.
		vec3 weight=normal*normal;
		float across=texture(current_map,surface.zy*vec2(2.8,4.1)+advection).a;
		float along=texture(current_map,surface.xy*vec2(2.8,4.1)+advection).a;
		bubbles=dot(weight,vec3(across,bubbles,along));
	}
	float foam=clamp(wake_data.y*(.09+.91*smoothstep(.36,.71,bubbles+.15*fine.x)),0.,1.);
	if(cutting){
		float aft=-dot(p-cut_origin_axis.xy,cut_origin_axis.zw);
		float tail=smoothstep(1.75,5.45,aft)*smoothstep(.5,.96,normal.y);
		float crest=smoothstep(.58,.93,near_cut.y)*smoothstep(.25,.71,bubbles+.12*fine.y);
		vec3 clear_water=mix(transmitted*vec3(.65,.91,.88),vec3(.018,.165,.143)*light,.51);
		vec3 polished=mix(clear_water,reflection,.14+.29*fresnel);
		glass=mix(glass,polished,.71*churn)+vec3(.007,.033,.021)*light*channel;
		foam=max(foam*tail,crest*.68)*(1.-channel);
	}
	float lace=texture(current_map,p*vec2(1.46,2.27)+vec2(-t*.14,t*.037)+fine*.13).b;
	float shore=(1.-smoothstep(.025,.22+.09*lace,depth))*(1.-max(channel,near_cut.y));
	float pier=length(vec2(abs(p.x+6.4)-1.22,abs(p.y-80.13)-9.72));
	float foam_lace=shore*(.44+.19*sin(t*1.56+fine.y*3.))*smoothstep(.38,.66,lace);
	// Patchy riffles over the shallow gravel only. Keep pier wash, wakes,
	// waterfall churn and the coastal waves on their original paths.
	if(UV.x<=8. && p.y>0.){
		float pool=.43*sin(p.x*1.42+p.y*.74)+.31*cos(p.y*2.1-p.x*.37)+.26*sin(p.x*3.62+p.y*2.23);
		float riffle=smoothstep(-.62,.58,pool+.54*(lace-.5));
		foam_lace*=mix(.28,1.,riffle)*mix(.71,1.,smoothstep(.02,.16,depth));
	}
	foam+=foam_lace+.52*(1.-smoothstep(.045,.23,abs(pier-.24-.035*fine.y)))*smoothstep(.35,.69,lace);
	if(UV.x>8.){
		float crest=fract(bathymetry*.62-t*.19+.26*fine.x+.14*silk.y);
		float tidal=1.-smoothstep(.18,2.65,bathymetry);
        glass=mix(glass,glass*vec3(.77,1.07,1.04)+vec3(.018,.070,.058)*light,tidal*.65);
        foam+=1.14*(1.-smoothstep(.035,.195,abs(crest-.47)))*tidal*(.31+.69*smoothstep(.25,.70,lace));
		if(hk_art.w>.5){
			// A bathymetric gradient anchored to the headland. Turquoise light rises through the shelf.
			vec2 chart=vec2((p.x+82.)/164.,1.-(-p.y-222.)/164.);
			vec2 rim=min(chart,1.-chart);
			float inner=smoothstep(0.,.045,min(rim.x,rim.y));
			float band=texture(shelf_tide,clamp(chart,0.,1.)).r*inner;
			float bar=texture(cloud_density_fbm,p*.017+vec2(.005,-.007)*t).r;
			float rag=texture(cloud_density_fbm,p.yx*.106+vec2(.023,-.018)*t+.07*bar).r;
			float fleck=texture(cloud_density_fbm,p*.349+vec2(.006,-.031)*t+.049*roll).r;
			float offset=(bar-.45)*.58+(rag-.45)*.242+(fleck-.45)*.132;
			float shelf=max(band,1.-smoothstep(.21,6.8,bathymetry+1.34*offset));
			float shallows=smoothstep(.02,.91,shelf);
			float dist=smoothstep(195.,324.,-p.y+33.*(bar-.45));
			vec3 blue=mix(vec3(.006,.107,.183),vec3(.011,.062,.119),dist);
			vec3 aquamarine=mix(vec3(.008,.218,.256),vec3(.053,.434,.389),smoothstep(.35,.93,shelf));
			vec3 sea=mix(blue,aquamarine,shallows)*light;
			sea*=.942+.231*(bar-.41)+.112*rag+.024*roll.x*roll.y;
			float horizon=pow(1.-clamp(eye.y,.0,1.),2.55);
			float silver=clamp(.08+.53*fresnel+.112*horizon,.08,.73);
			vec3 water_body=mix(sea,reflection*vec3(.825,.964,1.035),silver);
			// Preserve refraction beside stone and at the in-water flight trough.
			float cover=smoothstep(.024,.66,depth)*(.77-.13*shallows)*(1.-.85*churn);
			glass=mix(glass,water_body,cover);
			float sunlit=clamp(1.-.87*shrine_weather.x-.79*shrine_weather.y,0.,1.)*cloud;
			float glitter=clamp(dot(reflect(-eye,normal),sun),0.,1.);
			float filtered=mix(116.,283.,distance_wind);
			float glint_facet=smoothstep(.275,.72,.55*rag+.45*fleck+.154*roll.y);
			float broad=pow(glitter,24.)*.129+pow(glitter,63.)*.181;
			float sparks=pow(glitter,filtered)*(.276+1.16*glint_facet)*(.61+.39*distance_wind);
			vec3 suncolor=mix(vec3(1.,.914,.748),vec3(.53,.773,1.),shrine_weather.w);
			glass+=suncolor*sunlit*(.085+.915*light)*(broad+sparks);
			// Ruffled breakers separate into lace as the water runs back off the shelf.
			float front=clamp(shelf+offset*smoothstep(.025,.42,shelf),0.,1.);
			float foamy=smoothstep(.251,.664,rag*.52+fleck*.32+lace*.16+.085*roll.y);
			float run=front*11.7-1.33*t+.41*sin(t*.64+bar*6.)+1.15*(rag-.45);
			float wash=pow(max(0.,cos(run)),5.)*smoothstep(.17,.68,front);
			float fringe=smoothstep(.805,.986,front)*(.15+.45*foamy);
			foam=foam*(.52+.22*foamy)+fringe+wash*(.063+.338*foamy);
			// Low, intermittent offshore whitecaps die out with projected size.
			float streak=texture(current_map,p*vec2(.255,.697)+vec2(-.126,-.31)*t+.062*roll).a;
			vec2 gust_uv=vec2(.921*p.x-.389*p.y,.389*p.x+.921*p.y);
			float gust=texture(current_map, gust_uv*vec2(.033,.097)+vec2(.016,-.055)*t+.092*vec2(rag,bar)).r;
			float runlet=sin(dot(p,vec2(.93,3.57))-4.22*t+6.31*rag+2.13*gust+.911*roll.y);
			float windline=smoothstep(.54,1.11,.65*runlet+.33*roll.x+1.33*(gust-.5));
			float crestlets=windline*smoothstep(.58,.896,streak+.34*(fleck-.45));
			foam+=.183*crestlets*distance_wind*(1.-churn)*smoothstep(.44,2.,bathymetry);
			glass+=vec3(.011,.059,.063)*light*windline*(.28+.72*foamy)*(.23+.77*distance_wind);

		}
	}
	ALBEDO=mix(glass,vec3(.95,.99,1.)*max(.14,light),clamp(foam,0.,.98));
	ALPHA=smoothstep(.0,.075,depth);
	float range_m=distance(detail_origin(CAMERA_POSITION_WORLD),surface);
	if(UV.x<=8.){
		float valley_mist=smoothstep(38.,175.,range_m)*(.26+.38*horizon_scatter.a);
		ALBEDO=mix(ALBEDO,horizon_scatter.rgb,clamp(valley_mist,0.,.62));
	}else{
		float offshore=smoothstep(200.,330.,-p.y);
		ALBEDO=mix(ALBEDO,horizon_scatter.rgb,smoothstep(176.,620.,range_m)*offshore*.89);
		ALPHA*=smoothstep(-.04,.13,bathymetry)*(1.-smoothstep(557.,678.,range_m)*offshore);
	}
}
