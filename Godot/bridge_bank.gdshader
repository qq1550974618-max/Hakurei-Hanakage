shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://water_light.gdshaderinc"
#include "res://cinema_cloud.gdshaderinc"
uniform sampler2D mineral : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float uv_scale = 1.0;
uniform vec3 tint_mul = vec3(.371,.346,.274);
global uniform float shrine_waterline;
global uniform vec4 shrine_weather;
varying vec3 pos;
varying vec3 world_n;
float b_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float b_noise(vec2 p){
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(b_hash(i),b_hash(i+vec2(1,0)),f.x),mix(b_hash(i+vec2(0,1)),b_hash(i+1.),f.x),f.y);
}
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float water=pos.y-shrine_waterline;
	float foot=pos.y+11.14;
	float wick=max(wick_line(water,pos.xz),wick_line(foot,pos.xz));
	vec2 uvc=UV*uv_scale;
	vec3 col=texture(mineral,uvc).rgb*tint_mul*(1.-.18*wick)*(1.-.22*shrine_weather.x);
	if(water<.09)col+=net_light(pos,TIME,shrine_weather)*vec3(.046,.065,.058)*(1.-smoothstep(-.03,.09,water));
	col*=cinema_cloud(pos,TIME);
	float up=clamp(world_n.y,0.,1.);
	float dry_zone=smoothstep(.04,.32,water);
	float patch_n=b_noise(pos.xz*1.65)*.65+b_noise(pos.xz*6.2)*.35;
	float snow_f=shrine_weather.y*dry_zone*smoothstep(.26,.76,up);
	float mantle=smoothstep(patch_n*.28,patch_n*.28+.30,snow_f);
	vec3 snow_col=vec3(.74,.82,.88)*(.93+.07*patch_n);
	ALBEDO=mix(col,snow_col,mantle*.96);
	NORMAL_MAP=texture(grain,uvc).rgb;NORMAL_MAP_DEPTH=.46*(1.-.68*mantle);
	ROUGHNESS=mix(.79-.18*wick-.24*shrine_weather.x,.88,mantle);
	SPECULAR=mix(.27+.14*shrine_weather.x,.22,mantle);
}
