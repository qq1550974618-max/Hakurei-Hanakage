shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D bark : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float gust=0.;
uniform float bank=0.;
uniform float pulse=0.;
uniform float summon=0.;
void vertex(){
	float tip=smoothstep(.67,1.59,-VERTEX.z);
	float phase=dot(VERTEX.xy,vec2(37.,23.))+TIME*13.;
	VERTEX.x+=tip*tip*(gust*(.022*sin(phase)-bank*.15));
	VERTEX.y+=tip*tip*gust*(.021*sin(phase*.82+.8)+.023);
	VERTEX.z-=tip*gust*.047;
}
void fragment(){
	ALBEDO=texture(bark,UV).rgb;
	NORMAL_MAP=texture(grain,UV).rgb;
	NORMAL_MAP_DEPTH=.42;ROUGHNESS=.77;SPECULAR=.30;
	EMISSION=ALBEDO*(.020+.07*pulse)+vec3(1.,.59,.19)*summon*.93;
}
