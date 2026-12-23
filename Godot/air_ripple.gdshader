shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
instance uniform float life=0.;
instance uniform float radius_m=2.2;
instance uniform float width_m=.30;
instance uniform float strength=.5;
instance uniform float seed=0.;
varying vec3 world;
void vertex(){
	float a=UV.x*6.283185;
	float drift=sin(a*5.+seed+life*3.)*.023+sin(a*11.-life*4.)*.011;
	float radius=mix(.23,radius_m,1.-pow(1.-life,1.65));
	VERTEX.xy*=radius*(1.+drift)+(UV.y-.5)*width_m;
	VERTEX.z+=.09*sin(4.*a+seed+life*4.)+.24*life;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float a=UV.x*6.283185;
	float wisp=.72+.18*sin(7.*a+seed+life*4.)+.10*sin(13.*a-life*6.);
	float edge=pow(max(0.,sin(3.141593*UV.y)),width_m<.12?3.4:1.7);
	ALBEDO=mix(vec3(.69,.82,.91),vec3(1.,.94,.75),wisp*.66)*1.25;
	ALPHA=smoothstep(1.5,4.5,distance(world,CAMERA_POSITION_WORLD))*smoothstep(1.15,3.25,-VERTEX.z)*strength*edge*wisp*smoothstep(0.,.10,life)*(1.-smoothstep(.29,1.,life));
}
