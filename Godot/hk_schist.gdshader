shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://cinema_cloud.gdshaderinc"
uniform sampler2D slate:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D lichen:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D faults:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D occlusion:filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
global uniform vec4 horizon_scatter;
varying vec3 hit;
varying vec3 rolled;
varying flat float reflected;
void vertex(){
	hit=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	rolled=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	reflected=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment(){
	if(reflected>.5 && hit.y< -11.565)discard;
	vec3 axis=abs(rolled);
	vec3 weight=axis*axis*axis;
	weight/=max(.01,dot(weight,vec3(1.)));
	vec2 st=hit.xz*.13+vec2(.028,.023)*hit.y;
	vec3 rock=texture(slate,hit.zy*vec2(.102,.247)).rgb*weight.x
		+texture(slate,st).rgb*weight.y
		+texture(slate,hit.xy*vec2(.116,.261)).rgb*weight.z;
	vec3 moss=texture(lichen,st*.751+.37).rgb;
	vec2 splice=vec2(.191*rock.g-.039*rock.b,.096*rock.r+.061*moss.b);
	vec3 map=texture(faults,UV*.704+splice).rgb;
	vec3 crossgrit=texture(faults,mat2(vec2(.781,.617),vec2(-.617,.781))*UV*1.171-.375*splice).rgb;
	map=mix(map,crossgrit,.25+.42*rock.g);
	float fissure=texture(occlusion,UV*.704+splice).r;
	float tide=hit.y+11.5;
	float salt_front=tide-1.16*moss.g+.41*map.x-.06*sin(hit.z*1.54+TIME*1.64);
	float wet=1.-smoothstep(.071,1.26,salt_front);
	float shell=1.-smoothstep(.021,.196,abs(salt_front-.785));
	float tuft=smoothstep(.4,.884,rolled.y+.31*moss.g+.142*map.y-.122)*smoothstep(.67,3.1,tide)*COLOR.g;
	float split=smoothstep(.25,.64,rock.r+.28*map.g+.32*rock.g);
	float distance_m=length(CAMERA_POSITION_WORLD-hit);
	vec3 schist=mix(vec3(.096,.088,.084),vec3(.365,.361,.309),split);
	schist*=mix(.73,1.136,COLOR.r)*(.558+1.10*rock+.153*map.y)*(.6+.4*fissure);
	vec3 vegetation=(.046+moss)*vec3(.66,.943,.51);
	vegetation*=.81+.47*rock.g;
	vec3 pigment=mix(schist,vegetation,tuft);
	pigment*=mix(vec3(1.),vec3(.365,.507,.548),max(wet,shrine_weather.x*.67));
	pigment+=vec3(.098,.112,.108)*shell*smoothstep(.29,.72,map.r);
	float cool=smoothstep(112.,247.,distance_m);
	pigment=mix(pigment,horizon_scatter.rgb*vec3(.331,.409,.477),.31*cool);
	float snow=shrine_weather.y*smoothstep(.159,.789,rolled.y)*smoothstep(.5,1.87,tide);
	ALBEDO=mix(pigment,vec3(.71,.81,.859),snow)*cinema_cloud(hit,TIME);
	NORMAL_MAP=map;NORMAL_MAP_DEPTH=mix(.405,.089,cool)*(1.-.78*snow);
	AO=mix(clamp(COLOR.b*1.25,.48,1.),fissure,.68);
	AO_LIGHT_AFFECT=.41;
	ROUGHNESS=mix(.803,.26,wet*(1.-tuft))-.12*shrine_weather.x+.055*snow;
	SPECULAR=.162+.134*wet;
}