shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://character_appearance.gdshaderinc"
uniform bool garment=false;
uniform sampler2D broom_top : filter_linear,repeat_disable;
uniform sampler2D waist_drape : filter_nearest,repeat_disable;
uniform float tail_bank=0.;
uniform vec3 thigh_top[2];
uniform mat3 hip_rotation=mat3(1.0);
uniform vec3 thigh_knee[2];
uniform vec3 thigh_ankle[2];
uniform bool arm_corrective=false;
uniform bool vest_lining=false;
uniform mat4 chest_from_pose;
uniform sampler2D arm_kernel : filter_nearest,repeat_disable;
uniform vec4 arm_rows[300];
vec4 arm_record(int address){
	return texelFetch(arm_kernel,ivec2(address%1024,address/1024),0);
}
// Restore local rest-shape detail after skinning using area-weighted neighbouring joint transforms.
vec3 arm_offset(int vertex){
	int base=vertex*10;
	vec4 a=arm_record(base);
	if(a.x<-.5)return vec3(0.);
	vec4 b=arm_record(base+1);
	vec3 d=vec3(0.);
	for(int i=0;i<8;i++){
		int j=3*int(i<4?a[i]:b[i-4]);
		vec4 moment=arm_record(base+2+i);
		d+=vec3(dot(arm_rows[j],moment),dot(arm_rows[j+1],moment),dot(arm_rows[j+2],moment));
	}
	return d*min(1.,.045/max(.00001,length(d)));
}
uniform bool seat_active=false;
uniform float flight_pull=0.;
uniform float cloth_time=0.;
uniform float support_mix=0.;
uniform bool floor_sitting=false;
uniform sampler2DArray floor_shape : filter_linear,repeat_disable;
uniform sampler2D skirt_layers : filter_nearest,repeat_disable;
uniform sampler2D knee_silhouette : filter_linear,repeat_enable;
uniform float floor_frame=0.;
uniform mat4 floor_body_from_world;
uniform vec3 support_center;
uniform vec2 support_size;
uniform mat4 broom_to_world;
uniform mat4 world_to_broom;
// The identical tapered shaft, ferrule and brush profile is used in Blender.
vec3 contact(vec3 p,vec3 a,vec3 b,float r0,float r1){
	vec3 ab=b-a;
	float t=clamp(dot(p-a,ab)/dot(ab,ab),0.,1.);
	vec3 center=a+t*ab;
	vec3 delta=p-center;
	float radius=mix(r0,r1,t)+.008;
	float d=length(delta);
	if(d<radius){p=center+normalize(delta+vec3(.00006,.00022,.00001))*radius;}
	return p;
}
// Fifteen rows of sixteen maps cover the original animated knees, shins and shoes.
vec3 limb_support(vec2 local_xz){
	vec2 uv=clamp(local_xz/1.28+.5,vec2(.5/192.),vec2(1.-.5/192.));
	float a=floor(floor_frame),b=min(a+1.,239.);
	return mix(textureLod(floor_shape,vec3(uv,a),0.).rgb,
		textureLod(floor_shape,vec3(uv,b),0.).rgb,fract(floor_frame));
}
float leg_clearance(vec3 p,vec3 outward,vec3 a,vec3 b,float top_radius,float end_radius){
	vec3 ab=b-a;
	if(dot(ab,ab)<.01)return 0.;
	vec3 projected_axis=ab-outward*dot(ab,outward);
	vec3 rel=p-a;
	float u=clamp(dot(rel,projected_axis)/max(.0001,dot(projected_axis,projected_axis)),0.,1.);
	vec3 center=mix(a,b,u);
	vec3 to_center=center-p;
	float depth=dot(to_center,outward);
	float miss=length(to_center-outward*depth);
	float r=mix(top_radius,end_radius,u);
	float span=sqrt(max(.0,r*r-min(miss*miss,r*r*.94)));
	return max(0.,depth+span)*(1.-smoothstep(r*.97,r*1.37,miss));
}
void vertex(){
	// Project the down-growing local direction onto each lock; the alternate
	// vector remains well defined at the top of the scalp.
	vec3 strand=vec3(.12,-1.,.11)-NORMAL*dot(NORMAL,vec3(.12,-1.,.11));
	strand_axis=normalize(MODELVIEW_NORMAL_MATRIX*normalize(strand+vec3(.0001)));

	if(arm_corrective)VERTEX+=arm_offset(VERTEX_ID);
	if(portrait || head_complexion){
		vec3 radial=VERTEX-skull_center;
		vec3 dome=normalize(radial*vec3(1.,.91,1.04)+vec3(.00001));
		float head_mask=projected_face ? (UV2.y>.002 ? 1. : 0.) : (portrait?1.:1.-smoothstep(.124,.176,length(radial)));
		NORMAL=normalize(mix(NORMAL,dome,.86*head_mask));
	}
	if(vest_lining){
		vec3 bind=(chest_from_pose*vec4(VERTEX,1.)).xyz;
		float seam=smoothstep(.059,.093,abs(bind.x))*smoothstep(1.235,1.318,bind.y);
		VERTEX+=transpose(mat3(chest_from_pose))*vec3(-sign(bind.x)*.026,-.014,-bind.z*.065)*seam;
	}
	if(garment && support_mix>.001){
		vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		vec2 fabric=texelFetch(skirt_layers,ivec2(VERTEX_ID%512,VERTEX_ID/512),0).rg;
		int layer=int(round(fabric.r*255.));
		float clearance=layer==1?0.:(layer==0?.004:(layer==2?.019:.026));
		vec2 margin=support_size-abs(p.xz-support_center.xz);
		float cover=smoothstep(-.028,.010,min(margin.x,margin.y));
		float furniture_gap=.004+(floor_sitting?0.:.55*clearance);
		float raised=p.y+max(0.,support_center.y+furniture_gap-p.y)*cover*support_mix;
		if(floor_sitting){
			vec3 local=(floor_body_from_world*vec4(p,1.)).xyz;
			float cloth_weight=support_mix;
			vec3 guide=limb_support(local.xz);
			local.xz+=(guide.gb*255.-128.)/380.*(.10*cloth_weight);
			// Let the free hem hang in front of bent knees before it meets the height field.
			float folding=floor_frame<80. ? smoothstep(2.,16.,floor_frame)*(1.-smoothstep(54.,72.,floor_frame))
				: smoothstep(166.,185.,floor_frame)*(1.-smoothstep(224.,238.,floor_frame));
			float radius=length(local.xz);
			vec2 radial=local.xz/max(.015,radius);
			float angle=atan(radial.y,radial.x)/TAU;
			float knee=textureLod(knee_silhouette,vec2(angle,(floor_frame+.5)/240.),0.).r;
			float free_edge=fabric.g*smoothstep(.07,.17,radius);
			float rim=layer==1?.053:(layer==0?.075:.087);
			local.xz+=radial*max(0.,knee+rim-radius)*free_edge*folding*cloth_weight;
			if(layer==1){
				local.xz-=local.xz/max(length(local.xz),.10)*.012*cloth_weight;
				local.y-=.008*cloth_weight;
				p.y-=.008*cloth_weight;
				raised=max(p.y,support_center.y+.003);
			}
			p.xz=(inverse(floor_body_from_world)*vec4(local,1.)).xz;
			float spacing=1.28*1.5/192.;
			float left=limb_support(local.xz-vec2(spacing,0.)).r;
			float right=limb_support(local.xz+vec2(spacing,0.)).r;
			float back=limb_support(local.xz-vec2(0.,spacing)).r;
			float front=limb_support(local.xz+vec2(0.,spacing)).r;
			float height=.8*(limb_support(local.xz).r*.40+.15*(left+right+back+front));
			float gap=layer==1?0.:(layer==0?.012:(layer==2?.028:.036));
			float lift=max(0.,height+gap-local.y)*cloth_weight;
			// A hard max maps every submerged fold to exactly the same depth.
			// This smooth contact remains ordered across both sides of the cloth.
			float barrier=max(support_center.y+furniture_gap,p.y+height+gap-local.y);
			float separation=p.y-barrier;
			float softness=.047*(1.-smoothstep(.10,.20,separation));
			float supported=barrier+.5*(separation+sqrt(separation*separation+softness*softness));
			raised=mix(raised,supported,cloth_weight);
			if(lift>.002){
				vec3 slope=vec3(.8*(left-right),2.*spacing,.8*(back-front));
				vec3 normal=normalize(transpose(mat3(floor_body_from_world*MODEL_MATRIX))*slope);
				NORMAL=normalize(mix(NORMAL,normal,smoothstep(.002,.052,lift)*.70));
			}
		}
		p.y=raised;
		VERTEX=(inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
	}
	vec4 ties=vec4(0.);
	if(garment){
		ties=texelFetch(waist_drape,ivec2(VERTEX_ID%512,VERTEX_ID/512),0);
		float side=cos((ties.a-.5)*TAU);
		float stream=seat_active?flight_pull:0.;
		float wave=sin(cloth_time*(seat_active?5.8:2.3)-ties.r*3.6+side*2.);
		float flutter=ties.r*ties.r;
		// The existing waist-knot stays pinned. Loose ends lift away from the supporting dress.
		VERTEX+=flutter*vec3(side*(.002+.005*stream)+tail_bank*.016*stream,
			.002*wave+stream*(.011+.007*wave),-(.003+stream*(.023+.009*wave)));
	}
	if(garment && !seat_active && support_mix<.001){
		float rear=ties.g*smoothstep(.61,.81,VERTEX.y)*(1.-smoothstep(.98,1.07,VERTEX.y));
		VERTEX.z+=.012*rear;
		VERTEX.y-=.005*rear;
	}
	if(garment && seat_active){
		float back=ties.g;
		// Let the rear fold descend around the shaft; keep the volume occupied by both thighs.
		if(back>.001){
			VERTEX.z+=back*(.023+.025*flight_pull);
			VERTEX.y-=back*(.014+.018*flight_pull);
			for(int i=0;i<2;i++){
				if(length(thigh_top[i]-thigh_knee[i])>.1){
					VERTEX=contact(VERTEX,thigh_top[i],thigh_knee[i],.079,.057);
					VERTEX=contact(VERTEX,thigh_knee[i],thigh_ankle[i],.055,.042);
				}
			}
		}
		// Resolve the folded skirt outwards from the hips. A nearest-point push can
		// send a front pleat behind a thigh once the leg has crossed its surface.
		float a=(ties.a-.5)*TAU;
		vec3 outward=normalize(hip_rotation*vec3(cos(a),.08,sin(a)));
		vec2 across=(thigh_knee[0].xz+thigh_knee[1].xz)-(thigh_top[0].xz+thigh_top[1].xz);
		across/=max(.04,length(across));
		float lap=smoothstep(-.51,.72,dot(outward.xz,across));
		float drape=smoothstep(.10,.94,ties.b);
		VERTEX+=drape*vec3(across.x*lap*.022,-mix(.011,.039,lap),across.y*lap*.022);
		float allowance=0.;
		for(int i=0;i<2;i++){
			allowance=max(allowance,leg_clearance(VERTEX,outward,thigh_top[i],thigh_knee[i],.095,.073));
		}
		VERTEX+=outward*(.066*(1.-exp(-allowance/.066)));
		vec3 p=(world_to_broom*MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		float hem=(1.-smoothstep(.68,.91,p.y))*smoothstep(.16,.46,p.y);
		p.z-=flight_pull*hem*(mix(.075,.030,back)+.013*sin(p.x*28.+cloth_time*9.));
		float footprint=smoothstep(-1.30,-1.08,p.z)*(1.-smoothstep(.24,.38,p.z))
			*(1.-smoothstep(.205,.30,abs(p.x)));
		float ceiling=textureLod(broom_top,clamp((p.xz-vec2(-.38,-1.65))/vec2(.76,2.96),vec2(0.),vec2(1.)),0.).r;
		float straw=1.-smoothstep(-.73,-.29,p.z);
		float surface=.2+.90*ceiling+mix(.020,.041,straw)+.008*straw*(1.-smoothstep(.045,.18,abs(p.x)));
		float brush_weight=footprint*smoothstep(.13,.46,ceiling);
		float touch=brush_weight*(1.-smoothstep(.012,.085,p.y-surface));
		p.y+=flight_pull*hem*(.014+.011*sin(p.z*22.-cloth_time*11.))*(1.-touch);
		if(p.z> -1.56 && p.z<1.28 && abs(p.x)<.39){
			float dist=abs(p.x+.034*p.z);
			float cover=(1.-smoothstep(.027,.104,dist))*(1.-smoothstep(.12,.29,abs(p.z-.04)))*smoothstep(.59,.754,p.y);
			p.y+=max(0.,.831+.154*p.z-p.y)*cover;
			p=contact(p,vec3(0,.960,1.27),vec3(-.011,.870,.59),.021,.030);
			p=contact(p,vec3(-.011,.870,.59),vec3(0,.819,.19),.030,.035);
			p=contact(p,vec3(0,.819,.19),vec3(0,.783,-.071),.040,.048);
			p=contact(p,vec3(0,.783,-.071),vec3(.013,.733,-.34),.048,.061);
			p=contact(p,vec3(.013,.733,-.34),vec3(.023,.649,-.70),.061,.156);
			p=contact(p,vec3(.023,.649,-.70),vec3(.019,.594,-.94),.156,.204);
			p=contact(p,vec3(.019,.594,-.94),vec3(.013,.562,-1.53),.198,.243);
			// A rear-facing pleat can reach the underside of a capsule. Support the
			// cloth passing over the saddle using the top of the actual bound shaft.
			float upper=smoothstep(-.066,.032,p.y-(.663+.13*p.z));
			float gap=surface-p.y;
			// The broad shoulder of the brush supports each fabric layer without a Z cutoff.
			float rise=.5*(gap+sqrt(gap*gap+.000012));
			p.y+=rise*upper*brush_weight;
		}
		VERTEX=(inverse(MODEL_MATRIX)*broom_to_world*vec4(p,1.)).xyz;
	}
	reflected_h=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
	reflection_pass=(CAMERA_VISIBLE_LAYERS & 131072u)==0u && (CAMERA_VISIBLE_LAYERS & 524288u)!=0u ? 1. : 0.;
}
