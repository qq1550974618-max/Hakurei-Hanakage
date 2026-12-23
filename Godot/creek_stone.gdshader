shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
uniform sampler2D mineral : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://kishi_level.gdshaderinc"
uniform sampler2D lamina_normal : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D lamina_detail : filter_linear_mipmap,repeat_enable;
uniform sampler2D lamina_ao : filter_linear_mipmap,repeat_enable;
uniform bool placed_stone = false;
uniform sampler2D snow_cover : repeat_disable, filter_linear;
varying flat float reflected;
varying flat float seed;
varying float water_band;
varying float crown;
varying vec3 wp;
varying vec3 world_n;
varying float snow_up;

void vertex(){
	reflected = (CAMERA_VISIBLE_LAYERS & 131072u)==0u ? 1.0 : 0.0;
	crown = VERTEX.y;
	if(placed_stone){
		seed = fract(dot(MODEL_MATRIX[3].xz, vec2(.3917,.1629)));
		water_band = 0.0;
	} else {
		seed = COLOR.r;
		water_band = COLOR.g;
	}
	wp = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 transformed_normal=MODEL_NORMAL_MATRIX*NORMAL;
	world_n=normalize(transformed_normal);
	snow_up=clamp(transformed_normal.y,0.,1.);
}
#include "res://water_light.gdshaderinc"
#include "res://haiden_shelter.gdshaderinc"

float snow_hash(vec2 cell){
	return fract(sin(dot(cell,vec2(127.1,311.7)))*43758.5453);
}
float snow_patch(vec2 p){
	vec2 base=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(snow_hash(base),snow_hash(base+vec2(1.,0.)),f.x),
		mix(snow_hash(base+vec2(0.,1.)),snow_hash(base+vec2(1.)),f.x),f.y);
}

void fragment(){
	if(reflected>.5 && wp.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec3 n = normalize(world_n);
	vec3 weights = n*n;
	weights *= weights;
	weights /= max(dot(weights,vec3(1.)),.001);
	// All charts are measured in world metres. The bridge's granite then keeps
	// its grain size on a cobble's shoulder as well as its upward-facing cap.
	vec3 p = wp*.67 + seed*vec3(1.37,2.61,3.93);
	vec3 scan = weights.x*texture(mineral,p.zy).rgb
		+ weights.y*texture(mineral,p.xz).rgb + weights.z*texture(mineral,p.xy).rgb;
	vec2 nx = 2.*texture(grain_normal,p.zy).rg-1.;
	vec2 ny = 2.*texture(grain_normal,p.xz).rg-1.;
	vec2 nz = 2.*texture(grain_normal,p.xy).rg-1.;
	vec3 slope = weights.x*vec3(0.,nx.y,nx.x) + weights.y*vec3(ny.x,0.,ny.y)
		+ weights.z*vec3(nz.x,nz.y,0.);
	float fleck = dot(scan,vec3(.22,.70,.08));
	float dry_seed = smoothstep(.12,.86,seed);
	vec3 tint = mix(vec3(.57,.61,.62),vec3(.70,.65,.55),dry_seed);
	// Preserve the photographed dark mica and brighter feldspar through mip filtering.
	vec3 stone = scan*tint*clamp(.76+.83*fleck,.78,1.25);
	// Small seams break up granite highlights. Coordinates stay fixed in world space.
	vec2 strata=(wp.xz+wp.y*vec2(.37,.78))*.98+seed*vec2(2.17,4.63);
	vec3 cuts=texture(lamina_detail,strata).rgb;
	vec2 line=texture(lamina_normal,strata).rg*2.-1.;
	float fine_ao=texture(lamina_ao,strata).r;
	slope+=vec3(line.x,line.x*.37+line.y*.78,line.y)*.48;
	stone*=clamp(.88+.10*cuts.b+.17*cuts.g-.24*cuts.r,.64,1.12);
	stone*=mix(vec3(.78,.86,.92),vec3(1.04,.993,.94),dry_seed);
	float level=kishi_stage(wp.x);
	float above=wp.y-level;
	float wet=max(.44*water_band,1.-smoothstep(-.03,.24,above+.033*cuts.g-.041*cuts.r));
	float patina=smoothstep(.35,.71,cuts.b*.54+cuts.g*.26+dry_seed*.28)*smoothstep(.08,.78,above)*smoothstep(.22,.92,n.y);
	stone=mix(stone,stone*vec3(.67,.86,.47),patina*.61);
	float damp = max(wet,.78*shrine_weather.x);
	float contact = mix(.82,1.,smoothstep(-.32,.48,crown));
	ALBEDO = stone*mix(vec3(1.),vec3(.60,.65,.66),damp)*contact;
	float mantle=0.;
	ROUGHNESS = mix(clamp(.76+.13*(.35-fleck),.69,.84),.36+.10*(1.-fleck),damp);
	SPECULAR = mix(.26,.35,damp);
	AO = contact*mix(.69,1.,fine_ao);
	if(wp.y<level+.08){
		float depth=level-wp.y;
		ALBEDO+=vec3(.049,.063,.055)*net_light(wp,TIME,shrine_weather)*smoothstep(-.08,.05,depth)*(1.-smoothstep(.42,1.26,depth));
	}
	// Hand-placed valley granite retains its established exposed-face snow blanket.
	if(placed_stone && shrine_weather.y>.001 && !in_haiden(wp)){
		vec2 xz=vec2(wp.x,-wp.z);
		vec2 rg=texture(snow_cover,(xz+vec2(54.,84.))/vec2(108.,166.)).rg;
		float top=dot(rg,vec2(65280.,255.)/65535.)*54.-16.;
		float exposed=wp.z< -22.5 || abs(wp.x)>6.5 ? 1. : smoothstep(-.44,-.025,wp.y-top);
		float grain=snow_patch(xz*.71)*.60+snow_patch(xz*4.7)*.40;
		float snow=shrine_weather.y*exposed;
		mantle=smoothstep(grain*.62,grain*.62+.37,snow*smoothstep(.16,.79,snow_up));
		if(shrine_weather.y>.02){
			float cap=smoothstep(.04,.52,shrine_weather.y)*exposed*smoothstep(.22,.72,snow_up);
			float rim=smoothstep(grain*.30,grain*.30+.28,snow*smoothstep(.08,.55,snow_up));
			mantle=max(mantle,max(cap*(.86+.12*smoothstep(.25,.75,grain)),rim*.62));
		}
		ALBEDO=mix(ALBEDO,vec3(.73,.81,.87)*(.92+.08*grain),mantle*.95);
		ROUGHNESS=mix(ROUGHNESS,.88,mantle);
	}
	NORMAL=normalize(mat3(VIEW_MATRIX)*(n+(slope-n*dot(slope,n))*mix(.76,.53,damp)*(1.-.66*mantle)));

}
