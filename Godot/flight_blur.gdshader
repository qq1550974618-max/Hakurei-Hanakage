shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D scene_color : hint_screen_texture,repeat_disable,filter_linear;
uniform float near_ground=0.;
uniform float speed_ratio=0.;
uniform vec2 tip_uv=vec2(.5);
uniform vec2 nose_uv=vec2(.5);
uniform float cockpit=0.;
uniform float shutter=0.;
uniform float spin_shutter=0.;
uniform float overdrive=0.;
uniform float boom_chroma=0.;
uniform float charge_glow=0.;
uniform float u_time=0.;
uniform float dive_blur=0.;
uniform float turn_blur=0.;
uniform float downward_view=0.;
uniform vec2 focus=vec2(.5);
uniform vec2 travel=vec2(.5);
uniform vec2 pan=vec2(0.);
uniform float forward_motion=1.;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 base=texture(scene_color,uv).rgb;
	float edge=2.*max(abs(uv.x-.5),abs(uv.y-.5));
	vec2 from_rider=uv-focus;
	vec2 aspect=vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 handle=(nose_uv-tip_uv)*aspect;
	vec2 relative=(uv-tip_uv)*aspect;
	float k=clamp(dot(relative,handle)/max(.00001,dot(handle,handle)),0.,1.);
	float shaft=smoothstep(.045,.087,length(relative-handle*k));
	float protect=smoothstep(.97,1.55,length(from_rider/vec2(.125,.205)))*shaft;
	// Keep a wide clear corridor behind/below Marisa so lifted small flower petals stay crisp instead of blurring out!
	float wake_clear=1.-smoothstep(focus.y-.04,focus.y+.12,uv.y)*(1.-smoothstep(.16,.38,abs(uv.x-focus.x)))*.88;
	float side_band=smoothstep(.18,.48,abs(uv.x-focus.x));
	float ground=near_ground*smoothstep(focus.y-.06,focus.y+.28,uv.y)*mix(.16,.62,side_band);
	float burst=max(dive_blur,max(overdrive,boom_chroma));
	float mask=max(ground,smoothstep(.56,1.,edge)*mix(.22,.82,near_ground))*protect*wake_clear;
	if(mask>.002 && (shutter>.016 || boom_chroma>.005)){
		vec2 radial=(uv-travel)*aspect;
		vec2 direction=normalize(radial+pan*aspect+vec2(-radial.y,radial.x)*(.24*turn_blur*dive_blur+.11*spin_shutter)+vec2(.00001));
		float reach=mix(.012,.044,speed_ratio)*mix(.26,1.,near_ground)+.032*near_ground*max(overdrive,boom_chroma);
		mask*=.30+.70*smoothstep(.06,.36,uv.y);
		vec2 flow=direction/aspect*reach*mask*max(speed_ratio,burst);
		vec3 sum=base;float weights=1.;
		float jitter=fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		for(int i=1;i<=14;i++){
			float q=(float(i)-.5+(jitter-.5)*.96)/14.;
			float w=1.-.45*q;
			sum+=textureLod(scene_color,clamp(uv-flow*q,.001,.999),0.).rgb*w;
			weights+=w;
		}
		vec3 blurred=sum/weights;
		// Preserve high-chroma tiny flower petals popping above the softer green meadow backdrop.
		float petal_chroma=max(base.r,max(base.g,base.b))-min(base.r,min(base.g,base.b));
		float warm_petal=smoothstep(.02,.18,base.r-base.g*.78)*smoothstep(.12,.38,petal_chroma);
		float bright_pop=smoothstep(.08,.26,length(base-blurred))*(.45+.55*warm_petal);
		base=mix(base,blurred,mask*(1.-.78*bright_pop));
	}
	if(charge_glow>.01){
		float vig=smoothstep(.54,1.02,edge)*protect;
		base=mix(base,base*vec3(.95,.93,.89)+vec3(.065,.048,.018),vig*charge_glow*.26);
	}
	if(boom_chroma>.005 && mask>.0){
		float shock=pow(boom_chroma,1.45);
		vec2 radial_dir=normalize(from_rider+vec2(.0001));
		vec2 fringe=radial_dir*(.0042*shock*mask);
		base.r=mix(base.r,texture(scene_color,clamp(uv+fringe,.001,.999)).r,.34*mask);
		base.b=mix(base.b,texture(scene_color,clamp(uv-fringe,.001,.999)).b,.34*mask);
		base+=vec3(1.,.96,.85)*(.085*pow(boom_chroma,1.75)*mask);
	}
	float line_power=clamp(boom_chroma*.95+overdrive*.24,0.,1.);
	if(line_power>.01 && edge>.62){
		vec2 aspect_v=from_rider*vec2(1.777,1.);
		float angle=atan(aspect_v.y,aspect_v.x)+3.14159265;
		float rim=smoothstep(.62,1.0,edge)*smoothstep(.28,.52,length(from_rider*vec2(1.45,1.)));
		float tick=floor(u_time*22.);
		// Primary ultra-fine wind needles
		float s1=floor(angle*58.);
		float h1=fract(sin(s1*127.1+tick*311.7)*43758.5453);
		float h2=fract(sin(s1*269.5+tick*183.3)*43758.5453);
		float w1=abs(fract(angle*58.)-.5)*2.;
		float n1=(1.-smoothstep(.01,.11+.08*h2,w1))*smoothstep(.56,.92,h1)*smoothstep(mix(.84,.60,boom_chroma)-.12*h2,1.,edge);
		// Secondary micro airflow threads
		float s2=floor(angle*104.);
		float h3=fract(sin(s2*419.2+tick*197.1)*43758.5453);
		float w2=abs(fract(angle*104.)-.5)*2.;
		float n2=(1.-smoothstep(.01,.10,w2))*smoothstep(.66,.95,h3)*smoothstep(mix(.88,.66,boom_chroma),1.,edge)*.62;
		float streak=(n1+n2)*rim*line_power;
		vec3 streak_col=mix(vec3(.95,.98,1.),vec3(1.,.97,.88),boom_chroma*.65);
		base=mix(base,streak_col,clamp(streak*(.24+.16*boom_chroma),0.,.38));
	}
	COLOR=vec4(base,1.);
}
