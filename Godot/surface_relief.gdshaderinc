uniform sampler2D surface_micro : repeat_enable,filter_linear_mipmap_anisotropic;
// UV change for one metre along the ray tangent, including each face's UV scale.
vec2 surface_ray(vec2 uv,vec3 pos,vec3 eye,vec3 normal){
	vec3 px=dFdx(pos),py=dFdy(pos),n=cross(px,py);
	float area=max(length(n),.0000001);
	n/=area;
	vec3 d=-eye/max(.30,abs(dot(eye,normal)));
	return (dFdx(uv)*dot(d,cross(py,n))+dFdy(uv)*dot(d,cross(n,px)))/area;
}
vec2 parallax_chart(sampler2D heights,vec2 uv,vec2 delta,float distance_m,int channel){
	float close=1.-smoothstep(2.2,5.5,distance_m);
	if(close<.002)return uv;
	vec2 stepuv=clamp(delta,-.065,.065)*close*.20;
	vec2 dx=dFdx(uv),dy=dFdy(uv);
	vec2 at=uv;float depth=0.;float last=0.;
	for(int i=0;i<5;i++){
		vec4 data=textureGrad(heights,at,dx,dy);
		float relief=1.-(channel==3?data.a:(channel==2?data.b:data.r));
		float gap=relief-depth;
		if(gap<=0.){at-=stepuv*(1.-clamp(last/max(.0001,last-gap),0.,1.));break;}
		last=gap;depth+=.20;at+=stepuv;
	}
	return at;
}
vec4 surface_grain(vec2 p,float distance_m){
	float f=1.-smoothstep(3.,12.,distance_m);
	if(f<.001)return vec4(.5);
	return mix(vec4(.5),texture(surface_micro,p),f);
}
