shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform bool film=false;
void fragment(){
	float phase=UV.y*(film?31.0:43.0)-TIME*(film?6.0:17.0);
	float rill=sin(phase+1.35*sin(UV.x*TAU));
	float edge=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),2.4);
	float crest=.5+.5*rill;
	vec3 mineral_water=mix(vec3(.19,.29,.28),vec3(.62,.77,.80),edge);
	ALBEDO=mineral_water*(.83+.17*crest);
	SPECULAR=.9;ROUGHNESS=.085+.07*(1.0-crest);METALLIC=.04;
	float body=film?(.13+.22*edge):(.38+.40*edge);
	float shape=film?(.36+.64*sin(UV.x*PI))*(1.0-.72*smoothstep(.58,1.0,UV.y)):1.0;
	ALPHA=body*shape;NORMAL_MAP=vec3(.5+.018*rill,.5+.025*sin(phase+.7),1.0);
}