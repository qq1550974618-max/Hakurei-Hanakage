global uniform vec4 echo_rect;
global uniform sampler2D echo_impression;
global uniform vec4 snow_rect;
global uniform sampler2D snow_impression;
bool on_snow_track(vec3 p){
	return p.x>=snow_rect.x && p.z>=snow_rect.y && p.x<=snow_rect.z && p.z<=snow_rect.w;
}
vec2 track_uv(vec3 p){return (p.xz-snow_rect.xy)/max(vec2(.01),snow_rect.zw-snow_rect.xy);}
float snow_profile(vec2 mark){return -.057*mark.x+.032*mark.y;}
vec2 snow_section(vec3 p){
	vec3 ink=textureLod(snow_impression,track_uv(p),0.).rgb;
	return ink.rg*(1.-smoothstep(.45,1.12,abs(p.y-(ink.b*100.-32.))));
}
void compact_snow(vec3 p,float snow,mat3 view,inout vec3 colour,inout vec3 norm){
	if(snow>.02 && on_snow_track(p)){
		vec2 section=snow_section(p)*snow;
		float y=snow_profile(section);
		colour=mix(colour,vec3(.255,.395,.51)*(.89+.14*colour),.84*section.x);
		colour=mix(colour,vec3(.83,.88,.90),.63*section.y);
		vec2 dx=vec2(.14,0.);
		float sx=(snow_profile(snow_section(p+vec3(dx.x,0.,dx.y)))*snow-y)/dx.x;
		float sz=(snow_profile(snow_section(p+vec3(dx.y,0.,dx.x)))*snow-y)/dx.x;
		norm=normalize(norm+view*vec3(-sx,0.,-sz)*1.45);
	}
	// Keep the broad snow furrow exactly as it was. A small high-resolution
	// imprint region lets the much narrower boot heels survive above it.
	if(snow>.08 && p.x>=echo_rect.x && p.z>=echo_rect.y && p.x<=echo_rect.z && p.z<=echo_rect.w){
		vec2 uv=(p.xz-echo_rect.xy)/(echo_rect.zw-echo_rect.xy);
		vec2 impression=textureLod(echo_impression,uv,0.).rg*smoothstep(.08,.76,snow);
		float hollow=impression.x;
		vec2 slope=vec2(textureLod(echo_impression,uv+vec2(.0036,0.),0.).r,textureLod(echo_impression,uv+vec2(0.,.0036),0.).r);
		colour=mix(colour,vec3(.105,.179,.251),.90*hollow);
		colour=mix(colour,vec3(.97,.976,1.),.78*impression.y);
		norm=normalize(norm+view*vec3(slope.x-hollow,0.,slope.y-hollow)*.92);
	}
}
