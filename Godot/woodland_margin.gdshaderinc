// Both terrain meshes evaluate the same world-space broad and fine pigments at their join.
vec3 forest_margin(vec2 p, vec3 base, float mask){
	vec2 q=p*.032;
	float broad=textureLod(cloud_density_fbm,q,0.).r;
	float humus=textureLod(cloud_density_fbm,p*.145+vec2(.13,.39),0.).r;
	float moss_fraction=smoothstep(.32,.66,.76*broad+.24*humus);
	vec3 pigment=mix(vec3(.155,.115,.073),vec3(.093,.158,.057),moss_fraction)*(.72+.54*humus);
	return mix(base,pigment,mask);
}
float hill_join(vec2 p){
	float off=abs(p.y+74.76);
	return 1.-smoothstep(.65,6.8,off);
}

