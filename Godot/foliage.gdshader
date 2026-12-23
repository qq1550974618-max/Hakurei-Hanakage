shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "res://walk_detail.gdshaderinc"
global uniform vec2 kozue_art;

uniform sampler2D ink : source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool acer_leaf=false;
uniform bool raceme=false;
uniform sampler2D spring_cavity : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool is_card=false;
uniform bool on_ground=false;
uniform bool crown=false;
uniform bool soft_leaf=false;

uniform bool measured_grass=false;
uniform bool bank_tuft=false;

varying float leaf_tone;
varying float root_h;
uniform bool warm_petals=false;
uniform bool blossom=false;
uniform bool bamboo_blade=false;
uniform bool painted_grass=false;
uniform vec4 wake_0=vec4(0.0,-1000.0,0.0,0.0);
uniform vec4 wake_1=vec4(0.0,-1000.0,0.0,0.0);
uniform vec4 wake_2=vec4(0.0,-1000.0,0.0,0.0);
uniform vec4 wake_3=vec4(0.0,-1000.0,0.0,0.0);
uniform vec3 flight_direction=vec3(0.0,0.0,-1.0);
uniform float wind_pressure=0.;
#include "res://meadow_wind.gdshaderinc"
varying float bend_light;
varying vec2 meadow_press;
varying float camera_clear;
global uniform vec4 shrine_weather;
global uniform vec4 omote_art;
uniform bool omote_yoshino=false;
#include "res://canopy_light.gdshaderinc"
global uniform float nte_noon_mix;
varying float rear_glow;
varying float blossom_transmission;
varying float snow_up;
vec3 gust_at(vec3 wp,vec4 wake) {
	vec3 diff=wp-wake.xyz;
	float pressure=mix(1.,2.45,wind_pressure);
	float radius=(2.0+wake.w*1.6)*pressure;
	float influence=(1.0-smoothstep(.1,radius,length(diff.xz)))*(1.0-smoothstep(.35,(on_ground?3.45:4.1)*pressure,abs(diff.y)))*wake.w*pressure;
	vec2 axis=normalize(diff.xz+flight_direction.xz*.54+vec2(.001));
	return vec3(axis.x,-.32,axis.y)*influence;
}
#include "res://plant_snow.gdshaderinc"
void vertex(){
	vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	rear_glow=smoothstep(24.,34.,-wp.z)*(1.-smoothstep(66.,77.,-wp.z))*(1.-smoothstep(14.,25.,abs(wp.x)));
	blossom_transmission=0.;
	if(crown){
		vec3 leaf_axis,depth_terms;
	canopy_frame(VERTEX,MODEL_NORMAL_MATRIX,mat3(VIEW_MATRIX),blossom?.23:.12,leaf_axis,depth_terms);
	outward_vs=leaf_axis;crown_depth=depth_terms;
	}else{
		outward_vs=vec3(0.,1.,0.);crown_depth=vec3(.5);
	}
	if(blossom){
		vec3 outer=normalize(MODEL_NORMAL_MATRIX*normalize(vec3(VERTEX.x,.35+VERTEX.y*.11,VERTEX.z)));
		vec3 sun_axis=normalize(garden_sun);
		float back_view=smoothstep(.09,.87,dot(normalize(wp-CAMERA_POSITION_WORLD),sun_axis));
		blossom_transmission=smoothstep(-.40,.68,dot(outer,sun_axis))*(.20+.80*back_view);
	}
	float blade_h=measured_grass ? smoothstep(0.,.31,VERTEX.y) : (bank_tuft)
		? smoothstep(.005,bank_tuft?.25:.19,VERTEX.y)
		: (on_ground ? clamp(1.-UV.y,0.,1.) : clamp(UV.y,0.,1.));
	float anchor=on_ground?blade_h:(crown?clamp((VERTEX.y-1.5)*.135,0.,1.)*(is_card?(.20+.80*clamp(UV.y,0.,1.)):1.):1.0);
	root_h=blade_h;
	leaf_tone=.5+.5*sin(.43*wp.x+.68*wp.z+.31*wp.y);

	float breeze=sin(wp.x*.68+wp.z*.31+TIME*1.42)+.37*sin(wp.x*2.31-wp.z+TIME*2.76);
	breeze*=foliage_wind*(on_ground?1.:1.-smoothstep(16.,54.,distance(wp,detail_origin(CAMERA_POSITION_WORLD))));
	vec3 kick=vec3(0.);
	if(!on_ground && wake_0.w+wake_1.w+wake_2.w+wake_3.w>.0001){
		kick=gust_at(wp,wake_0)+gust_at(wp,wake_1)*.60+gust_at(wp,wake_2)*.36+gust_at(wp,wake_3)*.20;
	}
	vec3 offset=anchor*(vec3(.025,.004,.013)*breeze+kick*(on_ground?.43:.37));
	meadow_press=vec2(0.);
	if(on_ground){
		float stem_length=(bank_tuft||measured_grass)?max(0.,VERTEX.y)*length(MODEL_MATRIX[1].xyz):blade_h*.47;
		vec3 root=wp-vec3(0.,stem_length,0.);
		vec4 furrow=flower_furrow(root);
		meadow_press=furrow.zw;
		offset=bend_plant(wp,root,furrow.xy*1.50+vec2(.080,.052)*breeze)-wp;
	}
	VERTEX+=inverse(mat3(MODEL_MATRIX))*offset;
	bend_light=min(1.,length(kick))*anchor;
	snow_up=branch_load(wp,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
	camera_clear=(crown || bamboo_blade)?smoothstep(.52,bamboo_blade?3.15:2.70,length(wp-CAMERA_POSITION_WORLD)):1.;
}
void fragment(){
	vec4 texel=texture(ink,UV);
	vec3 col=tint.rgb*texel.rgb;
	if(is_card){
		float far_mix=smoothstep(16.,86.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
		if(blossom){
			// Soft fluffy rounded sakura clouds under MSAA 4x + FXAA (no harsh polygonal scissor edges).
			float a_soft=mix(texel.a,texture(ink,UV,mix(.35,.95,far_mix)).a,mix(.52,.82,far_mix));
			ALPHA=a_soft*camera_clear;
			ALPHA_SCISSOR_THRESHOLD=.27-far_mix*.08;
			col=tint.rgb*soft_pigment(ink,UV,texel,mix(.42,1.05,far_mix));
			float ks=kozue_art.y*(1.-smoothstep(4.,20.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD))));
			float surface_petals=smoothstep(.34,.96,a_soft);
			col*=1.+ks*(.046*(surface_petals-.68)+.064*clamp(texel.g-.55,-.4,.4));
		} else {
			ALPHA=texel.a*camera_clear;
			ALPHA_SCISSOR_THRESHOLD=.42-far_mix*.064;
			ALPHA_ANTIALIASING_EDGE=.30-far_mix*.092;
			ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(ink,0));
		}
	} else {
		ALPHA=camera_clear;ALPHA_SCISSOR_THRESHOLD=.46;
	}
	col*=1.-shrine_weather.x*(blossom?.065:.14);
	if(soft_leaf){
		float lum=dot(col,vec3(.21,.72,.07));
		col=mix(vec3(lum),col,.87)*mix(vec3(.71,.86,.84),vec3(1.11,1.09,.88),leaf_tone);
	}
	if(crown){
		vec3 n=normalize(outward_vs);
		// Godot already orients both faces in the fragment stage. A second flip
		// makes adjacent slices alternate between gold and black at grazing angles.
		vec3 base_n=NORMAL;

		NORMAL=normalize(mix(base_n,n,blossom?.88:.49)+vec3(.0001));
		AO=mix(volume_ao(crown_depth,blossom),1.,blossom?.28:0.);
		AO_LIGHT_AFFECT=blossom?.24:.57;
	}
	if(bamboo_blade){col*=mix(vec3(.56,.69,.49),vec3(.88,.94,.67),UV.y*.55+leaf_tone*.45);}
	if(blossom){
		float value=dot(col,vec3(.21,.72,.07));
		// Richer rosy cherry-blossom pink that stays delicate and never blows out white under permanent Cinema bloom.
		vec3 petal=mix(vec3(.78,.455,.605),vec3(.92,.695,.755),smoothstep(.15,.86,value));
		col=mix(col,petal*(.52+.44*value),.74);
	}
	if(crown && !bamboo_blade)col*=volume_tint(crown_depth,blossom);
	if(omote_yoshino && blossom && omote_art.y>.5){
		// Violet-turning inner panicles, coral calyxes and warm outer edges. Preserve the alpha mask.
		float om_sky=smoothstep(.17,.91,.55*crown_depth.x+.35*crown_depth.z+.10*leaf_tone);
		vec3 om_at=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		float om_lobes=sin(dot(om_at,vec3(2.4,3.7,-1.66))+.70*sin(om_at.z*5.8))*.26+
			cos(dot(om_at,vec3(4.1,-2.47,3.16)))*.19+.5;
		float om_petal=clamp(.42*om_sky+.32*om_lobes+.16*leaf_tone+.12*texel.g,.0,1.);
		vec3 om_mother=mix(vec3(.81,.674,.856),vec3(1.072,1.008,.966),smoothstep(.13,.78,om_petal));
		col*=mix(om_mother,vec3(1.),.33*shrine_weather.w);
		col+=vec3(.068,.027,.016)*om_sky*om_lobes;
		AO*=.98+.02*om_sky;
	}
	if(soft_leaf && !crown && !on_ground && !warm_petals){col*=1.-.025*shrine_weather.x;}
	if(warm_petals){col*=mix(vec3(.72,.74,.88),vec3(1.06,.98,.83),leaf_tone);}
	if(painted_grass){
		float tip=smoothstep(.08,.92,root_h);
		float g_luma=dot(col,vec3(.21,.72,.07));
		col=mix(vec3(g_luma),col,.80);
		col*=mix(vec3(.50,.58,.44),vec3(.96,.92,.73),.68*tip+.32*leaf_tone);
	}
	if(on_ground){
		vec3 leaf_normal=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		leaf_normal=normalize(vec3(leaf_normal.x*.54,max(.67,abs(leaf_normal.y)),leaf_normal.z*.54));
		NORMAL=normalize(mat3(VIEW_MATRIX)*leaf_normal);
	}
	if(on_ground && !warm_petals){
		if(measured_grass){
			col=mix(col,col*vec3(.73,.99,.62)+vec3(.034,.068,.013),.52);
			col*=mix(vec3(.74,.85,.64),vec3(1.30,1.22,.93),root_h*.81+leaf_tone*.19);
		}
		float root_ao=mix(.32,1.,smoothstep(.0,.58,root_h));
		col*=mix(vec3(.78,.84,.71),vec3(1.05,1.04,.91),smoothstep(.0,.89,root_h))*root_ao;
		AO=clamp(root_ao*mix(.76,1.,smoothstep(.09,.63,UV.y)),.32,1.);
		AO_LIGHT_AFFECT=.62;
	}
	ALBEDO=col*(on_ground?(1.-.35*meadow_press.x+.11*meadow_press.y):(1.+bend_light*.08));
	vec3 ink_normal=texture(relief,UV).rgb;
    if(on_ground){
        float rib=exp(-31.*abs(fract(UV.x)-.5));
        ink_normal.x+=sign(fract(UV.x)-.5)*rib*.16;
        if(warm_petals)ALBEDO*=.91+.10*root_h;
    }
    NORMAL_MAP=ink_normal;
	NORMAL_MAP_DEPTH=on_ground?.31:(blossom?.055:.26);
	if(raceme && kozue_art.y>.5){
		float close_petals=1.-smoothstep(4.,18.,distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD)));
		AO*=mix(1.,texture(spring_cavity,UV).r,.37*close_petals);
		NORMAL_MAP_DEPTH=.055+.245*close_petals*(1.-snow_up);
	}
	ROUGHNESS=mix(soft_leaf?.62:(on_ground?.86:.75),.48,shrine_weather.x*.73);
	SPECULAR=on_ground?.06:.19;
	BACKLIGHT=col*(on_ground?mix(vec3(.69,.75,.45),vec3(1.41,1.26,.81),root_h):vec3(1.18,1.09,.79))*(warm_petals?.51:(bamboo_blade?.66:(on_ground?.61:(soft_leaf?.33:.22))));
	if(crown){
		SPECULAR=blossom?.12:.29;
		ROUGHNESS=mix(bamboo_blade?.42:(blossom?.80:.57),blossom?.66:.42,shrine_weather.x);
		if(blossom){
			// Gentle rosy-cream cloud fill in overcast rain; restrained in sunny Cinema so petals never overexpose.
			float day_m=1.-.85*shrine_weather.w;
			IRRADIANCE=vec4(mix(vec3(.90,.74,.83),vec3(.88,.82,.90),shrine_weather.x),day_m*(.075+.18*shrine_weather.x+.025*cinema_strength));
		}
		float transmission=.45+.39*crown_depth.x+.16*crown_depth.z;
		BACKLIGHT=col*(bamboo_blade?vec3(1.29,1.34,.64):vec3(.58,.80,.57))*transmission;
	}
	if(acer_leaf && kozue_art.y>.5){
		// Retain the warm underside where direct lighting is occluded by other lobes.
		vec3 sky_normal=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		NORMAL=normalize(NORMAL+.21*sky_normal+.16*normalize(outward_vs));
		float light_through=(.11+.075*crown_depth.y+.025*leaf_tone)*(1.-shrine_weather.w)*(1.-.61*shrine_weather.x);
		EMISSION=col*vec3(1.,.875,.71)*light_through;
		BACKLIGHT+=col*vec3(.38,.25,.14)*(.57+.34*crown_depth.z);
		AO=mix(AO,1.,.18);
	}
	if(soft_leaf && !crown && !warm_petals){SPECULAR+=.16*shrine_weather.x;ROUGHNESS-=.105*shrine_weather.x;}
	if(crown && !blossom && !bamboo_blade){
		float mist=rear_glow*(1.-shrine_weather.w)*(1.-max(shrine_weather.z,shrine_weather.y))*(1.-smoothstep(.06,.68,nte_noon_mix));
		BACKLIGHT+=col*vec3(.41,.29,.13)*mist*(.26+.74*crown_depth.y);
	}
	if(bamboo_blade){
		float sky_fill=mix(.55,.92,cinema_strength)*(1.-.85*shrine_weather.w)*(.65+.35*leaf_tone);
		float water=shrine_weather.x*(1.-shrine_weather.y);
		vec3 wax=mix(vec3(1.),vec3(.84,.94,.80),water);
		wax*=mix(vec3(1.),vec3(.82,1.035,1.22),smoothstep(.60,.98,nte_noon_mix)*(1.-water));
		col*=wax;
		ALBEDO*=wax;
		ROUGHNESS=mix(.49,.505,water);
		SPECULAR=mix(SPECULAR,.205+.025*water,smoothstep(.0,.24,water));
		CLEARCOAT=0.;
		EMISSION=col*vec3(.10,.135,.095)*sky_fill*(1.-.55*water);
		BACKLIGHT=col*(vec3(1.18,1.09,.79)*.66+vec3(.23,.27,.16)*sky_fill);
	}
	if(blossom){
		BACKLIGHT=col*vec3(1.10,.82,.84)*(.58+.24*crown_depth.x+.08*cinema_strength)*(1.-.26*shrine_weather.x);
		float thin=smoothstep(.16,.84,dot(col,vec3(.28,.55,.17)));
		EMISSION=col*vec3(.22,.138,.125)*blossom_transmission*(.20+.72*thin)*(1.+.08*cinema_strength)*(1.-.78*shrine_weather.x)*(1.-shrine_weather.w);
	}
	if(snow_up>.001){
		ALBEDO=branch_snow(ALBEDO,snow_up);
		BACKLIGHT=mix(BACKLIGHT,ALBEDO*vec3(.16,.20,.23),snow_up);
		ROUGHNESS=mix(ROUGHNESS,.89,snow_up);
		SPECULAR=mix(SPECULAR,.115,snow_up);
		EMISSION*=1.-snow_up;
	}
}
