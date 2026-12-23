// Each ring expands about a fixed world point. Frames change only on completion.
global uniform float rain_classic_mix;
vec3 rain_layer(vec2 p,float beat,float cells,vec2 axis,float radius,float seed,float footprint){
	mat2 rotor=mat2(axis,vec2(-axis.y,axis.x));
	vec2 field=rotor*p*cells+seed;
	vec2 id=floor(field);
	vec3 r=fract(vec3(id.xyx)*vec3(.1031,.1030,.0973));
	r+=dot(r,r.yzx+33.33);
	float cycle=beat+fract((r.x+r.y)*r.z);
	vec2 center=.5+(.5-fract((r.xy+r.zz)*r.yx+floor(cycle)*vec2(.731,.387)))*.22;
	float age=fract(cycle);
	vec2 radial=transpose(rotor)*(fract(field)-center)/cells;
	float d=length(radial);
	float w=.0045+min(.009,.55*footprint);
	float x=(d-radius*(.04+age*.96))/w;
	float echo=x+.024/w;
	float slope=x*exp(-.68*x*x)-.54*echo*exp(-.68*echo*echo);
	float fade=smoothstep(0.,.08,age)*(1.-smoothstep(.35,.98,age))*(1.-smoothstep(.35,.39,d*cells));
	return fade*vec3(radial/max(.004,d)*slope,abs(slope));
}
vec3 rain_impact(vec2 ground,float clock,float rain,float view_distance){
	if(rain_classic_mix>.5 || rain<.02 || view_distance>=22.)return vec3(0.);
	float pixel=max(.001,view_distance*.00062);
	vec3 waves=rain_layer(ground,clock*.971,2.15,vec2(1.,0.),.16,1.7,pixel);
	waves+=.86*rain_layer(ground,clock*1.253,3.17,vec2(.798636,.601815),.112,5.9,pixel);
	waves+=.72*rain_layer(ground,clock*1.513,4.63,vec2(.325568,.945519),.076,8.4,pixel);
	return waves*rain*(1.-smoothstep(14.,22.,view_distance));
}
