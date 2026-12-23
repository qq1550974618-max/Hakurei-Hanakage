shader_type spatial;
#include "res://walk_detail.gdshaderinc"
global uniform vec4 hk_art;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
global uniform vec2 kozue_art;

#include "res://canopy_light.gdshaderinc"
uniform sampler2D ink : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D lamina : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D spring_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D spring_ao : hint_default_white,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool needle;
// Per-species material uniforms (replaces instance uniforms on MultiMesh LODs so snow NEVER flickers back to green!).
uniform vec4 crown_box_u = vec4(0., 5., 0., .23);
uniform vec2 crown_xz_u = vec2(.23);
global uniform vec4 shrine_weather;
global uniform float foliage_wind;
global uniform float cinema_strength;
uniform vec4 wake_0;
uniform vec3 flight_direction;
uniform float wind_pressure;
global uniform float nte_noon_mix;
varying float south_trees;
varying float rear_glow;
varying float flicker;
varying float cover;
varying float snow_card;
varying vec3 transmission_colour;
#include "res://plant_snow.gdshaderinc"
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	south_trees=smoothstep(86.,94.,p.z)*(1.-smoothstep(117.,142.,p.z))*(1.-smoothstep(16.,31.,abs(p.x+6.4)));
	rear_glow=needle?0.:smoothstep(24.,34.,-p.z)*(1.-smoothstep(66.,77.,-p.z))*(1.-smoothstep(14.,25.,abs(p.x)));
	rear_glow*=(1.-shrine_weather.w)*(1.-max(shrine_weather.z,shrine_weather.y))*(1.-smoothstep(.06,.68,nte_noon_mix));
	vec3 q=(VERTEX-crown_box_u.xyz)*vec3(crown_xz_u.x,crown_box_u.w,crown_xz_u.y);
	vec3 lobes=sin(q.yzx*vec3(5.8,6.3,4.9)+q.zxy*2.3);
	vec3 n_crown=normalize(MODEL_NORMAL_MATRIX*(q+.12*lobes+vec3(.001,.22,0.)));
	outward_vs=mat3(VIEW_MATRIX)*n_crown;
	crown_depth=vec3(.5+.5*dot(n_crown,garden_sun),smoothstep(.08,.99,length(q*vec3(1.,.69,1.))),
		smoothstep(-.76,.84,q.y+.10*lobes.y));
	snow_card=branch_load(p,(MODEL_NORMAL_MATRIX*NORMAL).y,shrine_weather.y);
	float cam_dist=distance(p,CAMERA_POSITION_WORLD);
	// Calm, low-frequency woodland sway damped with distance to prevent sub-pixel MSAA needle shimmer.
	float sway_damp=foliage_wind*(1.-smoothstep(14.,48.,distance(p,detail_origin(CAMERA_POSITION_WORLD))));
	float phase=dot(p.xz,vec2(.44,.27))+TIME*.56;
	flicker=.5+.5*sin(dot(p,vec3(.43,.37,.69)));
	vec3 offset=vec3(.015,.0035,.0085)*(sin(phase)+.20*sin(phase*1.48+p.y*.42))*sway_damp;
	vec3 v=p-wake_0.xyz;
	offset+=normalize(v+flight_direction*.42+vec3(.001))*wake_0.w*(1.-smoothstep(.45,4.8,length(v)))*(.27+.21*wind_pressure);
	VERTEX+=inverse(mat3(MODEL_MATRIX))*offset*UV.y;
	cover=smoothstep(.48,2.55,cam_dist);
}
void fragment(){
	float dist=distance((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz,detail_origin(CAMERA_POSITION_WORLD));
	float far_weight=smoothstep(12.,78.,dist);
	vec4 leaf=texture(ink,UV);
	// Gentle positive mip blend fuses 1-px needle gaps so MSAA 4x + FXAA stays rock-steady without TAA blur.
	float alpha_mip=mix(needle?.22:.12,needle?.68:.44,far_weight);
	float stable_a=mix(leaf.a,texture(ink,UV,alpha_mip).a,mix(.48,.84,far_weight));
	ALPHA=stable_a*cover;
	ALPHA_SCISSOR_THRESHOLD=.30-.10*far_weight;
	ALPHA_ANTIALIASING_EDGE=.174-.066*far_weight;
	ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(ink,0));
	// Keep the soft, outward crown normal on both faces as the camera passes a spray.
	vec3 shell=normalize(outward_vs);
	vec3 face_normal=FRONT_FACING?NORMAL:-NORMAL;
	NORMAL=normalize(mix(face_normal,shell,.64));
	float rain=shrine_weather.x;
	vec3 base_rgb=soft_pigment(ink,UV,leaf,mix(.30,.92,far_weight));
	vec3 pigment=base_rgb*mix(vec3(.80,.92,.87),vec3(1.11,1.10,.92),flicker);
	vec3 body=volume_tint(crown_depth,false);
	pigment*=mix(body,vec3(.84,.99,1.05),.26*(1.-crown_depth.x))*(needle?vec3(.96,1.06,1.):vec3(1.01,1.07,.94));
	// Sky diffuse is a reflectance correction. Sun-facing leaves and the near field are untouched.
	pigment+=vec3(.012,.018,.019)*(1.-crown_depth.z)*(.75+.25*flicker);
	float air_t=smoothstep(16.,95.,dist);
	float shade=air_t*(1.-crown_depth.x);
	vec3 sky=mix(mix(vec3(.46,.64,.86),vec3(.48,.56,.63),rain),vec3(.11,.16,.26),shrine_weather.w);
	pigment=mix(pigment,vec3(dot(pigment,vec3(.2126,.7152,.0722))),.19*shade);
	pigment=mix(pigment,sky,.115*shade);
	float clarity=hk_art.y*(1.-smoothstep(9.,46.,dist));
    if(clarity>.001){
        float outer=smoothstep(.24,.87,.40*crown_depth.x+.37*crown_depth.y+.23*crown_depth.z);
        vec3 canopy=mix(vec3(.761,.837,.954),vec3(1.145,1.106,.971),outer);
        pigment*=mix(vec3(1.),canopy,clarity);
        if(!needle){
            vec2 relief=texture(lamina,UV).xy*2.-1.;
            vec3 curled=normalize(NORMAL+.39*(TANGENT*relief.x+BINORMAL*relief.y));
            NORMAL=normalize(mix(NORMAL,curled,clarity*(1.-snow_card)));
            pigment*=mix(vec3(1.),vec3(1.064,1.02,.971),clarity);
        }
    }
	float cavity=1.;
	float ko_local=kozue_art.y*(1.-smoothstep(5.,22.,dist))*(1.-snow_card);
	if(ko_local>.001){
		// Relief follows the existing ink rather than the rectangular spray edge.
		float ink_depth=dot(leaf.rgb,vec3(.26,.62,.12));
		float edge_guard=smoothstep(.52,.99,leaf.a);
		float rachis=(1.-smoothstep(.013,.079,abs(UV.x-.5)))*edge_guard;
		float fold=(UV.x-.5)*2.;
		vec2 relief=texture(spring_normal,UV).xy*2.-1.;
		float vein=ko_local*edge_guard;
		cavity=mix(1.,texture(spring_ao,UV).r,.37*vein);
		NORMAL=normalize(NORMAL+(TANGENT*relief.x+BINORMAL*relief.y)*vein*(needle?.32:.24));
		float flex=ko_local*(needle?.075:.05);
		NORMAL=normalize(NORMAL+TANGENT*fold*flex+BINORMAL*flex*(.49-UV.y));
		pigment*=1.+ko_local*(.115*clamp(ink_depth-.215,-.24,.35)+.036*rachis+.031*(crown_depth.z-.44));
	}
	float rim_south=south_trees*(1.-shrine_weather.w)*(1.-snow_card);
	float distance_tint=smoothstep(9.,44.,dist);
	float leaf_sky=(.45+.55*crown_depth.x)*(.73+.27*flicker);
	vec3 cool=vec3(.018,.043,.055)+.42*pigment;
	vec3 wash=mix(cool,pigment*vec3(1.05,.988,.916),leaf_sky);
	pigment=mix(pigment,wash,.71*rim_south);
	pigment=mix(pigment,vec3(.135,.202,.229),.21*distance_tint*rim_south);
	ALBEDO=branch_snow(pigment*(1.-.11*rain),snow_card);
	AO=cavity*mix(.66,1.,smoothstep(.07,.91,.54*crown_depth.y+.46*crown_depth.z));
	AO_LIGHT_AFFECT=.44;
	// Toksvig / derivative specular anti-aliasing stops micro-card highlight fireflies.
	vec3 dndx=dFdx(NORMAL);
	vec3 dndy=dFdy(NORMAL);
	float nvar=clamp(max(dot(dndx,dndx),dot(dndy,dndy)),0.,.48);
	float base_rough=mix(.70,.48,rain);
	SPECULAR=mix(.20,.30,rain);
	ROUGHNESS=clamp(sqrt(base_rough*base_rough+nvar*1.55),base_rough,.96);
	transmission_colour=mix(vec3(.37,.55,.30),vec3(.35,.58,.51),rain)*(.62+.31*crown_depth.x+.07*crown_depth.z);
	// Warm golden backlit canopy translucency in Cinema [F9] (02-异环金色丁达尔光束).
	transmission_colour*=mix(vec3(1.),vec3(1.58,1.42,.82),cinema_strength*(1.-rain*.72)*(1.-shrine_weather.w));
	transmission_colour+=vec3(.36,.24,.11)*crown_depth.y*rear_glow;
	float rim_leaf=clarity*(1.-rain*.74)*(1.-shrine_weather.w)*smoothstep(.15,.84,crown_depth.x);
    transmission_colour*=vec3(1.)+vec3(.26,.15,.012)*rim_leaf;
    ROUGHNESS-=rim_leaf*.054;
	transmission_colour=mix(transmission_colour,vec3(.115,.147,.185),snow_card);
	ROUGHNESS=mix(ROUGHNESS,.885,snow_card);
	SPECULAR=mix(SPECULAR,.12,snow_card);
	transmission_colour+=rim_south*leaf_sky*vec3(.205,.192,.105);
	BACKLIGHT=ALBEDO*transmission_colour;
}

// Two-sided dielectric leaf with bounded grazing Fresnel for flicker-free foliage specular.
void light(){
	float nl=dot(NORMAL,LIGHT);
	float nv=max(abs(dot(NORMAL,VIEW)),.08);
	vec3 h=normalize(LIGHT+VIEW+vec3(1e-6));
	float nh=max(dot(h,NORMAL),0.);
	float vh=max(dot(h,VIEW),0.);
	float front=max(nl,0.);
	float r2=ROUGHNESS*ROUGHNESS;
	float a2=r2*r2;
	float d=nh*nh*(a2-1.)+1.;
	float lambda_v=front*(nv*(1.-r2)+r2);
	float lambda_l=nv*(front*(1.-r2)+r2);
	float fresnel=.02+.22*pow(1.-min(vh,1.),5.);
	float spec_gain=mix(.44,.66,shrine_weather.x);
	float spec=min(.95,.5*fresnel*a2/(d*d*max(.04,lambda_v+lambda_l)))*spec_gain;
	SPECULAR_LIGHT+=LIGHT_COLOR*(spec*front*ATTENUATION/PI);
	float fd90=.5+2.*ROUGHNESS*vh*vh;
	float burley=(1.+(fd90-1.)*pow(1.-min(1.,front),5.))*(1.+(fd90-1.)*pow(1.-min(1.,nv),5.));
	float wrap=south_trees*(1.-shrine_weather.w)*.16;
	vec3 diffuse=vec3(max(0.,(nl+wrap)/(1.+wrap))*burley)+transmission_colour*max(0.,-nl);
	DIFFUSE_LIGHT+=LIGHT_COLOR*diffuse*(ATTENUATION/PI);
	if(LIGHT_IS_DIRECTIONAL){
		float through=(.53+.25*crown_depth.y+.22*crown_depth.z)*(.70+.30*flicker);
		vec3 scatter_col=mix(vec3(.78,.96,1.32),vec3(1.38,1.22,.82),cinema_strength*(1.-shrine_weather.x*.7)*(1.-shrine_weather.w));
		float gain=mix(.112,.215,cinema_strength*(1.-shrine_weather.x*.7)*(1.-shrine_weather.w));
		float rim=pow(1.-nv,2.)*smoothstep(.16,.76,-dot(LIGHT,VIEW));
		DIFFUSE_LIGHT+=LIGHT_COLOR*(scatter_col*gain+vec3(.19,.124,.047)*rear_glow*rim)*(through/PI);
	}
}
