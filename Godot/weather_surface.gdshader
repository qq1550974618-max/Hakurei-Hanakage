shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform sampler2D albedo_map : source_color,hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rough_map : hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cover : repeat_disable,filter_linear;
uniform vec4 tint : source_color=vec4(1.);
uniform float roughness=.85;
uniform float metallic=0.;
uniform float normal_strength=.7;
uniform int channel=0;
uniform bool lantern=false;
uniform bool culm=false;
uniform bool timber=false;
uniform bool ceramic_glaze=false;
uniform bool paper_fibre=false;
uniform bool metal_fitting=false;
uniform bool loose_shingle=false;
uniform bool copper_roof=false;
uniform bool trail_stone=false;
global uniform float realistic_mix;
uniform sampler2D cane_base : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cane_detail : filter_linear_mipmap_anisotropic,repeat_enable;
global uniform vec4 shrine_weather;
global uniform float shrine_waterline;
global uniform float river_clip;
global uniform vec3 garden_sun;
varying float mirrored_view;
varying vec3 world_pos;
varying float upward;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float patches(vec2 p){
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
#include "res://haiden_shelter.gdshaderinc"
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	mirrored_view=(CAMERA_VISIBLE_LAYERS & 131072u)==0u?1.:0.;
	upward=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
}
void fragment(){
	if(mirrored_view>.5 && world_pos.y<shrine_waterline-mix(.025,.015,river_clip)){discard;}
	vec3 col=texture(albedo_map,UV).rgb*tint.rgb;
	vec3 normal_tex=texture(normal_map,UV).rgb;
	vec4 rough_pixel=texture(rough_map,UV);
	float rough=(channel==0?rough_pixel.r:channel==1?rough_pixel.g:channel==2?rough_pixel.b:rough_pixel.a)*roughness;
	vec2 floor_xz=vec2(world_pos.x,-world_pos.z);
	float grains=patches(floor_xz*.71)*.60+patches(floor_xz*4.7)*.40;
	float wear=patches(floor_xz*.83+world_pos.y*.56);
	if(loose_shingle){
		// Embedded river gravel predates the masonry. Keep the abutments clear.
		if (abs(world_pos.x + 6.4) < 2.91 && world_pos.z > 68.94 && world_pos.z < 90.99) {discard;}
		col=mix(col,sqrt(max(col,vec3(.0002)))*vec3(.78,.79,.79)+vec3(.055,.052,.046),.73);
		rough=clamp(rough,.58,.95);
	}
	if(timber){
		float endgrain=patches(vec2(UV.x*34.,UV.y*2.1));
		col*=.91+.13*endgrain+.12*(wear-.5);
		rough=clamp(rough+.12*(endgrain-.5)-upward*.06,.34,.92);
	}
	if(ceramic_glaze){
		float vessel_height=clamp((UV2.y-.025)/.95,0.,1.);
		float foot=1.-smoothstep(.05,.24,vessel_height);
		float rim=smoothstep(.83,.97,vessel_height);
		float glaze_pool=(foot*.42+rim*.26)*(.75+.25*wear);
		col=mix(col*vec3(.97,.997,1.012),vec3(.30,.43,.41),glaze_pool);
		// Pooled celadon at the rolled lip and a kiln-fired, unglazed foot.
		float narrow=1.-smoothstep(.006,.016,abs(vessel_height-.905));
		float footring=1.-smoothstep(.008,.022,abs(vessel_height-.105));
		float tall=step(.5,UV2.x);
		float u=fract(UV.x*4.+.25)-.5;
		float v=(vessel_height-.64)*2.4;
		vec2 brush_a=vec2((u+.072)*4.8+(v-.045)*3.,(v-.045)*10.-(u+.072)*4.);
		vec2 brush_b=vec2((u-.051)*5.-v*3.2,v*12.+(u-.051)*4.3);
		float leaves=(1.-smoothstep(.66,.95,min(dot(brush_a,brush_a),dot(brush_b,brush_b))))*tall;
		col=mix(col,vec3(.167,.305,.318),(narrow*.42+footring*.32+leaves*.50)*(.93+.07*wear));
		col=mix(col,vec3(.45,.346,.237),(1.-smoothstep(.02,.077,vessel_height))*.66);
		rough=mix(.21,.39,foot)+.025*(wear-.5);
	}
	if(paper_fibre){
		float fibres=patches(vec2(UV.x*24.,UV.y*135.))*.68+patches(vec2(UV.x*105.,UV.y*8.))*.32;
		col*=.91+.18*fibres;
		rough=.90;
		BACKLIGHT=col*vec3(.28,.23,.16);
	}
	if(metal_fitting){
		float patina=smoothstep(.51,.81,wear*.77+grains*.23);
		col=mix(col,col*vec3(.61,.74,.72),patina*.36);
		rough=clamp(.75*rough+.14+.14*patina,.26,.71);
	}
	if(copper_roof){
		float bloom=patches(floor_xz*1.36)*.73+patches(floor_xz*12.1)*.27;
		col=mix(col,vec3(.11,.151,.113),smoothstep(.49,.84,bloom)*.27);
		rough=clamp(rough-.14+.24*bloom,.36,.85);
	}
	if(culm){
		float fibre=patches(vec2(UV.x*.86,UV.y*47.))*.6+patches(vec2(UV.x*6.,UV.y*195.))*.4;
		float bloom=patches(vec2(world_pos.y*2.3,UV.y*21.3));
		col*=.90+.20*fibre;col=mix(col,vec3(.20,.26,.17),smoothstep(.64,.93,bloom)*.142);
		rough=mix(.37,.58,fibre);
	}
	if(culm && realistic_mix>.5){
		vec2 chart=vec2(UV.x,world_pos.y*.81);
		vec3 fibres=texture(cane_base,chart).rgb;
		vec3 nd=texture(cane_detail,chart).rgb;
		// Culm joints follow the model. Use only longitudinal fibre pigment here.
		col=mix(col,fibres*vec3(.83,1.03,.81),.24);
		rough=clamp(.61+.12*(nd.b-.5),.51,.82);
		vec2 root_xy=(vec2(world_pos.x,-world_pos.z)+vec2(54.,84.))/vec2(108.,166.);
		vec2 floor_rg=texture(cover,root_xy).rg;
		float root_ground=dot(floor_rg,vec2(65280.,255.)/65535.)*54.-16.;
		col=mix(col,col*vec3(.67,.73,.52),(1.-smoothstep(.04,.56,world_pos.y-root_ground))*.70);
		normal_tex=vec3(nd.rg,1.);
	}
	vec2 h=texture(cover,(floor_xz+vec2(54.,84.))/vec2(108.,166.)).rg;
	float top=(h.r*(65280./65535.)+h.g*(255./65535.))*54.-16.;
	float exposed=smoothstep(-.44,-.025,world_pos.y-top);
	// Backtrail stepping stones, damp loam sockets & moss margins sit out in open sky beyond Haiden eaves.
	if(trail_stone && (world_pos.z< -22.5 || abs(world_pos.x)>6.5))exposed=1.;
	float wet=shrine_weather.x*exposed;
	col*=1.-wet*(.22+.17*grains);
	rough=mix(rough,mix(.26+.14*grains,.082+.069*grains,smoothstep(.86,.99,upward)),wet*(.39+.61*upward));
	float snow=shrine_weather.y*(in_haiden(world_pos)?0.:exposed)*smoothstep(.16,.79,upward);
	float mantle=smoothstep(grains*.62,grains*.62+.37,snow);
	if(trail_stone && shrine_weather.y>.02){
		// Full natural winter snow blanket across backtrail stepping stones so they integrate seamlessly with the snowy path!
		float ts_cov=smoothstep(.04,.52,shrine_weather.y)*exposed*smoothstep(.22,.72,upward);
		float edge_frost=smoothstep(grains*.30,grains*.30+.28,shrine_weather.y*exposed*smoothstep(.08,.55,upward));
		mantle=max(mantle,max(ts_cov*(.86+.12*smoothstep(.25,.75,grains)),edge_frost*.62));
	}
	col=mix(col,vec3(.73,.81,.87)*(.92+.08*grains),mantle*.95);
	ALBEDO=col;ROUGHNESS=mix(rough,.88,mantle);METALLIC=metallic*(1.-mantle);
	NORMAL_MAP=normal_tex;NORMAL_MAP_DEPTH=(culm && realistic_mix>.5?.39:normal_strength)*(1.-.66*mantle);
	SPECULAR=(ceramic_glaze?.51:.32)+wet*.15;
	if(lantern)EMISSION=vec3(1.,.48,.13)*shrine_weather.w*1.7;
}
