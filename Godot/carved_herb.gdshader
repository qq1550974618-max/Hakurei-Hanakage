shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode cull_disabled,diffuse_burley,specular_disabled;
global uniform vec2 kozue_art;

#include "res://meadow_wind.gdshaderinc"
instance uniform float hk_batch:instance_index(7)=0.;
uniform sampler2D hk_ribs : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D hk_occlusion : filter_linear_mipmap_anisotropic,repeat_disable;
global uniform vec4 shrine_weather;
global uniform float anime_court_mix;
uniform bool frond=false;
uniform bool on_ground=true;
uniform vec4 wake_0=vec4(0.);
uniform vec4 wake_1=vec4(0.);
uniform vec4 wake_2=vec4(0.);
uniform vec4 wake_3=vec4(0.);
uniform vec3 flight_direction=vec3(0.,0.,-1.);
varying float height_mask;
varying float pressed;
varying vec3 world_pos;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	height_mask=smoothstep(.0,.24,VERTEX.y);
	vec4 wake=flower_furrow(p);pressed=wake.z;
	vec2 air=foliage_wind*vec2(.023,.013)*sin(TIME*1.43+p.x*.84+p.z*.46);
	VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(air.x+wake.x*.38,-wake.z*.21,air.y+wake.y*.38)*height_mask;
	world_pos=p;
}
void fragment(){
	float middle=1.-smoothstep(.025,.15,abs((hk_batch*hk_art.y>.5?fract(2.*UV.x):UV.x)-.5));
	vec3 c=mix(frond?vec3(.048,.091,.043):vec3(.055,.081,.031),frond?vec3(.163,.285,.092):vec3(.224,.323,.098),height_mask);
	c*=.76+.31*COLOR.g+.09*middle;
	// V17A bamboo shoulder ferns carry a softer, lighter cool-sage hue instead of dark black spikes.
	if(frond && world_pos.z>40.5 && world_pos.z<79.){
		float bz=smoothstep(40.5,43.5,world_pos.z)*(1.-smoothstep(75.,79.,world_pos.z));
		vec3 sage=c*vec3(.92,1.22,1.26)+vec3(.014,.030,.024)*(.4+.6*height_mask);
		c=mix(c,sage,bz*.42*(1.-shrine_weather.w*.35));
	}
	float cw=0.;
	if(anime_court_mix>.01 && world_pos.z>-13. && world_pos.z<15. && abs(world_pos.x)>1.9 && abs(world_pos.x)<15.5){
		float sx=smoothstep(1.94,2.20,abs(world_pos.x))*(1.-smoothstep(12.2,15.0,abs(world_pos.x)));
		float sz=smoothstep(-12.4,-10.0,world_pos.z)*(1.-smoothstep(12.4,14.2,world_pos.z));
		float moon=shrine_weather.w;
		cw=anime_court_mix*sx*sz*(1.-smoothstep(.05,.45,shrine_weather.y))*(1.-.38*shrine_weather.x);
		vec3 day_p=mix(vec3(.30,.38,.17),vec3(.47,.55,.26),height_mask);
		vec3 night_p=mix(vec3(.10,.15,.19),vec3(.18,.24,.28),height_mask);
		vec3 pastel=mix(day_p,night_p,moon);
		vec3 root_sand=mix(vec3(.64,.52,.265),vec3(.24,.242,.30),moon);
		pastel=mix(root_sand,pastel,smoothstep(.0,.36,height_mask));
		c=mix(c,pastel,cw*.88);
		vec3 up_vs=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
		NORMAL=normalize(mix(NORMAL,up_vs,.66*cw));
		IRRADIANCE=vec4(mix(vec3(.66,.69,.60),vec3(.20,.26,.39),moon),cw*mix(.18,.22,moon));
		EMISSION+=pastel*mix(.032,.020,moon)*cw*(1.-.5*shrine_weather.x);
	}
	ALBEDO=mix(c*(1.-.35*pressed),vec3(.68,.76,.76),shrine_weather.y*(.61+.3*height_mask));
	AO=mix(mix(.43,1.,height_mask),.90,cw);BACKLIGHT=c*mix(.34,.56,cw);ROUGHNESS=mix(.86,.94,cw);
	if(hk_batch>.5 && hk_art.y>.5){
        float close=1.-smoothstep(2.,12.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
        float vein=texture(hk_occlusion,UV).r;
        float mid=1.-smoothstep(.038,.135,abs(fract(2.*UV.x)-.5));
        ALBEDO*=mix(vec3(.832,.892,.911),vec3(1.029,1.038,.989),clamp(COLOR.g*1.53,0.,1.));
        ALBEDO*=1.-(1.-vein)*.32*close+.07*mid*close;
        NORMAL_MAP=texture(hk_ribs,UV).rgb;
        float ko_close=kozue_art.y*close*(1.-clamp(shrine_weather.y,0.,1.));
		vec2 herb=fract(2.*UV);
		float taper=smoothstep(.08,.73,herb.y);
		float keel=(1.-smoothstep(.015,.085,abs(herb.x-.5)))*taper;
		ALBEDO*=1.+ko_close*(.049*keel-.064*(1.-vein)+.029*(taper-.5));
		NORMAL_MAP_DEPTH=.427*close+.115*ko_close;
        BACKLIGHT*=1.+.07*mid;
        ROUGHNESS=clamp(ROUGHNESS-.061*close*COLOR.g,.41,.92);
        AO*=.82+.18*vein;
    }
    BACKLIGHT*=1.-.83*shrine_weather.y;
}
