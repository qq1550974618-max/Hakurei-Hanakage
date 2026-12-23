shader_type spatial;
render_mode cull_disabled;
varying float seed_v;
varying float gold;
void vertex(){
	vec3 right=INV_VIEW_MATRIX[0].xyz, up=INV_VIEW_MATRIX[1].xyz;
	seed_v=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.9898,78.233)))*43758.5453);
	vec2 d=vec2(MODEL_MATRIX[3].x+158.,-MODEL_MATRIX[3].z-230.);
	vec2 q=vec2((d.x+.31*d.y+.86*sin(d.y*.52))/25.8,(d.y+.76*sin(d.x*.36))/12.55);
	gold=1.-smoothstep(.63,1.16,dot(q,q));
	float angle=TIME*(2.2+2.6*seed_v)+seed_v*6.283;
	float tilt=.48+.52*abs(cos(TIME*(3.1+1.9*seed_v)+seed_v*11.));
	vec2 v=vec2(VERTEX.x,VERTEX.y*tilt);
	vec2 p=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*v;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+right*p.x+up*p.y,1.);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float d=length(vec2(p.x*(1.30+.28*p.y),p.y));
	ALPHA=(1.-smoothstep(.76,1.,d))*.92;
	vec3 pink=mix(vec3(.80,.30,.46),vec3(1.,.88,.88),UV.y);
	vec3 peach=mix(vec3(.92,.54,.38),vec3(1.,.90,.80),UV.y);
	vec3 leaf=mix(vec3(.34,.52,.22),vec3(.58,.72,.34),UV.y);
	ALBEDO=seed_v<.62?pink:(seed_v<.84?peach:leaf);
	if(seed_v<.84)ALBEDO=mix(ALBEDO,mix(vec3(.87,.29,.024),vec3(1.,.79,.095),UV.y),gold);
	BACKLIGHT=ALBEDO*.52;ROUGHNESS=.78;
}
