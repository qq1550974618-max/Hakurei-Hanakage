shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D flower_beds : repeat_disable, filter_linear;
uniform vec3 ground_anchor;
uniform vec3 velocity_world;
uniform mat4 broom_inverse;
uniform vec2 slope;
uniform float gain=0.0;

void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

vec3 view_point(vec2 uv, mat4 inv){
	float d=textureLod(scene_depth,uv,0.).r;
	vec4 p=inv*vec4(uv*2.-1.,d,1.);
	return p.xyz/max(p.w,.00001);
}

// Closed volumes in broom space continue to protect the silhouette when the camera banks.
// They leave the flowers visible in the gaps around the skirt and beneath the bristles.
float outside_rider(vec3 world){
	vec3 q=(broom_inverse*vec4(world,1.)).xyz;
	float rider=length((q-vec3(0.,1.02,.01))/vec3(.67,1.09,.64));
	vec3 a=vec3(.01,.56,-1.66), shaft=vec3(-.01,.15,2.90);
	float t=clamp(dot(q-a,shaft)/dot(shaft,shaft),0.,1.);
	float broom=distance(q,a+shaft*t)/mix(.245,.10,smoothstep(.08,.75,t));
	return smoothstep(1.,1.12,min(rider,broom));
}

void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 vp=view_point(uv,INV_PROJECTION_MATRIX);
	vec3 p=(INV_VIEW_MATRIX*vec4(vp,1.)).xyz;
	vec2 delta=p.xz-ground_anchor.xz;
	float v=length(velocity_world.xz);
	vec2 heading=v>.001?velocity_world.xz/v:vec2(0.,-1.);
	float along=dot(delta,heading);
	float crosswise=dot(delta,vec2(-heading.y,heading.x));
	float radius=length(vec2(crosswise/(4.1+1.35*gain),(along+.45)/(4.9+2.5*gain)));
	if(radius>=1.)discard;
	float height=p.y-ground_anchor.y-dot(slope,delta);
	float floor_mask=smoothstep(-.55,-.12,height)*(1.-smoothstep(.90,1.58,height));
	float near_mask=1.-smoothstep(.40,1.,radius);
	float north=-p.z;
	vec2 beds=textureLod(flower_beds,vec2((p.x+240.)/384.,(north-72.)/192.),0.).rb;
	float path=-7.5+5.2*sin((north-69.)*.074)+2.6*sin((north-76.)*.157)+.122*(north-76.);
	float flowers=smoothstep(.22,.67,beds.y)*smoothstep(.03,.32,beds.x)*smoothstep(1.21,1.87,abs(p.x-path));
	float mix_weight=gain*near_mask*floor_mask*flowers*outside_rider(p);
	if(mix_weight<.012)discard;

	// Project the exposure interval through the actual camera. Advancing produces
	// perspective flow; banking or looking down also gives the correct sideways streak.
	vec3 velocity_view=mat3(VIEW_MATRIX)*velocity_world;
	vec4 previous=PROJECTION_MATRIX*vec4(vp+velocity_view*.030,1.);
	vec2 flow=(uv-(previous.xy/max(previous.w,.001)*.5+.5))*VIEWPORT_SIZE;
	float pixels=length(flow);
	float scale_px=VIEWPORT_SIZE.y/1440.;
	vec2 axis=flow/max(.001,pixels);
	vec2 normal=vec2(-axis.y,axis.x);
	float length_px=min(pixels,(5.0+24.0*gain)*scale_px)*(.63+.37*near_mask);
	float soft_px=(.35+1.05*gain)*scale_px;
	vec3 base=textureLod(scene_color,uv,0.).rgb;
	vec3 sum=base*1.15;
	float weights=1.15;
	for(int i=0;i<10;i++){
		float t=(float(i)+.5)/10.-.5;
		float side=(i%2==0?-1.:1.)*sqrt(max(0.,1.-4.*t*t));
		vec2 sample_uv=clamp(uv+(axis*(t+.15)*length_px+normal*side*soft_px)/VIEWPORT_SIZE,vec2(.001),vec2(.999));
		vec3 tap=view_point(sample_uv,INV_PROJECTION_MATRIX);
		float same_layer=1.-smoothstep(.23+.04*abs(vp.z),.70+.10*abs(vp.z),abs(tap.z-vp.z));
		float weight=(1.-.62*abs(t))*same_layer*outside_rider((INV_VIEW_MATRIX*vec4(tap,1.)).xyz);
		sum+=textureLod(scene_color,sample_uv,0.).rgb*weight;
		weights+=weight;
	}
	ALBEDO=sum/weights;
	ALPHA=.94*mix_weight;
}