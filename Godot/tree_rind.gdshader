shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://walk_detail.gdshaderinc"
global uniform vec2 kozue_art;
global uniform sampler2D ko_cambium_normal : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform sampler2D ko_cambium_ao : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D original_bark : source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform sampler2D source_relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rind : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fluted : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cavity : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fir_scan : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
instance uniform int wood_kind : instance_index(10) = -1;
uniform bool has_ink=false;
uniform bool has_relief=false;
uniform bool roots=false;
uniform int species=0;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
varying vec3 world;
varying vec3 local;
varying float up;
varying flat float mirror;
void vertex(){
	local=VERTEX;world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
	mirror=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment(){
	if(mirror>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	int kind=wood_kind<0?species:wood_kind;
	float distance_m=distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD));
	float detail=1.-smoothstep(11.,56.,distance_m);
	// Four continuous repeats around the bole. Use seam-safe UV gradients for mip selection.
	float angle=atan(local.z+.00001,local.x+.00001);
	vec2 cyl=vec2(angle*(4./TAU),local.y*.49);
	vec2 chart=roots?UV2:cyl;
	vec2 dx=dFdx(chart),dy=dFdy(chart);
	if(!roots){dx.x-=4.*round(dx.x*.25);dy.x-=4.*round(dy.x*.25);}
	vec4 bark=textureGrad(rind,chart,dx,dy);
	vec2 aspect=kind==0?vec2(1.,.77):(kind==1?vec2(1.,1.18):vec2(2.,1.75));
	// The old bole has a continuously varying growth axis. Break up cylindrical
	// repeats using the same measured wood grain in a much wider chart.
	vec2 wide=vec2(.50,.41);
	vec3 warp=textureGrad(rind,chart*wide,dx*wide,dy*wide).rgb;
	vec2 ribs=chart*aspect+vec2(.20*(warp.r-.5),.38*(warp.g-.5));
	vec2 du=dx*aspect,dv=dy*aspect;
	vec2 normal_xy=2.*textureGrad(fluted,ribs,du,dv).rg-1.;
	float bark_ao=textureGrad(cavity,ribs,du,dv).r;
	vec3 scan=textureGrad(fir_scan,chart*wide,dx*wide,dy*wide).rgb;
	if(has_ink)scan=mix(scan,texture(original_bark,UV).rgb,kind==0?.55:.32);
	float height=bark.r;
	float ridges=dot(scan,vec3(.26,.62,.12));
	float value=clamp(.43+1.4*(height-.45)+1.47*(ridges-.055),0.,1.);
	float pores=0.;
	vec2 slope=normal_xy*(.22+.49*height)+vec2(bark.g-.5,bark.b-.5)*1.75;
	vec3 dark=vec3(.105,.062,.042),light=vec3(.312,.207,.153);
	if(kind!=0){
		vec2 across=kind==1?vec2(2.84,.50):vec2(1.32,1.);
		vec4 stria=textureGrad(rind,chart.yx*across,dx.yx*across,dy.yx*across);
		if(kind==1){
			// Cherry lenticels run across the trunk, interrupted by scaly old bark.
			pores=smoothstep(.57,.70,stria.r)*smoothstep(.35,.58,bark.r)*detail;
			height=mix(height,stria.r,.37);
			slope=slope*.61+(stria.bg-.5)*vec2(.69,1.65);
			dark=vec3(.17,.081,.079);light=vec3(.388,.237,.219);
		}else{
			height=mix(min(height,stria.r),height,.44);
			slope+=vec2(stria.b-.5,stria.g-.5)*1.16;
			dark=vec3(.099,.079,.063);light=vec3(.282,.233,.184);
		}
	}
	float fissure=smoothstep(.23,.64,.58*height+.175*bark_ao+.245*min(1.,ridges*7.));
	float root=roots?1.:1.-smoothstep(.10,1.18,local.y+.32*(bark.r-.48));
	float crown_shade=roots?0.:smoothstep(2.1,kind==0?8.4:5.7,local.y);
	float moist=clamp(.21*root+shrine_weather.x,0.,1.);
	float moss=root*(.43+.57*up)*smoothstep(.32,.67,bark.r*.68+bark.a*.32);
	if(kind==2)moss=max(moss,.19*smoothstep(.51,.69,height)*bark_ao);
	vec3 colour=mix(dark,light,value)*(.64+clamp(scan,vec3(.01),vec3(.26))*4.68);
	colour*=mix(.42,1.18,fissure)*(1.-.13*crown_shade);
	colour=mix(colour,light*1.24,pores*.71);
	colour=mix(colour,vec3(.086,.117,.042)*(.48+.78*value),moss*.83);
	AO=mix(.28,1.,bark_ao*fissure);AO_LIGHT_AFFECT=.78;
	// Reconstruct tangent and bitangent from the actual cylindrical or root chart.
	vec3 tx=cross(dFdy(VERTEX),NORMAL),ty=cross(NORMAL,dFdx(VERTEX));
	vec3 t=tx*dx.x+ty*dy.x;
	vec3 b=tx*dx.y+ty*dy.y;
	float depth=mix(.85,kind==1?.96:1.12,detail);
	float gain=depth*mix(.21,1.,detail);
	// The embossed plate modulates the original bark only. Correct for the wrap in
	// the cylindrical chart using the source gradients and preserve distant mips.
	float carving=kozue_art.y*(1.-smoothstep(4.,24.,distance_m));
	if(carving>.001 && !roots){
		vec2 scale=kind==1?vec2(1.,2.9):vec2(1.,1.83);
		vec2 uv_fine=chart*scale+vec2(.019*(warp.g-.5),.037*(warp.r-.5));
		vec2 pores_n=textureGrad(ko_cambium_normal,uv_fine,dx*scale,dy*scale).rg*2.-1.;
		float pocket=textureGrad(ko_cambium_ao,uv_fine,dx*scale,dy*scale).r;
		float dry=carving*(1.-.45*moist);
		slope+=pores_n*dry*(kind==1?.61:.53);
		float lenticel=kind==1?pores:0.;
		colour*=1.+dry*(.089*(height-.47)-.42*(1.-pocket)+.036*lenticel);
		colour+=light*dry*(.017*lenticel+.006*root*value);
	}
	NORMAL=normalize(NORMAL+(slope.x*t+slope.y*b)*gain*inversesqrt(max(1.e-12,max(dot(t,t),dot(b,b)))));
	if(has_relief && !roots){
		vec2 micro=texture(source_relief,UV).rg-.5;
		NORMAL_MAP=vec3(.5+micro*mix(.20,.63,detail),1.);
		NORMAL_MAP_DEPTH=depth;
	}
	float snow=shrine_weather.y*smoothstep(.35,.91,up)*(.66+.25*value);
	ALBEDO=mix(colour*(1.-moist*.21),vec3(.68,.77,.82),snow);
	ROUGHNESS=mix(mix(.94,.72,fissure)-.16*moist,.89,snow);
	SPECULAR=.16+.09*fissure+.09*moist;
}
