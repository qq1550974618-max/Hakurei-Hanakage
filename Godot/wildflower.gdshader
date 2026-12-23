shader_type spatial;
#include "res://walk_detail.gdshaderinc"
uniform bool botany_visible=false;
render_mode cull_disabled,diffuse_burley;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
varying flat float species;
varying float shade;
varying float bent;
void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float extent=1.-smoothstep(48.+3.*INSTANCE_CUSTOM.b,72.+3.*INSTANCE_CUSTOM.b,distance(center,detail_origin(CAMERA_POSITION_WORLD)));
	if(botany_visible)extent*=smoothstep(15.+3.*INSTANCE_CUSTOM.b,24.+3.*INSTANCE_CUSTOM.b,distance(center,detail_origin(CAMERA_POSITION_WORLD)));
	VERTEX*=extent;
	species=round(INSTANCE_CUSTOM.r);
	vec3 root=(MODEL_MATRIX*vec4(UV2.x*extent,0.,UV2.y*extent,1.)).xyz;
	vec4 wake=flower_furrow(root);
	float h=clamp(VERTEX.y/max(.0001,.63*extent),0.,1.);
	vec2 swing=cluster_breeze(center.xz,INSTANCE_CUSTOM.b,TIME);
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec4 body_push=skirt_push(wp);
	float tip_weight=pow(h,1.18);
	wp=bend_plant(wp,root,(wake.xy*1.65+swing+body_push.xy*1.32)*tip_weight);
	float press=max(body_push.z,wake.z*.88);
	wp.y-=min(.26,max(0.,wp.y-root.y)*.58)*press*tip_weight;
	VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
	bent=wake.z;shade=hill_cloud(center.xz,TIME)*(.83+.24*INSTANCE_CUSTOM.b);
}
void fragment(){
	vec3 hue=vec3(.88,.24,.44);
	if(species>1.5)hue=vec3(.95,.46,.62);
	if(species>2.5)hue=vec3(.64,.44,.78);
	if(species>3.5)hue=vec3(.94,.58,.42);
	if(species>4.5)hue=vec3(.95,.89,.88);
	float petal=COLOR.r,heart=COLOR.b;
	float rim=smoothstep(.05,.98,UV.y);
	float ribs=pow(.5+.5*cos(UV.x*31.+UV.y*2.),5.)*rim;
	vec3 leaf=mix(vec3(.014,.041,.025),vec3(.077,.179,.062),UV.y);
	vec3 bowl=hue*mix(vec3(.48,.36,.47),vec3(1.025,.995,1.015),rim)*(.64+.34*COLOR.g+.052*ribs);
	float direct=smoothstep(.62,1.04,shade);
	vec3 berry=bowl*vec3(.76,.62,.75);
	vec3 velvet=mix(bowl,vec3(dot(bowl,vec3(.28,.57,.15))),.105)*vec3(1.025,1.015,.955);
	vec3 col=mix(leaf,mix(berry,velvet,direct),petal)*hill_tint(shade);
	col=mix(col,vec3(.71,.39,.12),heart*.82);
	ALBEDO=col*shade*(1.-.29*bent)*(1.-.12*shrine_weather.x);
	AO=mix(.17,.99,rim);AO_LIGHT_AFFECT=.62;
	BACKLIGHT=mix(leaf*.14,mix(col,vec3(.98,.72,.56),.39)*(.33+.40*rim),petal);
	ROUGHNESS=mix(.86,.74,petal);SPECULAR=.075;
	ALBEDO=mix(ALBEDO,vec3(.67,.746,.813),.84*shrine_weather.y);
	BACKLIGHT*=1.-.82*shrine_weather.y;
}
