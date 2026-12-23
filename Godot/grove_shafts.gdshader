shader_type fog;
global uniform vec3 garden_sun;
uniform float petal_shafts=0.;
uniform float morning=0.;
uniform float daylight=1.;
uniform float open_court=0.;
float hash(vec2 s){return fract(sin(dot(s,vec2(91.7,37.8)))*13285.751);}
float light_gap(vec2 p){
	vec2 tile=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);
	return mix(mix(hash(tile),hash(tile+vec2(1,0)),f.x),mix(hash(tile+vec2(0,1)),hash(tile+1.),f.x),f.y);
}
void fog(){
	vec2 shaft=WORLD_POSITION.xz-WORLD_POSITION.y*garden_sun.xz/max(.26,garden_sun.y);
	vec2 p=mat2(vec2(.8,.6),vec2(-.6,.8))*shaft;
	float gap=.58*light_gap(p*.35)+.30*light_gap(shaft*.67+7.)+.12*light_gap(p*1.21-1.3);
	float rim=1.-smoothstep(.63,1.,length((UVW-.5)*2.));
	float canopy=mix(1.,mix(.16,1.,smoothstep(2.8,8.6,abs(WORLD_POSITION.x))),open_court);
	float energy=1.;
	if(petal_shafts>.5){
		float ribbon=smoothstep(.55,.83,gap+.115*light_gap(shaft*1.62+vec2(TIME*.047,0.)));
		energy=mix(.53,1.88,ribbon);
	}
	DENSITY=energy*daylight*rim*(.0008+.013*smoothstep(.29,.84,gap))*canopy;
	ALBEDO=mix(vec3(.96,.90,.78),vec3(.92,.82,.66),morning);
}
