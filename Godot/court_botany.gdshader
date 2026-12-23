shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform vec4 shrine_weather;
global uniform float foliage_wind;
global uniform float shrine_waterline;
global uniform float river_clip;
global uniform float anime_court_mix;
uniform int kind=0;
uniform vec4 wake_0=vec4(0.,-1000.,0.,0.);
uniform vec4 wake_1=vec4(0.,-1000.,0.,0.);
uniform vec4 wake_2=vec4(0.,-1000.,0.,0.);
uniform vec4 wake_3=vec4(0.,-1000.,0.,0.);
uniform vec3 flight_direction=vec3(0.,0.,-1.);
uniform float wind_pressure=0.;
varying vec3 pigment;
varying float upwards;
varying vec3 world_pos;
varying float blade_h;
varying flat float mirrored;
vec3 slip(vec3 world,vec4 mark){
	vec3 separation=world-mark.xyz;
	float p=mix(1.,2.45,wind_pressure);
	float reach=(1.-smoothstep(.22,(2.05+mark.w*1.45)*p,length(separation.xz)))*(1.-smoothstep(.35,3.45*p,abs(separation.y)))*mark.w*p;
	vec2 away=normalize(separation.xz+flight_direction.xz*.42+vec2(.0007,.0003));
	return vec3(away.x,-.36,away.y)*reach;
}
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	float variation=INSTANCE_CUSTOM.r;
	pigment=COLOR.rgb*mix(vec3(.94,.975,.99),vec3(1.045,1.022,.94),variation);
	upwards=clamp(wn.y,0.,1.);
	blade_h=clamp(UV.y,0.,1.);
	if(kind==0){
		float gust=sin(dot(world.xz,vec2(.86,.49))+TIME*1.26)+.34*sin(dot(world.xz,vec2(1.87,-.76))+TIME*2.09);
		vec3 delta=foliage_wind*vec3(.016,-.0015,.008)*gust;
		if(wake_0.w+wake_1.w+wake_2.w+wake_3.w>.008){
			delta+=(slip(world,wake_0)+.60*slip(world,wake_1)+.35*slip(world,wake_2)+.18*slip(world,wake_3))*.125;
		}
		VERTEX+=inverse(mat3(MODEL_MATRIX))*delta*UV.y;
		upwards=max(.54,upwards);
	}
	world_pos=world;
	mirrored=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment(){
	if(mirrored>.5 && world_pos.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	float wet=shrine_weather.x;
	float snow=shrine_weather.y*mix(smoothstep(.12,.88,upwards),.58+.33*smoothstep(.04,.75,upwards),kind==0?1.:0.);
	vec3 base=pigment*(1.-wet*(kind==1?.17:.22));
	float cw=0.;
	if(kind==0 && anime_court_mix>.01){
		float sx=smoothstep(1.94,2.20,abs(world_pos.x))*(1.-smoothstep(12.2,15.0,abs(world_pos.x)));
		float sz=smoothstep(-12.4,-10.0,world_pos.z)*(1.-smoothstep(12.4,14.2,world_pos.z));
		cw=anime_court_mix*sx*sz*(1.-smoothstep(.05,.45,snow))*(1.-.38*wet);
		if(cw>.001){
			float moon=shrine_weather.w;
			float lum=dot(base,vec3(.2126,.7152,.0722));
			float blossom=smoothstep(.26,.54,lum)*(1.-smoothstep(.04,.16,base.g-max(base.r,base.b)));
			vec3 day_sage=mix(vec3(.29,.37,.16),vec3(.46,.54,.25),clamp(lum*2.3,0.,1.));
			vec3 night_sage=mix(vec3(.10,.15,.19),vec3(.18,.24,.28),clamp(lum*2.3,0.,1.));
			vec3 pastel_sage=mix(day_sage,night_sage,moon);
			// Gently blend the blade root into the anime sand (day or moonlit night) so weeds feel hand-painted.
			float root_fade=1.-smoothstep(0.,.34,blade_h);
			vec3 sand_base=mix(vec3(.64,.52,.265),vec3(.24,.242,.30),moon);
			vec3 tip_col=mix(vec3(.94,.90,.80),vec3(.50,.52,.62),moon);
			vec3 stylized=mix(pastel_sage,tip_col,blossom);
			stylized=mix(stylized,sand_base,root_fade*.60*(1.-blossom));
			base=mix(base,stylized,cw*.90);
			vec3 up_vs=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
			NORMAL=normalize(mix(NORMAL,up_vs,.66*cw));
			IRRADIANCE=vec4(mix(vec3(.66,.69,.60),vec3(.20,.26,.39),moon),cw*mix(.18,.22,moon));
			EMISSION+=stylized*mix(.032,.020,moon)*cw*(1.-.5*wet);
		}
	}
	ALBEDO=mix(base,vec3(.72,.80,.85),smoothstep(.06,.89,snow)*(kind==1?.98:.88));
	ROUGHNESS=mix(mix(kind==2?.85:.89,kind==2?.55:.71,wet),.94,cw);
	SPECULAR=mix(mix(.15,.26,wet),.04,cw);
	if(kind==0){BACKLIGHT=base*(1.-.79*snow)*mix(vec3(.34,.35,.20),vec3(.56,.60,.36),cw);}
}
