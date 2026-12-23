global uniform float foliage_wind;
global uniform vec4 meadow_body;
global uniform vec4 meadow_foot_l;
global uniform vec4 meadow_foot_r;
// Rotate about a root and a horizontal axis. Both the rest length and anchored base survive a full bend.
vec3 bend_plant(vec3 p,vec3 root,vec2 impulse){
	float magnitude=length(impulse);
	vec2 d=impulse/max(.00001,magnitude);
	vec3 axis=vec3(d.y,0.,-d.x);
	float angle=min(1.46,magnitude);
	vec3 v=p-root;
	return root+v*cos(angle)+cross(axis,v)*sin(angle)+axis*dot(axis,v)*(1.-cos(angle));
}
vec4 foot_push(vec3 p,vec4 foot){
	vec2 rel=p.xz-foot.xz;
	float gain=foot.w*(1.-smoothstep(.08,.62,length(rel)))*(1.-smoothstep(.15,.72,abs(p.y-foot.y)));
	return vec4(normalize(rel+vec2(.0001))*gain*1.35,gain,0.);
}
// Evaluate the stem and crown independently so opposite edges wrap around the skirt & low broom.
vec4 old_skirt(vec3 p){
    vec2 d=p.xz-meadow_body.xz;
    float r=length(d);
    float contact=(1.-smoothstep(.35,1.42,r))*(1.-smoothstep(.75,2.45,abs(p.y-meadow_body.y)))*meadow_body.w;
    return vec4(d/max(r,.015)*contact*1.55,contact,0.);
}
global uniform float meadow_clock;
global uniform vec4 meadow_bounds;
uniform vec4 wake_trail[32];
uniform float wake_radius[32];

#include "res://hill_cloud.gdshaderinc"
// xy is the horizontal displacement, z the flattened core, w the lifted rim.
vec4 old_furrow(vec3 p){
	vec4 left=foot_push(p,meadow_foot_l),right=foot_push(p,meadow_foot_r);
	vec4 touch=left.z>right.z?left:right;
	if(p.x<meadow_bounds.x || p.z<meadow_bounds.y || p.x>meadow_bounds.z || p.z>meadow_bounds.w)return touch;
	vec4 best=touch;
	float largest=touch.z;
	for(int i=0;i<32;i++){
		vec4 b=wake_trail[i];float rb=wake_radius[i];
		float age=meadow_clock-b.w;
		if(rb<.01 || age<0. || age>2.85)continue;
		// Fast 2-instruction broad-phase reject prevents stutter when the 32-mark trail spans wide flower chunks.
		vec2 rel_b=p.xz-b.xz;
		float broad=rb+6.5;
		if(dot(rel_b,rel_b)>broad*broad || abs(p.y-b.y)>8.5)continue;
		int j=(i+31)%32;vec4 a=wake_trail[j];vec2 d=b.xz-a.xz;
		float d2=dot(d,d);
		bool linked=wake_radius[j]>.01 && b.w>a.w && b.w-a.w<.22 && d2<38. && d2>.0002;
		float u=linked?clamp(dot(p.xz-a.xz,d)/max(.0001,d2),0.,1.):1.;
		vec3 c=mix(a.xyz,b.xyz,u);
		float rad=mix(wake_radius[j],rb,u);
		vec2 rel=p.xz-c.xz;float k=length(rel)/max(rad,.01);
		if(k>1. || abs(p.y-c.y)>8.0)continue;
		float t=clamp((meadow_clock-mix(a.w,b.w,u))/mix(1.4,2.85,step(1.30,rb)),0.,1.);
		float force=(1.-smoothstep(.25,1.,t))*(1.-smoothstep(1.8,8.0,abs(p.y-c.y)));
		float core=(1.-smoothstep(.12,.78,k))*force;
		float ridge=smoothstep(.36,.74,k)*(1.-smoothstep(.74,1.,k))*force;
		float weight=core+.68*ridge;
		if(weight>largest){
			vec2 normal=linked?normalize(vec2(-d.y,d.x)):vec2(.9,.43);
			float side=dot(rel,normal)>=0.?1.:-1.;
			vec2 outward=normalize(rel+normal*side*.24+vec2(.0001));
			float rebound=1.+.28*sin(t*13.)*smoothstep(.18,.46,t);
			best=vec4(outward*(core*1.42+ridge*.38)*rebound,core,ridge);largest=weight;
		}
	}
	return best;
}


uniform sampler2D petal_response : filter_linear, repeat_enable;
uniform vec4 patch_center;
float patch_weight(vec3 pt){
    vec3 a=abs(pt-patch_center.xyz);
    float inner=1.-smoothstep(3.1,5.85,max(a.x,a.z));
    return patch_center.w*inner*(1.-smoothstep(3.25,5.95,a.y));
}
vec4 flower_furrow(vec3 p){
    float weight=patch_weight(p);
    if(weight<=0.)return old_furrow(p);
    vec2 turn=textureLod(petal_response,(p.xz*10.+.5)/128.,0.).rg;
    float size=min(1.,length(turn));
    vec4 soft=vec4(turn/1.65,size*size*.27,0.);
    if(weight>=1.)return soft;
    return mix(old_furrow(p),soft,weight);
}
vec4 skirt_push(vec3 p){
    float weight=patch_weight(p);
    if(weight>=1.)return vec4(0.);
    return old_skirt(p)*(1.-weight);
}

vec2 cluster_breeze(vec2 anchor,float seed,float t){
	if(foliage_wind<=0.)return vec2(0.);
	float a=fract(sin(dot(floor(anchor*3.0),vec2(17.37,41.15))+seed*21.3)*7365.17)*TAU;
	float b=fract(seed*43.51+cos(a)*.19)*TAU;
	return foliage_wind*vec2(.030*sin(t*.83+a)+.010*cos(t*1.91+b),.026*cos(t*.71+b)+.009*sin(t*2.11+a));
}
