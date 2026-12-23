shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never;
varying float view_distance;
void vertex(){ view_distance=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z; }
void fragment(){
	ALBEDO=COLOR.rgb*2.8;
	ALPHA=COLOR.a*smoothstep(.63,1.88,view_distance);
}
