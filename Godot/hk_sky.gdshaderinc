uniform sampler3D hk_cells:filter_linear,repeat_enable;
uniform float hanakage_clouds=0.;

vec2 hk_body(vec3 p){
	vec2 d=textureLod(hk_cells,p,0.).rg;
	d.r*=smoothstep(.003,.048,p.z)*(1.-smoothstep(.93,.999,p.z));
	return d;
}
float hk_shade(vec3 p,vec3 light,float dist){
	vec3 q=p+light*dist;
	float mass=hk_body(q).x;
	return smoothstep(.22,.86,mass);
}
vec4 hk_towers(vec3 ray,float mu,vec2 screen_uv){
	if(ray.y<.003)return vec4(0.);
	float lo=2.67;
	float hi=lo+4.25;
	float radius=783.;
	float b=radius*ray.y;
	float start=lo*(2.*radius+lo)/(sqrt(b*b+lo*(2.*radius+lo))+b);
	float stop=min(hi*(2.*radius+hi)/(sqrt(b*b+hi*(2.*radius+hi))+b),86.);
	if(stop<start)return vec4(0.);
	// Front to back fixed world-volume intersection. Y in the volume follows world Z.
	vec3 air=air_colour(ray,mu);
	vec3 sun_dir=to_sun.xzy/vec3(32.,32.,4.25);
	float weather_glow=(1.-overcast*.91)*(1.-night);
	float phase=min(.31,hg(mu,.69)*.028)+.058*hg(mu,-.26);
	float travel=1.;vec3 gain=vec3(0.);
	float ds=(stop-start)/44.;
	float seed=textureLod(cumulus,ray*3.8+.71,0.).b;
	float ign=fract(52.982*fract(dot(screen_uv*vec2(2560.,1440.),vec2(.06711056,.00583715))));
	float nudge=.754*(ign-.5)+.141*(seed-.5);
	vec2 offset=vec2(.5005,.495)+cloud_offset*1.12;
	for(int i=0;i<44;i++){
		float dist=start+(float(i)+.47+nudge)*ds;
		vec3 xyz=ray*dist;
		float h=(xyz.y+dot(xyz.xz,xyz.xz)/(2.*(radius+xyz.y))-lo)/4.25;
		vec3 p=vec3(xyz.xz/32.+offset,h);
		vec3 chunk=vec3(p.xy,p.z*.1317);
		vec3 billow=textureLod(cumulus,chunk*2.19+vec3(.174,.531,.054),0.).gbb-.5;
		p+=billow*vec3(.0138,.0123,.064);
		vec2 raw=hk_body(p);
		if(raw.x<.052)continue;
		float mass=raw.x;
		if(mass<.944){
			vec3 cell=vec3(p.xy,p.z*.135);
			vec3 detail=textureLod(cumulus,cell*4.32+vec3(.41,.84,.19),0.).rgb;
			vec2 micro=textureLod(cumulus,cell*10.7-vec3(.4,.33,.11),0.).br;
			mass+=dot(detail-vec3(.5),vec3(.235,.319,.326))+dot(micro-.5,vec2(.198,.125));
		}
		float rho=smoothstep(.235,.726,mass);
		if(rho<.003)continue;
		float opt=.73*hk_shade(p,sun_dir,.21)+1.25*hk_shade(p,sun_dir,.65)+1.70*hk_shade(p,sun_dir,1.48);
		float beam=exp(-1.17*opt-.24*rho);
		float scatter=(.17+.54*raw.y)*exp(-.33*opt);
		float upper=smoothstep(.032,.72,h);
		float powder=1.-exp(-rho*3.);
		float sun_hit=clamp(.58*beam+.33*scatter+.21*upper+.17*raw.y+.055*powder,0.,1.);
		vec3 bounce=mix(vec3(.161,.205,.339),vec3(.463,.572,.793),clamp(upper*.44+.91*raw.y,0.,1.));
		vec3 tops=cloud_light*mix(vec3(1.10,1.10,1.135),vec3(1.91,1.84,1.79),smoothstep(.41,1.,sun_hit));
		vec3 bloom=mix(bounce,tops,smoothstep(.063,.776,sun_hit));
		bloom+=sun_colour*(phase*(.35+.84*beam)*(1.28-.93*powder)+.081*beam*powder);
		vec3 cooler=air*vec3(.73,.81,1.);
		bloom=mix(cooler,bloom,weather_glow);
		float horizon_fade=1.-exp(-.013*max(0.,dist-3.)-.41*(1.-smoothstep(.015,.175,ray.y)));
		float opacity=1.-exp(-rho*ds*3.76);
		gain+=opacity*travel*mix(bloom,air,horizon_fade);
		travel*=1.-opacity;
		if(travel<.025)break;
	}
	float rim=smoothstep(.006,.096,ray.y);
	return vec4(gain*rim,(1.-travel)*rim);
}
