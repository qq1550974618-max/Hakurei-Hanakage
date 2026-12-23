shader_type spatial;
global uniform vec4 hk_art;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D paper : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
varying vec3 world;
varying flat float mirror;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	mirror=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
}
void fragment(){
	if(mirror>.5 && world.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec2 panel=clamp(UV2,0.,1.);
	float pulp=texture(paper,panel*vec2(1.24,1.68)).r;
	vec2 q=(panel-vec2(.50,.39))*vec2(1.82,1.39);
	float wick=exp(-dot(q,q)*3.45);
	vec2 border=min(panel,1.-panel);
	float rim=smoothstep(.012,.096,min(border.x,border.y));
	float glow=shrine_weather.w*(.984+.016*sin(TIME*2.71+world.x*.28+world.z));
	vec3 cream=mix(vec3(.43,.335,.201),vec3(.71,.604,.401),pulp);
	ALBEDO=cream*(.69+.31*rim);
	EMISSION=mix(vec3(.255,.075,.013),vec3(1.78,.77,.185),.20+.80*wick)*(.76+.33*pulp)*(.42+.58*rim)*glow;
	if(hk_art.x>.5 && world.z< -9.65 && world.z> -17. && abs(world.x)<3.3){
		float slub=texture(paper,panel*vec2(4.2,2.7)+vec2(.11,.42)).r;
		ALBEDO*=.88+.255*slub;
		EMISSION+=(vec3(.68,.268,.066)*(.26+.74*wick)*(.45+.55*pulp)*rim)*(.14+.76*glow);
	}
	BACKLIGHT=cream*.12;ROUGHNESS=.87;SPECULAR=.15;
}

