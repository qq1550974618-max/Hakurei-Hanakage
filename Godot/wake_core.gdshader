shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never;
uniform float power;
uniform float travel_m;

void fragment(){
	float along=UV.x;
	float body=pow(abs(dot(NORMAL,VIEW)),.84);
	float taper=smoothstep(0.,.1,along)*(1.-smoothstep(.32,1.,along));
	float dust=smoothstep(.46,.93,.52+.24*sin(along*25.-travel_m*1.8)+.24*sin(along*39.-travel_m*2.7));
	vec3 tint=mix(vec3(.58,.80,.90),vec3(1.09,.80,.48),.36+.37*dust);
	// A low-opacity coloured filament does not re-project the opaque bank over transparent water.
	ALBEDO=tint*(.72+.43*dust);
	ALPHA=power*taper*body*(.08+.21*dust)*smoothstep(.70,1.65,-VERTEX.z);
}
