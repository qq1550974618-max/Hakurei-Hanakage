shader_type spatial;
render_mode cull_disabled,diffuse_burley;
#include "res://meadow_wind.gdshaderinc"
#include "res://walk_detail.gdshaderinc"
global uniform vec4 shrine_weather;
varying float shade;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	float dist=distance(root,detail_origin(CAMERA_POSITION_WORLD));
	float size=1.-smoothstep(47.+INSTANCE_CUSTOM.b*7.,78.+INSTANCE_CUSTOM.b*7.,dist);
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX*size,1.)).xyz;
	vec4 wake=flower_furrow(root);
	vec4 body_push=skirt_push(wp);
	float tip_w=pow(clamp(UV.y,0.,1.),1.18);
	wp=bend_plant(wp,root,(wake.xy*1.65+body_push.xy*1.32+cluster_breeze(root.xz,INSTANCE_CUSTOM.b,TIME))*tip_w);
	wp.y-=min(.26,max(0.,wp.y-root.y)*.55)*max(body_push.z,wake.z*.85)*tip_w;
	VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
	shade=hill_cloud(root.xz,TIME);
}
void fragment(){
	vec3 straw=mix(vec3(.066,.12,.044),vec3(.61,.47,.17),smoothstep(.51,.94,UV.y));
	ALBEDO=straw*hill_tint(shade)*shade;BACKLIGHT=vec3(.91,.68,.31)*smoothstep(.62,1.,UV.y);
	ROUGHNESS=.83;SPECULAR=.11;
	ALBEDO=mix(ALBEDO,vec3(.67,.746,.813),.84*shrine_weather.y);
	BACKLIGHT*=1.-.82*shrine_weather.y;
}
