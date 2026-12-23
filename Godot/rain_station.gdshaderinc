vec2 impact_site(vec2 id,float cycle){
	vec3 key=fract(vec3(id,cycle)*vec3(.1031,.11369,.13787));
	key+=dot(key,key.yzx+31.37);
	return fract((key.xx+key.yz)*key.zy);
}
vec2 rain_station(vec2 id,float cycle,vec2 eye_xz){
    float tile=mix(50.,34.,rain_classic_mix);
    vec2 site=impact_site(id,cycle)*tile;
    return site+tile*floor((eye_xz-site)/tile+.5);
}
