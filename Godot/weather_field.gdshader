shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,skip_vertex_transform;
uniform sampler2D cover : repeat_disable,filter_linear;
uniform vec3 eye;
uniform float strength=0.0;
uniform int kind=0;
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;

varying float glaze;
varying float impact;
varying float filament;
uniform sampler2D low_spots : filter_linear_mipmap,repeat_enable;
varying float drip_visibility;
varying float alpha_seed;
varying float phase;
varying float lantern;
varying float world_y;
varying float cover_y;
float top_height(vec2 xz){
	if(abs(xz.x+12.45)<6.12 && xz.y>98.95 && xz.y<111.65){
		vec2 offset=xz-vec2(-12.45,105.3);
		vec2 q=vec2(dot(offset,vec2(-.758362,-.651834)),dot(offset,vec2(.651834,-.758362)));
		float h=-.01;
		if(abs(q.x)<4.49 && abs(q.y)<3.435)h=8.14-abs(q.x)*1.069;
		if(abs(q.x)<1.81 && q.y>2.63 && q.y<4.736)h=max(h,3.92-.682*abs(q.x));
		if(length(q+vec2(3.948,.745))<1.1576)h=max(h,5.45);
		return -10.55+h;
	}
	vec2 uv=(vec2(xz.x,-xz.y)+vec2(54.,84.))/vec2(108.,166.);
	vec2 packed=textureLod(cover,clamp(uv,vec2(.001),vec2(.999)),0.).rg;
	return (packed.r*(65280./65535.)+packed.g*(255./65535.))*54.-16.;
}
global uniform float rain_classic_mix;
#include "res://rain_station.gdshaderinc"
uniform sampler2D contact_ground : filter_linear,repeat_disable;
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	vec4 r=INSTANCE_CUSTOM;
	vec2 wind=vec2(-2.10,.54)+vec2(.65,-.31)*sin(r.z*37.+TIME*.31)+vec2(.34,.14)*sin(r.x*21.+TIME*.58);
	vec3 box=kind==1?vec3(22.,15.,22.):vec3(24.,17.,24.);
	if(kind==3)box=vec3(74.,28.,74.);
	if(kind==0)box=vec3(26.,18.,26.);
	float rate=kind==1?.74+r.w*.71:11.+r.w*4.;
	vec3 pt=r.xyz*box;
	vec3 center=eye+vec3(0.,2.1,0.);
	if(kind==2 || kind==5){
		float tick=kind==2?TIME*(1./mix(.55,.85,r.z))+r.y:TIME*(2.+r.y)+r.z*34.;
		phase=fract(tick);
		// Choose a site once per impact. A periodic tile can wrap only outside the visible shell.
		pt.xz=rain_station(r.xw*137.,floor(tick),eye.xz);
	}else if(kind!=6){
		pt.y-=TIME*rate;
		pt.xz+=kind==1?vec2(-.41,.23)*TIME:vec2(-2.10,.54)*TIME
			-vec2(.65,-.31)*cos(r.z*37.+TIME*.31)/.31-vec2(.34,.14)*cos(r.x*21.+TIME*.58)/.58;
		if(kind==1){pt.x+=.40*sin(TIME*1.13+r.x*39.);pt.z+=.27*cos(TIME*.91+r.z*28.);}
		pt=center+mod(pt-center+box*.5,box)-box*.5;
	}
	vec3 field_center=pt;
	cover_y=top_height(pt.xz);
	// Guard the entire flake against drift across either side of a roof seam.
	if(kind==1 && abs(pt.x)<22. && pt.z< -8. && pt.z> -32.){
		vec2 dx=vec2(.122,0.);
		cover_y=max(cover_y,max(max(top_height(pt.xz+dx),top_height(pt.xz-dx)),
			max(top_height(pt.xz+dx.yx),top_height(pt.xz-dx.yx))));
	}
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 high=INV_VIEW_MATRIX[1].xyz;
	if(kind!=2 && kind!=5)phase=fract(TIME*(1.3+r.z)+r.y);
	impact=0.;filament=0.;
	drip_visibility=1.;
	if(kind==2 || kind==5){
		vec2 chart=(vec2(pt.x,-pt.z)+vec2(246.,88.))/vec2(392.,360.);
		vec3 data=textureLod(contact_ground,clamp(chart,0.,1.),0.).rgb;
		float earth=dot(data.rg,vec2(65280.,255.)/65535.)*96.-32.;
		bool court=abs(pt.x)<53.8 && pt.z<83.8 && pt.z>-81.8;
		drip_visibility=data.b*float(all(greaterThan(chart,vec2(0.))) && all(lessThan(chart,vec2(1.))));
		if(court){
			drip_visibility*=1.-smoothstep(.16,.36,cover_y-earth);
			if(abs(pt.x)<9.3 && pt.z< -11.92 && pt.z> -24.)drip_visibility=0.;
		}else{cover_y=earth;}
	}
	vec3 stroke=normalize(vec3(-wind.x,rate,-wind.y));
	if(kind==0 || kind==3){
		vec3 view_pt=(VIEW_MATRIX*vec4(pt,1.)).xyz;
		vec3 view_motion=(mat3(VIEW_MATRIX)*vec3(wind.x,-rate,wind.y));
		float depth=max(.12,-view_pt.z);
		float pixel_world=(2.*depth/abs(PROJECTION_MATRIX[1][1]))/VIEWPORT_SIZE.y;
		// Perspective motion of the falling drop in the sensor plane, including camera pitch.
		vec2 down=view_motion.xy+view_pt.xy*view_motion.z/depth;
		float down_len=length(down);
		down=down_len>.001?down/down_len:vec2(0.,-1.);
		vec2 lateral=vec2(-down.y,down.x);
		float span=1.18*(kind==0?mix(.028,.068,r.y*r.y):mix(.012,.031,r.y))*VIEWPORT_SIZE.y;
		float width_px=kind==0?mix(1.15,1.65,r.x):mix(.90,1.30,r.x);
		vec2 xy=(lateral*VERTEX.x*width_px-down*VERTEX.y*span/max(.77,abs(down.y)))*pixel_world;
		pt+=right*xy.x+high*xy.y;
		drip_visibility=smoothstep(.45,2.,down_len);
	} else if(kind==5){
		vec2 soil=vec2(pt.x,-pt.z);
		float broad=textureLod(low_spots,mat2(vec2(.80,.60),vec2(-.60,.80))*soil*.026+vec2(.37,.19),0.).a;
		float fine=textureLod(low_spots,soil*.225,0.).b;
		float limits=mix(2.05,1.72,smoothstep(16.,17.,pt.z));
		bool paving=abs(pt.x)<limits && pt.z> -11.8 && pt.z<43.;
		float wet_spot=step(.35,smoothstep(.573,.694,.69*broad+.31*fine))*float(abs(pt.x)<13. && abs(pt.z)<12.);
		drip_visibility*=paving?1.:wet_spot;
		phase=fract(TIME*(2.+r.y)+r.z*34.);
		float arc=4.*phase*(1.-phase);
		pt.y=cover_y+.013+arc*(.026+.045*r.w);

		pt+=right*VERTEX.x*.0117+high*VERTEX.y*.02145;
	} else if(kind==6){
		vec3 anchor=MODEL_MATRIX[3].xyz;
		int repeat_id=INSTANCE_ID%7;
		cover_y=r.z*80.-32.;
		float height=max(.12,anchor.y-cover_y-.018);
		float fall_time=sqrt(2.*height/9.81);
		float cycle=fall_time+.32+.56*r.y;
		float seconds=mod(TIME+r.x*cycle,cycle)-.12;
		float drift_time=clamp(seconds,0.,fall_time);
		vec2 drift=vec2(0.);
		pt=anchor+vec3(drift.x,-4.905*drift_time*drift_time,drift.y);
		if(repeat_id==0){
			phase=clamp(seconds/fall_time,0.,1.);
			drip_visibility=smoothstep(-.12,.0,seconds)*(1.-smoothstep(fall_time-.009,fall_time,seconds));
			float size=(.013+.005*r.y)*mix(.28,1.,smoothstep(-.12,0.,seconds));
			bool corner=abs(anchor.x)>7.25 || abs(anchor.x)<.76 || abs(anchor.z-14.54)<.57;
			filament=float(corner && r.y<.43)*smoothstep(.04,.21,phase)*(1.-smoothstep(.53,.83,phase));
			float span=mix(size+.056*phase*phase,.235+.104*r.w,filament);
			pt+=right*VERTEX.x*mix(size,.0058,filament)+high*(VERTEX.y*span+.38*filament*span);
		}else{
			impact=1.;
			float age=max(0.,seconds-fall_time);
			float life=.19+.05*r.y;
			float angle=6.28318*(float(repeat_id)/5.+r.x+.035*sin(float(repeat_id)*3.7));
			vec2 spread=vec2(cos(angle),sin(angle))*(.32+.24*r.y)*age;
			pt+=vec3(spread.x,max(0.,(.92+.13*r.x)*age-4.905*age*age),spread.y);
			phase=clamp(age/life,0.,1.);
			drip_visibility=step(fall_time,seconds)*(1.-smoothstep(.55,1.,phase));
			if(repeat_id==6){
				impact=2.;
				pt=vec3(anchor.x,cover_y+.009,anchor.z)+vec3(VERTEX.x,0.,VERTEX.y)*(.023+.208*phase);
			}else{
				pt+=right*VERTEX.x*.014+high*VERTEX.y*.023;
			}
		}
	} else if(kind==1){
		float a=TIME*(.9+r.y)+r.z*15.;
		vec2 corner=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xy;
		pt+=(right*corner.x+high*corner.y)*(.022+.040*r.x);
	} else {
		pt.y=cover_y+.012;
		float diameter=mix(.055,.20,phase);
		pt+=vec3(VERTEX.x,0.,VERTEX.y)*(diameter/.83);
	}
	world_y=pt.y;
	float dist=length((kind==6?MODEL_MATRIX[3].xz:field_center.xz)-eye.xz);
	float shell=1.-smoothstep(8.,13.,dist);
	if(kind==3)shell=smoothstep(8.,15.,dist)*(1.-smoothstep(30.,43.,dist));
	if((kind==2 || kind==5))shell=smoothstep(.35,1.8,dist)*(1.-smoothstep(19.,24.,dist));
	if(kind==6)shell=1.-smoothstep(24.,39.,dist);
	alpha_seed=smoothstep(r.w*.94,r.w*.94+.055,strength)*shell;
	if(kind!=2 && kind!=5 && kind!=6)alpha_seed*=smoothstep(-.015,.065,world_y-cover_y);
	if(kind==1)alpha_seed*=smoothstep(1.1,2.8,length(pt-eye));
	if(kind==0)alpha_seed*=smoothstep(.78,2.45,length(pt-eye));
	float d=min(length(pt-vec3(3.62,1.9,-7.8)),length(pt-vec3(-3.62,1.9,-7.8)));
	d=min(d,min(length(pt-vec3(-3.1,3.1,-12.6)),length(pt-vec3(3.1,3.1,-12.6))));
	d=min(d,min(length(pt-vec3(-4.,1.9,8.7)),length(pt-vec3(4.,1.9,8.7))));
	lantern=(1.-smoothstep(.35,5.1,d))*shrine_weather.w;
	float backlight=smoothstep(.58,.95,dot(normalize(pt-eye),normalize(garden_sun)))*(1.-shrine_weather.w);
	glaze=mix(mix(.15,.28,r.x),mix(.34,.44,r.y),max(lantern,backlight));
	alpha_seed*=drip_visibility;
	VERTEX=(VIEW_MATRIX*vec4(pt,1.)).xyz;
	// Reject whole quads before rasterization. Each corner shares this centre test.
	bool hidden=shell<=.0 || strength<=r.w*.94 || drip_visibility<.001;
	if(kind==1)hidden=hidden || in_haiden(field_center) || field_center.y<cover_y+.052;
	if(kind==0 || kind==3)hidden=hidden || field_center.y+1.5<cover_y;
	POSITION=hidden?vec4(2.,2.,2.,1.):PROJECTION_MATRIX*vec4(VERTEX,1.);
}
void fragment(){
	vec2 c=UV-.5;
	float a=0.;
	if(kind==5){
		float beads=length(vec2(c.x,c.y*1.45));
		a=(1.-smoothstep(.025,.48,beads))*(1.-phase)*.43;
	}
	else if(kind==0 || kind==3){
		float transverse=1.-smoothstep(.045,.52,abs(c.x));
		float tail=UV.y*(1.-smoothstep(.91,1.,UV.y));
		float bead=.15*exp(-pow((UV.y-.88)*12.,2.));
		a=transverse*clamp(tail+bead,0.,1.)*1.35*glaze*(kind==3?.55:1.);
	}
	else if(kind==6){
		vec2 bead=vec2(c.x*2.,(UV.y-.68)*2.7);
		float glass=1.-smoothstep(.18,1.,length(bead));
		float trail=(1.-smoothstep(.02,.35,abs(c.x)))*UV.y;
		float fresnel=smoothstep(.19,.62,length(bead))*glass;
		float crystal=(.54*glass+.72*fresnel+.32*trail)*(.63+.16*glaze+.12*lantern);
		a=mix(crystal,.43*(1.-smoothstep(.09,.50,abs(c.x)))*sin(3.14159*UV.y),filament);
		if(impact>.5)a=(1.-smoothstep(.13,.5,length(c)))*(.57+.16*lantern);
		if(impact>1.5)a=(1.-smoothstep(.015,.081,abs(length(c)-.392)))*.175*(1.-phase);
	}
	else if(kind==1){
		float angle=atan(c.y,c.x);
		float arms=pow(.5+.5*cos(6.*angle+phase*.28),2.8);
		float crystal=.21+.20*arms+.032*sin(11.*angle+phase*5.);
		a=(1.-smoothstep(crystal-.09,crystal+.04,length(c)))*(.70+.15*phase);
	}
	else{
		float radial=length(c);
		float aa=clamp(fwidth(radial)*.64,.012,.087);
		float ring=1.-smoothstep(.008,.019+aa,abs(radial-.415));
		float echo=1.-smoothstep(.004,.012+aa,abs(radial-.282));
		float flash=(1.-smoothstep(.04,.28,radial))*(1.-smoothstep(0.,.17,phase));
		a=(ring+.36*echo*smoothstep(.08,.30,phase)+flash)*(.54+.04*lantern)*(1.-smoothstep(.15,1.,phase));
	}
	ALBEDO=mix(kind==1?vec3(.90,.95,1.):vec3(.61,.76,.89),vec3(.32,.45,.65),shrine_weather.w*.70);
	if(kind!=1){
		ALBEDO=mix(mix(vec3(.72,.84,.94),vec3(.23,.38,.58),shrine_weather.w),vec3(1.08,.74,.38),lantern);
	}
	if(kind==2){
		ALBEDO*=vec3(1.20,1.14,1.09);
		EMISSION=ALBEDO*(.11+.12*lantern);
	}
	if(kind==6)ALBEDO=mix(vec3(1.28,1.51,1.69)*(1.-.69*shrine_weather.w),vec3(1.95,1.18,.46),lantern);
	ALPHA=a*alpha_seed;
}
