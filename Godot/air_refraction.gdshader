shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D scene_color : hint_screen_texture,filter_linear,repeat_disable;
uniform float power;
uniform float travel_m;
varying vec2 screen_flow;
void vertex(){
	vec3 flow=(MODELVIEW_MATRIX*vec4(0.,0.,-1.,0.)).xyz;
	screen_flow=vec2(flow.x,-flow.y);
}
void fragment(){
	float x=UV.x;
	float envelope=pow(max(0.,sin(PI*x)*sin(PI*UV.y)),2.6);
	float phase=17.*x-1.8*travel_m;
	float sheets=.58*sin(phase)+.42*sin(phase*1.73);
	vec2 offset=screen_flow*sheets*power*.85*envelope/VIEWPORT_SIZE;
	ALBEDO=textureLod(scene_color,clamp(SCREEN_UV+offset,.001,.999),0.).rgb;
	ALPHA=envelope*power*(.055+.025*sheets)*smoothstep(.12,.53,length(screen_flow));
}
