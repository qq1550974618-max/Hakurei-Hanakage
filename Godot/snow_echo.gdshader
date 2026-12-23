shader_type canvas_item;
render_mode unshaded,blend_disabled;

// Short paired impressions, in a tighter sub-rectangle than the broad powder wake.
// Each entry stores its anchor plus the actual travel direction at contact.
uniform vec4 marks[20];
uniform float opacity[20];
uniform vec4 region;
float pill(vec2 p,vec2 sz){return (length(p/sz)-1.)*sz.x;}
void fragment(){
	vec2 p=mix(region.xy,region.zw,UV);
	float center=0.,ridge=0.;
	for(int i=0;i<20;i++){
		if(opacity[i]<=.001){continue;}
		vec2 d=p-marks[i].xy;
		if(dot(d,d)>.041){continue;}
		vec2 dir=marks[i].zw;
		vec2 q=vec2(dot(d,vec2(-dir.y,dir.x)),dot(d,dir));
		float miniature=float(i%2);
		q*=mix(.93,1.19,miniature);
		float toe=pill(q-vec2(0.,.048),vec2(.054,.078));
		float heel=pill(q-vec2(0.,-.077),vec2(.041,.044));
		float gap=min(toe,heel);
		float edge=max(.004,(region.z-region.x)/596.);
		float bed=1.-smoothstep(-edge,edge,gap);
		float step_rim=1.-smoothstep(.001,edge+.009,abs(gap-.008));
		float weight=opacity[i]*mix(.56,1.,miniature);
		center=max(center,bed*weight);
		ridge=max(ridge,step_rim*weight);
	}
	COLOR=vec4(center,ridge,0.,1.);
}
