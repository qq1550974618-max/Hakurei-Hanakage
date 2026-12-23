#include "res://kishi_level.gdshaderinc"
uniform sampler2D bank_contact : filter_linear_mipmap,repeat_disable;
uniform sampler2D bar_detail : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bar_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bar_ao : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D creek_chart : filter_linear,repeat_disable;
uniform sampler2D cobble_colour : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cobble_relief : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D creek_verge_cover : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bank_rock_base : source_color,filter_linear_mipmap,repeat_enable;

// Signed lateral distance from the sculpted bank, measured normal to the centreline.
float creek_distance(vec2 p){
	if(p.x< -196. || p.x>115.5 || p.y< -173. || p.y>112.)return 999.;
	float t=clamp((p.x+196.)/311.5,0.,1.);
	vec4 section=textureLod(creek_chart,vec2((t*1023.+.5)/1024.,.5),0.);
	float mid=dot(section.rg,vec2(65280.,255.))/65535.*400.-210.;
	return (abs(p.y-mid)-44.*section.b)*section.a;
}
void creek_finish(vec2 p,float ground_height,float d,vec3 eye,float rain,inout vec3 col,inout vec2 gradient,inout float rough,inout float ao,inout float spec){
	if(d>=34.)return;
	if(d>5.){
		vec2 chart=mat2(vec2(.83,.55),vec2(-.55,.83))*p;
		vec4 stone=texture(bank_rock_base,chart*.21);
		vec3 litter=texture(creek_verge_cover,p*.18+stone.rg*.12).rgb;
		float slope=length(gradient);
		float outcrop=smoothstep(.09,.24,dot(stone.rgb,vec3(.23,.65,.12))+.05*min(slope,1.));
		float cover=smoothstep(5.,11.,d)*(1.-smoothstep(21.,34.,d));
		vec3 humus=mix(litter*vec3(.68,.67,.49),litter*vec3(.82,1.11,.80),outcrop);
		col=mix(col,mix(humus,stone.rgb*vec3(.82,.88,.78),outcrop*.73),cover*.84);
		gradient+=vec2(stone.r-stone.g,stone.b-stone.g)*cover*.55;
		rough=mix(rough,.86-rain*.21,cover*.72);
		ao*=1.-cover*.12*(1.-outcrop);
	}
	if(d>=12.8)return;
	if(d>2.25){
		float edge_jitter=.64*sin(p.x*.29+p.y*.13)+.39*cos(p.y*.43-p.x*.16);
		float margin=d+edge_jitter;
		float fringe=smoothstep(2.25,4.8,margin)*(1.-smoothstep(7.,12.8,margin));
		vec3 creek_herb_rgb=texture(creek_verge_cover,p*.39+vec2(.19*sin(p.y*.36),.15*cos(p.x*.31))).rgb;
		col=mix(col,creek_herb_rgb*vec3(.91,1.13,.92),.82*fringe);
		rough=mix(rough,.84-.18*rain,fringe*.82);
		spec=mix(spec,.16+.12*rain,fringe);
	}
	if(d>=5.3)return;
	mat2 chart_rot=mat2(vec2(.906,.423),vec2(-.423,.906));
	vec2 uv=chart_rot*p*.41;
	vec2 parallax=clamp((chart_rot*eye.xz)/max(.32,abs(eye.y)),vec2(-2.3),vec2(2.3));
	float relief=texture(cobble_relief,uv).b;
	uv+=parallax*(relief-.48)*.016;
	vec4 grain=texture(cobble_relief,uv);
	vec3 dry=texture(cobble_colour,uv).rgb;
	float water=ground_height-kishi_stage(p.x);
	float bed=1.-smoothstep(-1.5,-.34,d);
	vec3 deep=dry*vec3(.44,.52,.56);
	vec2 normal=(grain.rg-.5)*2.;
	// Preserve deep bed material. No high frequency shoreline taps at depth.
	if(d<=-1.5){
		col=deep;
		gradient=mix(gradient,transpose(chart_rot)*normal,.91);
		rough=mix(.16+.12*(1.-grain.b),.075+.079*(1.-grain.b),rain);
		ao=.60+.40*grain.a;
		spec=.47;
		return;
	}
	vec3 seam=texture(bank_rock_base,chart_rot*p*.136).rgb;
	vec2 r=chart_rot*p*(1./1.32)+seam.rg*.13;
	vec3 patch=texture(bar_detail,r*.18+vec2(.319,.17)).rgb;
	float h=texture(bar_detail,r).b;
	r+=parallax*(h-.31)*.012;
	vec3 chips=texture(bar_detail,r).rgb;
	float occlusion=texture(bar_ao,r).r;
	vec2 chip_n=texture(bar_normal,r).rg*2.-1.;
	float drift=.45*sin(p.x*.66+p.y*.42)+.29*cos(p.y*1.18-p.x*.52)+.24*cos(p.y*.97+p.x*1.81);
	float broken=clamp(drift+(seam.g-.24)*1.32+(patch.b-.36)*.43,-1.,1.);
	float edge=1.-smoothstep(1.38,4.25,d+.96*broken+(chips.b-.31)*.41);
	float gravel=smoothstep(-.63,.54,broken+.14*patch.r+.13);
	float wet=1.-smoothstep(.015,.41,water+(chips.b-.35)*.059+broken*.045);
	vec3 bank_silt=mix(vec3(.134,.103,.069),vec3(.265,.227,.164),.39+.38*gravel+.14*patch.g);
	bank_silt*=clamp(.72+seam*1.12,vec3(.78),vec3(1.27));
	vec3 pebble=mix(vec3(.117,.124,.129),vec3(.39,.332,.26),chips.g);
	vec3 sediment=mix(bank_silt,pebble,chips.r*(.44+.53*gravel));
	sediment*=.89+.22*chips.b;
	// In-metre footprint of the surveyed rocks and tree bases. Fade the
	// footprint with the same verge mask, without darkening the underwater bed.
	vec2 contacts=texture(bank_contact,(p+vec2(198.,0.))/vec2(288.,108.)).rg;
	float roots=contacts.g*smoothstep(.055,.44,water);
	float humus_mix=clamp(roots*(.82+.48*chips.r+.29*patch.r),0.,.86);
	sediment=mix(sediment,sediment*vec3(.52,.57,.46)+vec3(.013,.019,.004)*chips.g,humus_mix);
	vec3 ink=mix(sediment,dry,.072+.14*gravel)*mix(vec3(1.),vec3(.43,.52,.60),wet);
	ink*=1.-.38*contacts.r;
	col=mix(col,mix(ink,deep,bed),edge);
	vec2 bank_slope=chip_n*(.42+.38*gravel)+.14*normal;
	gradient=mix(gradient,transpose(chart_rot)*mix(bank_slope,normal,bed),edge*.91);
	float sheen=mix(.77+.09*(1.-chips.b),.26+.1*(1.-chips.b),wet);
	rough=mix(rough,mix(mix(sheen,.16+.12*(1.-grain.b),bed),.075+.079*(1.-grain.b),rain),edge);
	ao=mix(ao,mix((.48+.52*occlusion)*(1.-.47*contacts.r),.60+.40*grain.a,bed),edge);
	spec=mix(spec,mix(.19,.47,wet),edge);
}
