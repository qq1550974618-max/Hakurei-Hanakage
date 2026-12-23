// Use the branch normal and stable world-space drifts, not its height in the tree.
// Two-sided leaves hold a base layer even on the lower side of the canopy.
float branch_load(vec3 pos,float upward,float pack){
	if(pack<=.001)return 0.;
	float gust=.52+.24*sin(dot(pos,vec3(2.83,3.64,-1.53)))+.23*sin(dot(pos,vec3(-4.13,1.62,5.07)));
	float exposure=.57*smoothstep(-.65,.62,upward)+.43*gust;
	return smoothstep(.01,.93,pack)*clamp(.59+.42*exposure,.58,.985);
}
vec3 branch_snow(vec3 base,float load_amount){
	vec3 ice=mix(vec3(.49,.588,.68),vec3(.802,.853,.883),smoothstep(.52,.98,load_amount));
	return mix(base,ice,load_amount);
}
