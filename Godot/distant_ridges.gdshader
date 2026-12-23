shader_type spatial;
global uniform vec4 hk_art;
render_mode unshaded,cull_disabled,shadows_disabled,fog_disabled;
#include "res://cinema_cloud.gdshaderinc"
global uniform vec3 garden_sun;
global uniform vec4 horizon_scatter;
global uniform vec4 ridge_light;
global uniform vec4 shrine_weather;
uniform sampler2D wooded_relief:filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying vec3 face;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 ray=normalize(world-CAMERA_POSITION_WORLD);
	float distance_m=distance(world,CAMERA_POSITION_WORLD);
	vec3 slope=normalize(face);
	float spur=sin(world.x*.067+world.z*.051+world.y*.083+.93*sin(world.z*.061));
	vec3 relief=normalize(slope+vec3(.28*spur,0.,.21*sin(world.z*.073-world.x*.065+.057*world.y)));
	float facing=clamp(dot(relief,garden_sun)*1.16+.09,0.,1.);
	float flute=sin(world.x*.072+.8*sin(world.z*.047)+world.y*.073);
	float timber=sin(dot(world.xz,vec2(.47,.31))+.82*sin(world.y*.32+world.z*.24));
    float grit=sin(dot(world,vec3(1.07,.44,-.89))+.61*sin(world.x*.62));
    float fine=(.031*timber+.016*grit)*(1.-smoothstep(290.,680.,distance_m));
    float scree=smoothstep(.68,.94,face.y)*(1.-UV.y*.38);
	vec3 lee=mix(vec3(.071,.118,.175),vec3(.025,.033,.077),ridge_light.a);
	vec3 sunny=mix(vec3(.181,.238,.225),vec3(.37,.226,.145),ridge_light.a)*ridge_light.rgb;
	vec3 land=mix(lee,sunny,smoothstep(.01,.88,facing))*(.89+.090*flute+.11*scree+.075*spur+fine);
	vec2 polar=world.xz-vec2(0.,-61.);
	vec2 ridge_uv=vec2(atan(polar.y,polar.x)*3.18310,world.y*.013+length(polar)*.0018);
	vec3 relief_map=texture(wooded_relief,ridge_uv+UV.x*.38).rgb;
	float evergreen=texture(wooded_relief,ridge_uv*2.63+vec2(.14,-.23)).g;
	float trees=smoothstep(.32,.73,evergreen*.54+relief_map.g*.46+.11*spur)*(1.-.57*facing);
	float shoulder=smoothstep(.26,.80,relief_map.r+.046*flute)*(.38+.62*facing);
	vec3 valley=land*vec3(.50,.75,.68)+vec3(.003,.009,.004);
	vec3 stone=land*vec3(1.15,1.07,.94)+vec3(.052,.046,.037)*(.24+.76*facing);
	land=mix(mix(land,valley,trees),stone,shoulder)*(.79+.40*relief_map.b);
	land*=mix(1.,.105,shrine_weather.w);
	float veil=.092+.092*UV.x+.22*smoothstep(190.,620.,distance_m);
	veil+=.14*ridge_light.a;
    float mist=(1.-smoothstep(-7.,31.+8.*UV.x,world.y+4.*flute))*(.345+.11*UV.x);
	float forward=pow(max(0.,dot(ray,garden_sun)),5.);
	if(hk_art.w>.5){
		float bay=smoothstep(92.,155.,-CAMERA_POSITION_WORLD.z)*smoothstep(100.,226.,-world.z);
		float far_band=smoothstep(125.,440.,length(world-CAMERA_POSITION_WORLD));
		vec3 blue_shadow=mix(land*vec3(.713,.953,1.13),horizon_scatter.rgb*vec3(.534,.711,.87),.083+.23*far_band);
		land=mix(land,blue_shadow,bay*(1.-.75*shrine_weather.w));
	}
	ALBEDO=mix(land*cinema_cloud(world,TIME),horizon_scatter.rgb*mix(vec3(.79,.90,1.),vec3(1.),shrine_weather.w),clamp(veil+mist+forward*(.082+.22*ridge_light.a)+horizon_scatter.a*.13,0.,.94));
}
