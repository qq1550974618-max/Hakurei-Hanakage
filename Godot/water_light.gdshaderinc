// Two intersecting bent wave trains, integrated over the projected footprint.
float net_light(vec3 p,float time,vec4 weather){
	vec2 q=p.xz*vec2(7.3,8.9)+p.y*vec2(2.7,-1.6);
	vec2 a=sin(q+time*vec2(.84,-1.04)+1.47*sin(q.yx*.73+time*.31));
	vec2 b=cos(mat2(vec2(.81,.59),vec2(-.59,.81))*q*1.31+time*vec2(-.62,.55)+a*.91);
	vec2 edge=abs(a+b*.81);
	float line=min(edge.x,edge.y);
	return (1.-smoothstep(.025,.224,line))*(.58+.42*abs(b.x))*(1.-weather.w)*(1.-.84*max(weather.x,weather.y));
}
float wick_line(float height,vec2 at){
	return 1.-smoothstep(.005,.120,height+.006*sin(dot(at,vec2(11.,19.))));
}
