uniform sampler2D shoreline_domain : filter_linear,repeat_disable;
float open_water(vec2 p){
	vec2 uv=(p-vec2(-214.,-268.))/vec2(432.,384.);
	return smoothstep(.517,.544,textureLod(shoreline_domain,uv,0.).r);
}
