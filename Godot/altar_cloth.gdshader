shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float gust=0.;
uniform float fold_phase=0.;
void vertex(){
	float hem=UV.y*UV.y;
	float pleat=sin(UV.x*18.85+fold_phase);
	VERTEX.z+=.021*pleat+.004*sin(TIME*2.+UV.x*4.)*hem;
	VERTEX.z+=hem*gust*(.13+.055*sin(TIME*7.1-UV.y*4.+fold_phase));
	VERTEX.y+=hem*gust*(.043+.022*pleat);
	NORMAL=normalize(NORMAL+vec3(-.28*cos(UV.x*18.85+fold_phase),hem*gust*.23,0.));
}
void fragment(){
	float thread=sin(UV.x*241.)*sin(UV.y*269.);
	float stitching=smoothstep(.004,.009,abs(UV.y-.90));
	ALBEDO=mix(vec3(.27,.24,.23),vec3(.061,.072,.111),stitching)*(1.+.018*thread);
	ROUGHNESS=.91;
}
