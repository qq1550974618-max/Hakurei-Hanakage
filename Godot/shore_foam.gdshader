shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
varying vec2 shore;
uniform sampler2D eddies:filter_linear_mipmap,repeat_enable;
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	shore=world.xz;
	float swell=.16*sin(dot(shore,vec2(.082,.21))-TIME*.76)+.075*sin(dot(shore,vec2(-.15,.107))-TIME*.53);
	VERTEX.y+=swell*smoothstep(.12,3.,UV2.x)+.009*sin(world.x*.8+world.z*.38+TIME*1.4);
}
void fragment(){
	vec3 eddy=texture(eddies,shore*.14+vec2(.014,-.016)*TIME).rgb;
	vec3 lace=texture(eddies,shore.yx*vec2(.38,.65)+vec2(-.04,.021)*TIME+.173*eddy.rg).rgb;
	float shore_noise=.306*(eddy.b-.5)+.142*(lace.g-.5);
	float phase=UV.y*11.7+TIME*1.33+3.8*shore_noise+.57*sin(dot(shore,vec2(.14,-.104))+TIME*.612);
	float lip=pow(max(0.,sin(phase)),7.);
	float wash=pow(.5+.5*sin(phase-.76),2.);
	float swash=(1.-smoothstep(.44,.972,UV.y))*smoothstep(.01,.136,UV.y);
	float opening=smoothstep(.315,.68,.46*eddy.g+.46*lace.b+.18*lace.r);
	float foam=(lip*(.094+.665*opening)+wash*.27*opening)*swash;
	ALBEDO=mix(vec3(.222,.525,.56),vec3(.916,.995,.972),smoothstep(.06,.61,foam));
	ALPHA=foam*(.59+.29*eddy.b)*COLOR.a;
}
