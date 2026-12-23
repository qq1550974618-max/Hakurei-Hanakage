uniform vec3 miko_shaft_origin;
uniform vec3 miko_shaft_up;
uniform vec3 miko_shaft_side;
uniform float miko_left_hand;
uniform float miko_working;
uniform vec3 miko_palm_dirs[2];
uniform vec3 miko_chest;
uniform vec3 miko_chest_up;
uniform vec3 miko_chest_front;
uniform vec3 sleeve_spine[14];
uniform vec3 sleeve_vertical[14];
const float sleeve_x[7]=float[7](.22,.30,.36,.42,.49,.55,.59);

vec3 sleeve_tangent(int side,int j){
	int lo=max(0,j-1),hi=min(6,j+1);
	return (sleeve_spine[side+hi]-sleeve_spine[side+lo])/(sleeve_x[hi]-sleeve_x[lo]);
}
vec3 miko_sleeve_panel(vec3 skinned,vec2 pattern,float station){
	float sign_x=pattern.x>.75 ? 1. : -1.;
	int side=sign_x>0. ? 0 : 7;
	if(distance(sleeve_spine[side],sleeve_spine[side+2])<.001)return skinned;
	float x=.20+.45*station;
	int j=0;
	for(int i=1;i<6;i++){if(x>=sleeve_x[i])j=i;}
	float t=clamp((x-sleeve_x[j])/(sleeve_x[j+1]-sleeve_x[j]),0.,1.);
	vec3 center=mix(sleeve_spine[side+j],sleeve_spine[side+j+1],t);
	vec3 axial=normalize(mix(sleeve_tangent(side,j),sleeve_tangent(side,j+1),t));
	vec3 vertical=mix(sleeve_vertical[side+j],sleeve_vertical[side+j+1],t);
	vertical=normalize(vertical-axial*dot(vertical,axial));
	vec3 across=sign_x*cross(axial,vertical);
	float dy=pattern.y-.64;
	float dz=(pattern.x-(sign_x>0. ? .85 : .69))/.48;
	float tube_dy=max(dy,-.052);
	float hang=max(0.,-dy-.052);
	vec3 neg_up=-vertical;
	float lift=smoothstep(-.78,.20,neg_up.y)*.94;
	float bend_h=lift*smoothstep(0.,.085,hang);
	vec3 gdir=normalize(vec3(sign_x*.36,-1.,-.20));
	vec3 hdir=normalize(mix(neg_up,gdir,bend_h));
	vec3 p=center+tube_dy*vertical+hang*hdir+dz*across;
	vec2 off=p.xz-miko_hips.xz;
	float rr=length(off);
	vec2 un=off/max(rr,.0001);
	float hh=p.y-miko_hips.y+.85;
	float sk_r=.145+clamp(.99-hh,0.,.50)*.54;
	float need=max(0.,sk_r-rr)*smoothstep(0.,.08,hang)*(1.-smoothstep(1.03,1.12,hh));
	p.xz+=un*need;
	// Only the lower hem receives the small delayed motion of the drape bones.
	p+=.09*clamp(skinned-p,vec3(-.022),vec3(.022))*smoothstep(.08,.18,-dy);
	// The inner fold stays on the arm side of the shaft, including between pattern vertices.
	float along=dot(p-miko_shaft_origin,miko_shaft_up);
	vec3 radial=p-miko_shaft_origin-along*miko_shaft_up;
	vec3 arm_side=center-miko_shaft_origin;
	arm_side-=miko_shaft_up*dot(arm_side,miko_shaft_up);
	arm_side/=max(.0001,length(arm_side));
	float near_cane=(1.-smoothstep(.052,.094,length(radial)))*smoothstep(.40,.47,along)*(1.-smoothstep(1.34,1.39,along));
	return p+arm_side*max(0.,.035-dot(radial,arm_side))*near_cane;
}

vec3 miko_fingers(vec3 p,float hand,bool wrist){
	float along=dot(p-miko_shaft_origin,miko_shaft_up);
	float offset=.003*clamp((along-.486)/.336,0.,1.)*clamp((1.214-along)/.392,0.,1.);
	vec3 axis=miko_shaft_origin+along*miko_shaft_up+offset*miko_shaft_side;
	vec3 radial=p-axis;
	float radius=length(radial);
	bool left=hand>.75;
	float angle=(hand-(left ? .79 : .56))*(2.42/.175)-.42;
	vec3 palm=miko_palm_dirs[left ? 1 : 0];
	vec3 outward=palm*cos(angle)+cross(palm,miko_shaft_up)*sin(angle);
	if(wrist){
		float delta=clamp(.0189-dot(radial,outward),0.,.023)*(1.-smoothstep(.037,.056,radius));
		return p+outward*delta;
	}
	float joint_dist=min(min(abs(along-.718),abs(along-.910)),min(abs(along-1.118),abs(along-1.310)));
	joint_dist=min(joint_dist,abs(along-.510));
	float margin=.0189+.0018*(1.-smoothstep(.006,.030,joint_dist));
	margin-=.0027*smoothstep(.97,1.,miko_working)*smoothstep(.006,.030,joint_dist);
	float grip=(left ? miko_left_hand : 1.)*(1.-smoothstep(.105,.165,radius));
	return p+outward*max(0.,margin-dot(radial,outward))*grip;
}
vec3 miko_over_collar(vec3 p){
	vec3 local=p-miko_chest;
	float height=1.115+dot(local,miko_chest_up);
	float depth=dot(local,miko_chest_front);
	float lift=.90*max(0.,.137-depth)*(1.-smoothstep(1.310,1.365,height));
	return p+miko_chest_front*lift;
}
vec3 miko_behind_collar(vec3 p){
	vec3 local=p-miko_chest;
	float h=1.115+dot(local,miko_chest_up);
	float d=dot(local,miko_chest_front);
	float weight=(1.-smoothstep(1.317,1.38,h))*(1.-smoothstep(.045,.095,d));
	return p-miko_chest_front*(.92*max(0.,d+.133)*weight);
}
// Horizontal support of an inclined limb capsule at this cloth vertex's height.
float miko_section(vec3 p,vec2 center,vec2 normal,vec3 top,vec3 end,float r0,float r1){
	float height=max(.045,top.y-end.y);
	float t=clamp((top.y-p.y)/height,0.,1.);
	float r=mix(r0,r1,t);
	float dy=max(max(p.y-top.y,end.y-p.y),0.);
	float cap=sqrt(max(0.,r*r-dy*dy));
	vec2 at=mix(top.xz,end.xz,t);
	float slope=dot(top.xz-end.xz,normal)/height;
	return dy<r ? dot(at-center,normal)+cap*sqrt(1.+slope*slope) : 0.;
}
vec3 miko_clearance(vec3 p,float part,vec3 hips,vec3 top[2],vec3 knee[2],vec3 ankle[2]){
	vec2 v=p.xz-hips.xz;
	float r=length(v);
	vec2 normal=v/max(r,.0001);
	float h=p.y-hips.y+.85;
	float leg=0.;
	for(int i=0;i<2;i++){
		if(distance(top[i],hips)>.26 || distance(top[i],knee[i])>.48 || distance(knee[i],ankle[i])>.47)continue;
		leg=max(leg,miko_section(p,hips.xz,normal,top[i],knee[i],.103,.069));
		leg=max(leg,miko_section(p,hips.xz,normal,knee[i],ankle[i],.069,.050));
	}
	float reach=leg+.023;
	float fade=1.-smoothstep(.935,1.035,h);
	if(part>.5){
		float shell=.128+clamp(.993-h,0.,.47)*.51;
		float turn=max(0.,dot(ankle[0].xz-hips.xz,normal));
		turn=max(turn,dot(ankle[1].xz-hips.xz,normal));
		shell+=max(0.,.974-h)*(.052+.63*turn);
		reach=max(reach+.043,shell+.059);
		fade=1.-smoothstep(1.04,1.115,h);
	}
	float gap=reach-r;
	float correction=.5*(gap+sqrt(gap*gap+.000012));
	if(part<.5){
		correction=min(correction,.12);
		p.xz=hips.xz+normal*min(.42,r+correction*fade);
	}else{
		p.xz+=normal*correction*fade;
	}
	return p;
}
