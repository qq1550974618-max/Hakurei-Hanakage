shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never;
uniform sampler2D paper:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool ember=false;
global uniform vec4 shrine_weather;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float night=shrine_weather.w;
	float flicker=.985+.015*sin(TIME*3.71+world.x*4.+world.z);
	vec3 washi=texture(paper,UV).rgb;
	float pulp=texture(fibres,UV*1.72).r;
	vec2 q=(UV-vec2(.5,.51))*vec2(2.23,1.92);
	float diffuse=exp(-dot(q,q)*1.85);
	vec2 borders=min(UV,1.-UV);
	float rim=smoothstep(.012,.143,min(borders.x,borders.y));
	vec3 shade=washi*vec3(.46,.55,.81)*(.67+.33*pulp)*(.66+.34*rim);
	vec3 glow=mix(vec3(.28,.077,.013),vec3(1.65,.69,.142),diffuse)*(.59+.41*rim)*(.78+.39*pulp);
	ALBEDO=ember?mix(vec3(.064,.031,.012),vec3(2.17,.96,.28)*flicker,night):mix(shade,glow*flicker,night);
	ALPHA=ember?1.:.69+.14*rim-.07*night;
}
