shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform vec4 stations[32];
uniform float width_m[32];
uniform vec4 terrain_rect;
uniform float now;
void fragment(){
	vec2 p=mix(terrain_rect.xy,terrain_rect.zw,UV);
	float center=0.,ridge=0.,best=0.,height=0.;
	for(int i=0;i<32;i++){
		vec4 a=stations[i];
		float age=now-a.w;
		if(width_m[i]<.01 || age>=4.62){continue;}
		int j=(i+1)%32;
		vec4 b=stations[j];
		vec2 d=b.xz-a.xz;
		bool linked=width_m[j]>.01 && b.w>a.w && b.w-a.w<.42 && dot(d,d)<160.;
		float t=linked?clamp(dot(p-a.xz,d)/max(dot(d,d),.0001),0.,1.):0.;
		vec2 delta=p-a.xz-t*d;
		float r=length(delta)/mix(width_m[i],width_m[j],t);
		float life=1.-smoothstep(.65,4.62,age-t*(b.w-a.w));
		float pressed=(1.-smoothstep(.22,.91,r))*life;
		float crest=(1.-smoothstep(.0,.40,abs(r-.92)))*life;
		if(max(pressed,crest)>best){height=mix(a.y,b.y,t);best=max(pressed,crest);}
		center=max(center,pressed);ridge=max(ridge,crest);
	}
	COLOR=vec4(center,ridge,clamp((height+32.)/100.,0.,1.),1.);
}
