shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_disabled;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;
varying float height_mask;
varying float contact;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	height_mask=smoothstep(.025,.30,VERTEX.y);
	vec4 wake=flower_furrow(root);
	vec2 sway=cluster_breeze(root.xz,COLOR.g,TIME);
	contact=wake.z;
	p=bend_plant(p,root,(wake.xy*.94+sway*.85)*height_mask);
	VERTEX=(inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
}
void fragment(){
	float midrib=1.-smoothstep(.015,.13,abs(UV.x-.50));
	float leaf=UV.y;
	vec3 low=vec3(.047,.088,.021);
	vec3 high=mix(vec3(.13,.267,.050),vec3(.195,.315,.066),COLOR.g);
	vec3 green=mix(low,high,.19*leaf+.74*height_mask);
	green+=vec3(.022,.025,.005)*midrib*(.25+.75*height_mask);
	ALBEDO=mix(green*(1.-.23*contact),vec3(.63,.72,.62),shrine_weather.y*(.63+.27*height_mask));
	AO=mix(.32,1.,height_mask);AO_LIGHT_AFFECT=.51;
	BACKLIGHT=green*vec3(.72,1.05,.50)*(.24+.76*height_mask);
	EMISSION=vec3(.003,.009,.001)*height_mask*(1.-shrine_weather.w)*smoothstep(.03,.65,garden_sun.y);
	ROUGHNESS=.85;
	BACKLIGHT*=1.-.83*shrine_weather.y;
}
