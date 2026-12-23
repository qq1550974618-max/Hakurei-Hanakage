shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D pigment : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D satin : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cover : filter_linear,repeat_disable;
uniform int finish=0;
uniform vec3 base_tone=vec3(1.);
uniform float metal=0.;
uniform bool lamp_grain=false;
uniform bool has_cavity=false;
uniform bool charted=false;
uniform bool pavilion=false;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
varying vec3 world;
varying vec3 face;
varying flat float reflected;
#include "res://cinema_cloud.gdshaderinc"
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	reflected=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
vec3 relief_normal(vec2 chart,vec2 slope,vec3 n,vec3 position){
	vec2 dx=dFdx(chart),dy=dFdy(chart);
	vec3 px=dFdx(position),py=dFdy(position);
	vec3 s=cross(py,n),t=cross(n,px);
	vec3 u=s*dx.x+t*dy.x,v=s*dx.y+t*dy.y;
	float inv=inversesqrt(max(1.e-14,max(dot(u,u),dot(v,v))));
	return normalize(n+(u*slope.x+v*slope.y)*inv);
}
void fragment(){
	if(reflected>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip))discard;
	vec3 axis=abs(face);
	vec2 plane=axis.y>max(axis.x,axis.z)?world.xz:(axis.x>axis.z?world.zy:world.xy);
	vec2 chart=plane;
	float ao=has_cavity?COLOR.r:1.;
	float up=max(face.y,0.);
	float height=dot(texture(cover,(world.xz+vec2(54.,84.))/vec2(108.,166.)).rg,vec2(65280.,255.)/65535.)*54.-16.;
	float exposed=smoothstep(-.45,-.025,world.y-height);
	float wet=shrine_weather.x*exposed;
	float snow=0.;
	if(shrine_weather.y>.001 && !in_haiden(world)){
		// The baked roof image uses north (negative Z) as its second axis.
		vec2 masks=texture(cover,(vec2(world.x,-world.z)+vec2(54.,84.))/vec2(108.,166.)).rg;
		float snow_roof=dot(masks,vec2(65280.,255.)/65535.)*54.-16.;
		snow=shrine_weather.y*smoothstep(-.45,-.025,world.y-snow_roof)*smoothstep(.37,.87,up);
	}
	float strength=.32;
	if(finish==0){
		chart=plane*(lamp_grain?.56:1.12);
		strength=.34;
	}else if(finish==1){
		// Vertical grain follows posts. The porch keeps its own longitudinal UV2.
		chart=charted?UV2*vec2(.94,1.04):vec2(plane.x,plane.y)*vec2(.84,.69);
		if(!charted && axis.y>.68)chart=plane.yx*.73;
		strength=.57;
	}else{
		chart=plane*1.27;
	}
	vec3 ink=texture(pigment,chart).rgb;
	vec2 slope=texture(relief,chart).rg*2.-1.;
	float dry=texture(satin,chart).r;
	vec3 col=ink*base_tone;
	if(finish==0){
		// Sample wider chips at the base, with a subdued mineral grain on ridges.
		vec3 chips=texture(pigment,chart*.47+vec2(.27,.58)).rgb;
		col=mix(col,chips*base_tone,.29);
		if(lamp_grain){
			vec3 body=textureLod(pigment,chart,max(.49,textureQueryLod(pigment,chart).x)).rgb*base_tone;
			col=mix(body,col,has_cavity ? .36 : .28);
			if(has_cavity){
				IRRADIANCE=vec4(vec3(.46,.408,.29),.415*(1.-shrine_weather.w));
			}
			strength=has_cavity ? .145 : .108;
		}
		float lichen=has_cavity?COLOR.g:0.;
		float moss=lichen*smoothstep(.16,.47,chips.g*.72+ink.r*.28)*(.45+.55*up);
		if(lamp_grain){
			moss=min(moss,.26*up*smoothstep(.30,.86,up));
			col=mix(col,vec3(.149,.166,.083),moss);
		}else{col=mix(col,vec3(.086,.115,.052)*(.58+chips.g),moss*.86);}
		dry=clamp(dry,.61,.89);
		if(!lamp_grain)ao*=.91+.09*smoothstep(.12,.50,ink.g);
	}else if(finish==2){
		dry=clamp(dry-.18*metal,.26,.82);
	}else{
		dry=clamp(dry,.48,.89);
	}
	if(pavilion)col*=cinema_cloud(world,TIME);
	NORMAL=relief_normal(chart,slope*strength*(1.-.51*wet),NORMAL,VERTEX);
	ALBEDO=mix(col*(1.-.21*wet)*mix(lamp_grain?(has_cavity?1.:.90):.68,1.,ao),vec3(.77,.83,.86),snow);
	ROUGHNESS=mix(mix(dry,max(.16,dry-.32),wet),.89,snow);
	METALLIC=metal*(1.-snow);
	SPECULAR=mix(finish==0?.23:.34,.45,wet);
	AO=ao;
	AO_LIGHT_AFFECT=.59;
}
