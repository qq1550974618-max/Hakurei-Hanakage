shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
global uniform vec3 garden_sun;
global uniform vec4 horizon_scatter;
global uniform vec4 shrine_weather;
varying float light;
void vertex(){
	vec3 eye=MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD;
	light=smoothstep(.16,.88,dot(normalize(eye),garden_sun))*(1.-horizon_scatter.a)*(1.-shrine_weather.w);
	light*=smoothstep(1.,2.8,length(eye))*(1.-smoothstep(12.,23.,length(eye)));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=vec3(1.18,.88,.51);
	ALPHA=.43*light*(1.-smoothstep(.08,1.,r))*sin(3.14159*COLOR.a);
}
