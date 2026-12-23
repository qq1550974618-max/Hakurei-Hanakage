shader_type sky;
uniform float fair=1.;
uniform vec2 fair_origin=vec2(.16,.34);
uniform float cloud_span=20.5;
uniform float fray=.62;
uniform float cloud_bias=.118;
uniform sampler3D cumulus : repeat_enable, filter_linear;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud_light : source_color;
uniform vec3 sun_colour : source_color;
uniform vec3 to_sun = vec3(-.55,.65,-.5);
uniform float cloud_cover=.42;
uniform float dusk=0.;
uniform float night=0.;
uniform float overcast=0.;
uniform vec2 cloud_offset;
const float EARTH=6371.;
const float BASE=3.48;
const float TOP=6.32;

// Distances in km. Rationalized intersection stays accurate at the horizon.
const float vault=620.;
float shell(float elevation,float height){
	float r=mix(EARTH,780.,fair);
	float c=height*(2.*r+height);
	float b=r*elevation;
	return c/(sqrt(b*b+c)+b);
}
float hg(float cosine,float g){
	return (1.-g*g)/pow(max(.02,1.+g*g-2.*g*cosine),1.5);
}

// Sunlight and multiple scattering are evaluated in linear RGB.
vec3 air_colour(vec3 ray,float mu){
	float h=max(0.,ray.y);
	float atm=exp(-h*6.);
	vec3 air=mix(horizon,zenith,pow(h,mix(.47,.44,fair)));
	air+=horizon*(.055*(1.+mu*mu))*atm*(1.-night);
	air+=sun_colour*.025*hg(mu,.74)*(.17+.83*atm)*(1.-.87*overcast);
	vec3 mie=vec3(1.,.84,.66)*(.032*hg(mu,.62)+.0055*hg(mu,.84))*(.42+.58*atm);
	return air+fair*mie;
}

// Macro weather envelope gathers cumulus into a few lofty, grand cloud banks
// separated by wide clear azure sky, avoiding fragmented popcorn specks.
float macro_bank(vec2 xz){
	float a=textureLod(cumulus,vec3(xz*.42+vec2(.12,.38),.48),0.).r;
	float b=textureLod(cumulus,vec3(xz*.24+vec2(.58,.22),.34),0.).b;
	return smoothstep(.24,.66,.66*a+.34*b);
}

// The red channel contains sculpted banks. Green is cellular billow
// noise, blue the correlated turbulence. Evaluate erosion at the rim only.
float density(vec3 p,float h){
	if(h<=0. || h>=1.)return 0.;
	vec3 v=textureLod(cumulus,p,0.).rgb;
	float shape=0.;
	if(fair>0.){
		float cluster=macro_bank(p.xz);
		float core=.58*v.r+.42*v.b+.13*(v.g-.52);
		float cutoff=cloud_cover-.042+cloud_bias+(1.-cluster)*.135+.055*smoothstep(.52,.97,h);
		shape=smoothstep(cutoff-.21,cutoff+.195,core);
		if(shape>.01 && shape<.97){
			vec3 q=p*vec3(1.,.64,1.);
			vec2 up=textureLod(cumulus,q*2.15+vec3(.31,.17,.76),0.).gb;
			vec2 fold=textureLod(cumulus,q*4.40+vec3(.19,.72,.31),0.).gb;
			vec2 wisp=textureLod(cumulus,q*8.20+vec3(.78,.11,.56),0.).gb;
			float edge=4.*shape*(1.-shape);
			float detail=dot(up-vec2(.525,.5),vec2(.25,.34))+
				dot(fold-vec2(.52,.5),vec2(.14,.19))+dot(wisp-vec2(.515,.5),vec2(.055,.060));
			shape=smoothstep(cutoff-.068,cutoff+.068,core+edge*detail*fray);
		}
		shape*=smoothstep(.025,.095,h)*(1.-smoothstep(.76,.985,h));
	}
	if(fair<1.){
		vec3 local=textureLod(cumulus,p*2.38+vec3(.31,.17,.76),0.).rgb;
		float humidity=clamp((.585-cloud_cover)/.36,0.,1.);
		float mass=.50*v.r+.50*v.b+.32*(local.b-.5)+.15*(local.g-.51);
		float veil=smoothstep(.404-.10*humidity,.71-.13*humidity,mass);
		if(veil>.01 && veil<.94){
			vec3 knots=textureLod(cumulus,p*5.2+vec3(.19,.72,.31),0.).rgb;
			veil=clamp(veil+4.*veil*(1.-veil)*(.14*(knots.g-.53)+.13*(knots.b-.53)),0.,1.);
		}
		float shelf=smoothstep(.04,.32,h)*(1.-smoothstep(.61,1.,h))*(.32+.92*v.b);
		veil=mix(veil,max(veil,shelf),smoothstep(.16,.94,humidity))*smoothstep(.015,.16,h)*(1.-smoothstep(.76,1.,h));
		shape=mix(veil,shape,fair);
	}
	return shape;
}
// The three shadow taps integrate the same low-frequency ice/water mass
// without amplifying the silhouette's fine erosion at each tap.
float at_sun(vec3 p,vec3 beam,float step_len){
	vec3 q=p+beam*step_len;
	if(q.y>=1.)return 0.;
	vec3 v=textureLod(cumulus,q,0.).rgb;
	float cluster=macro_bank(q.xz);
	float base=cloud_cover-.042+cloud_bias+(1.-cluster)*.135+.055*smoothstep(.52,.97,q.y);
	vec2 detail=textureLod(cumulus,q*vec3(2.15,1.38,2.15)+vec3(.31,.17,.76),0.).gb;
	return smoothstep(base-.098,base+.098,.58*v.r+.42*v.b+.13*(v.g-.52)+fray*dot(detail-vec2(.525,.50),vec2(.25,.34)))*(1.-smoothstep(.76,.985,q.y));
}
vec4 cloud_column(vec3 d,float mu,vec2 screen_uv){
	if(d.y<.012)return vec4(0.);
	float radius=mix(EARTH,vault,fair);
	float b=radius*d.y;
	float lower=mix(1.4,BASE,fair);
	float upper=mix(3.4,TOP,fair);
	float near_shell=lower*(2.*radius+lower);
	float far_shell=upper*(2.*radius+upper);
	float start=near_shell/(sqrt(b*b+near_shell)+b);
	float stop=min(far_shell/(sqrt(b*b+far_shell)+b),mix(52.,128.,fair));
	if(stop<=start)return vec4(0.);
	float ds=(stop-start)/24.;
	vec3 total=vec3(0.);float trans=1.;
	vec3 shadow=mix(mix(vec3(.205,.325,.51),vec3(.24,.17,.32),dusk),vec3(.012,.023,.052),night);
	shadow=mix(shadow,horizon*.54,overcast*.70);
	vec3 bright=cloud_light*mix(1.61,1.05,overcast)*mix(vec3(1.03,1.01,.98),vec3(1.21,.81,.64),dusk);
	vec2 origin=mix(vec2(.38,.56),fair_origin,fair)+cloud_offset;
	vec3 air=air_colour(d,mu);
	vec2 anchor=textureLod(cumulus,d*1.7+vec3(.78,.17,.5),0.).gb;
	float ign=fract(52.982*fract(dot(screen_uv*vec2(2560.,1440.),vec2(.06711056,.00583715))));
	float jitter=.116*(anchor.x-.5)+.086*(anchor.y-.5)+.094*(ign-.5);
	float span=mix(13.5,cloud_span,fair);
	vec3 beam=to_sun*vec3(1.,span*mix(.42,1./(upper-lower),fair),1.);
	float phase=.81*hg(mu,.72)+.19*hg(mu,-.25);
	for(int i=0;i<24;i++){
		float t=start+(float(i)+.50+jitter+.031*sin(float(i)*2.32+d.x*14.+d.z*9.))*ds;
		vec3 pos=d*t;
		float arc=radius+pos.y;
		float altitude=pos.y+dot(pos.xz,pos.xz)/(arc+sqrt(arc*arc+dot(pos.xz,pos.xz)));
		float h=(altitude-lower)/(upper-lower);
		vec3 uvw=vec3(pos.x/span+origin.x,h,pos.z/span+origin.y);
		float rho=density(uvw,h);
		if(rho<=.002)continue;
		float powder=1.-exp(-rho*3.6);
		vec3 light=vec3(0.);
		if(fair>0.){
			float integral=at_sun(uvw,beam,.018)*1.38+at_sun(uvw,beam,.048)*1.52+at_sun(uvw,beam,.105)*1.46;
			float beer=exp(-integral-.44*rho);
			float multiple=.21*exp(-integral*.26)*(.55+.45*powder);
			float top=smoothstep(.055,.82,h);
			vec3 floor_light=vec3(.248,.338,.545)+vec3(.055,.058,.062)*powder*(1.-top);
			float rim=min(1.8,.21*phase)*beer*(1.-.90*powder);
			float sunlit=clamp(.055*powder+.18*top+.86*beer+multiple,0.,1.);
			vec3 body=mix(floor_light,vec3(.86,.88,.95),smoothstep(.06,.56,sunlit));
			light=mix(body,cloud_light*1.90,smoothstep(.34,1.,sunlit));
			light+=sun_colour*rim+cloud_light*(.19*beer*powder+.078*hg(mu,-.25)*multiple);
		}
		if(fair<1.){
			float sun_density=density(uvw+to_sun*vec3(.044,.30,.044),h+.345*to_sun.y);
			float height_light=smoothstep(.06,.83,h);
			float roof=clamp(1.-h,0.,1.);
			float beer=exp(-sun_density*(2.6+.8*roof)-rho*.53-roof*.38);
			float silver=min(2.25,hg(mu,.70)*.22)*(1.-powder)*beer;
			float sunlit=clamp(.11+.29*height_light+.73*beer+.13*powder-.13*sun_density,0.,1.);
			vec3 diffuse=mix(shadow*(.92+.18*height_light),bright,sunlit);
			diffuse+=sun_colour*silver*(1.-overcast*.87)*mix(.67,.12,night);
			light=mix(diffuse,light,fair);
		}
		float alpha=1.-exp(-rho*ds*mix(3.4,5.4,fair));
		float haze=1.-exp(-t*mix(.021,.0038,fair)-mix(.34*smoothstep(9.,34.,t),(.22*smoothstep(10.,28.,t)+.76*(1.-smoothstep(.04,.20,d.y))),fair));
		total+=trans*alpha*mix(light,air,haze);
		trans*=1.-alpha;
		if(trans<.019)break;
	}
	float fade=smoothstep(.012,mix(.19,.135,fair),d.y);
	return vec4(total*fade,(1.-trans)*fade);
}
float star_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
#include "res://hk_sky.gdshaderinc"
void sky(){
	vec3 d=normalize(EYEDIR);float mu=clamp(dot(d,to_sun),-1.,1.);
	float extra=hanakage_clouds*(1.-smoothstep(.02,.59,night))*(1.-smoothstep(.00,.71,overcast));
	vec4 volume=vec4(0.);
	if(extra<.999)volume=cloud_column(d,mu,SCREEN_UV);
	if(extra>.001)volume=mix(volume,hk_towers(d,mu,SCREEN_UV),extra);
	vec3 col=air_colour(d,mu);
	col*=mix(vec3(1.),mix(vec3(.93,.987,1.035),vec3(.462,.747,1.12),smoothstep(.025,.59,d.y)),extra);
	if(d.y>.015){
		vec3 cirrus=d*shell(d.y,mix(7.6,10.5,fair))*vec3(.032,.060,.082)+vec3(cloud_offset.x*.5,.36,.78+cloud_offset.y*.5);
		vec2 filaments=textureLod(cumulus,cirrus,0.).bg;
		float veil=smoothstep(.60,.83,filaments.x+.10*filaments.y)*smoothstep(.03,mix(.18,.36,fair),d.y);
		col=mix(col,cloud_light,veil*.085*(1.-night*.79)*(1.-overcast*.71));
	}
	vec2 sphere=vec2(atan(d.z,d.x)/6.283185+.5,asin(clamp(d.y,-1.,1.))/3.141593+.5);
	vec2 stars=sphere*vec2(1340.,640.);
	float star=step(.994,star_hash(floor(stars)))*(1.-smoothstep(.02,.30,length(fract(stars)-.5)));
	col+=vec3(.72,.82,1.)*star*night*smoothstep(.03,.20,d.y);
	float disc=smoothstep(.999956,.999989,mu);
	vec3 sx=normalize(cross(to_sun,vec3(0.,1.,0.)));vec3 sy=cross(sx,to_sun);
	vec2 angle=vec2(dot(d,sx),dot(d,sy));
	float spoke=pow(abs(cos(3.*atan(angle.y,angle.x)+.30)),29.);
	float flare=spoke*exp(-length(angle)*64.)*smoothstep(.993,.999,mu)*(1.-night);
	col+=sun_colour*(disc*mix(5.15,1.45,night)+flare*.31+pow(max(mu,0.),430.)*(.38+.65*dusk))*(1.-overcast*.985);
	COLOR=col*(1.-volume.a)+volume.rgb;
}
