shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D previous_state : filter_linear, repeat_disable;
uniform sampler2D domain_map : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 scroll;
uniform float step_seconds;
uniform float sim_clock;
uniform bool clear_history;
uniform int impact_count;
uniform vec4 impacts[12]; // world XZ, signed impulse height, initial radius
uniform vec4 impulse_shape[12]; // travelling axis XZ, aeration, source aspect
const float DX=52.0/256.0;
vec2 water_uv(vec2 p){return (p-vec2(-214.,-268.))/vec2(432.,384.);}
void fragment(){
	vec2 read_uv=UV+scroll;
	vec2 p=origin+52.*UV;
	vec3 domain=texture(domain_map,water_uv(p)).rgb;
	float wet=smoothstep(.50,.54,domain.r);
	vec4 state=vec4(0.);
	if(wet>0. && !clear_history && all(greaterThan(read_uv,vec2(.006))) && all(lessThan(read_uv,vec2(.994)))){
		vec2 e=vec2(1./256.,0.);
		state=texture(previous_state,read_uv);
		float lap=texture(previous_state,read_uv+e).r+texture(previous_state,read_uv-e).r
			+texture(previous_state,read_uv+e.yx).r+texture(previous_state,read_uv-e.yx).r-4.*state.r;
		float speed=4.3;
		state.g=(state.g+lap*speed*speed*step_seconds/(DX*DX))*exp(-1.17*step_seconds);
		state.r=clamp((state.r+state.g*step_seconds)*wet,-.56,.66);
		vec2 flow=(domain.gb-.5)*2.;
		vec2 drift=flow*.74+vec2(-flow.y,flow.x)*(.26*sin(dot(p,vec2(.94,.43))-sim_clock*.7));
		state.b=texture(previous_state,read_uv-drift*step_seconds/52.).b*exp(-.69*step_seconds)*wet;
	}
	for(int i=0;i<impact_count;i++){
		vec4 hit=impacts[i];vec4 shape=impulse_shape[i];
		vec2 d=p-hit.xy;vec2 local=vec2(dot(shape.xy,d)*shape.w,dot(vec2(-shape.y,shape.x),d))/max(hit.w,.12);
		float r2=dot(local,local);
		float core=exp(-2.8*r2);
		// A displaced hollow and raised shoulders launch opposing gravity waves.
		float envelope=core-.34*exp(-6.*pow(sqrt(r2)-1.,2.));
		state.r+=hit.z*envelope*wet;
		state.g+=hit.z*envelope*2.1*wet;
		state.b=max(state.b,shape.z*(core+.42*exp(-5.*pow(sqrt(r2)-1.,2.)))*wet);
	}
	COLOR=vec4(clamp(state.r,-.56,.66),clamp(state.g,-3.,3.),clamp(state.b,0.,1.),1.);
}
