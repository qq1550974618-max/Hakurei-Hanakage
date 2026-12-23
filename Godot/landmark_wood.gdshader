shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled;
uniform sampler2D wood:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pores:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool shoji=false;
uniform bool bridge_boards=false;
varying vec2 section;
varying flat float board;
varying flat float board_b;
global uniform vec4 shrine_weather;
varying vec3 world;
varying vec3 world_n;
#include "res://cinema_cloud.gdshaderinc"
float w_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float w_noise(vec2 p){
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(w_hash(i),w_hash(i+vec2(1,0)),f.x),mix(w_hash(i+vec2(0,1)),w_hash(i+1.),f.x),f.y);
}
void vertex(){
	section=vec2(VERTEX.z,(MODEL_MATRIX*vec4(VERTEX,1.)).y-MODEL_MATRIX[3].y);
	board=fract(sin(MODEL_MATRIX[3].z*37.74+MODEL_MATRIX[3].y*13.17)*2143.2);
	board_b=fract(sin(MODEL_MATRIX[3].z*91.37-MODEL_MATRIX[3].y*29.41)*4817.9);
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	if(shoji){
		vec3 base=texture(wood,UV).rgb;
		ALBEDO=base*vec3(.98,.89,.69);
		EMISSION=shrine_weather.w*vec3(.46,.183,.044)*(.59+.41*base.r);
		ROUGHNESS=.91;SPECULAR=.12;
	}else{
		float up=clamp(world_n.y,0.,1.);
		float wet=shrine_weather.x;
		float rail_dist=abs(world.x+6.4);
		float worn=(1.-smoothstep(.24,1.08,rail_dist))*smoothstep(.76,.99,up);
		vec2 uvw=UV;
		if(bridge_boards){
			// Unique per-plank grain offset & subtle flip so adjacent planks never look duplicated!
			float flip=board_b>.5?1.:-1.;
			uvw=vec2(UV.x*flip+board*3.71,UV.y*.96+board_b*2.13);
		}
		vec3 base=texture(wood,uvw).rgb;
		vec3 nrm_tex=texture(relief,uvw).rgb;
		vec3 col=base*mix(vec3(.92,.96,.98),vec3(1.15,1.09,1.03),worn)*(1.-.18*wet);
		float rough=mix(texture(pores,uvw).g*(1.-worn*.16),.40,wet);
		float n_depth=.68;
		float spec=.23;
		float metal=0.;
		float coat=0.;
		float mantle=0.;
		if(bridge_boards){
			float grain_n=w_noise(vec2(world.x*3.4+board*11.3,world.z*26.+board_b*7.1));
			float fine_fib=w_noise(vec2(world.x*19.+board*23.,world.z*135.));
			float broad_w=w_noise(world.xz*1.35)*.62+w_noise(world.xz*4.6)*.38;
			// Multi-tone antique Kyoto cedar/walnut board palette (warm umber, smoked cedar, subtle silvered heartwood).
			vec3 lot_tint=mix(vec3(.47,.34,.25),vec3(.63,.47,.35),board);
			lot_tint=mix(lot_tint,vec3(.50,.40,.32),board_b*.34);
			// Foot-worn central grain reveals subtly lighter honey-silver satin polish; rail margins stay darker & damper.
			float damp_edge=smoothstep(1.02,1.52,rail_dist+(broad_w-.5)*.22);
			col=base*lot_tint*(.86+.26*grain_n+.10*(fine_fib-.5));
			col=mix(col,col*vec3(1.14,1.08,1.01),worn*(.36+.24*grain_n));
			col*=1.-.26*damp_edge;
			// Subtle fine dry-check hairline cracks running along plank grain.
			float crack=smoothstep(.88,.98,w_noise(vec2(world.x*1.8+board*17.,world.z*92.+grain_n*2.2)))*smoothstep(.65,.95,up);
			col*=1.-.24*crack;
			// Crisp beveled plank lip highlight + deep recessed inter-plank seam shadow!
			float gap_shadow=smoothstep(.062,.092,abs(section.x))*smoothstep(.0,.034,section.y);
			float chamfer_wear=smoothstep(.048,.066,abs(section.x))*(1.-smoothstep(.068,.086,abs(section.x)))*smoothstep(.75,.98,up);
			col=mix(col,col*vec3(1.16,1.10,1.02),chamfer_wear*.38*(1.-damp_edge*.5));
			col*=1.-.34*gap_shadow;
			// Paired hand-forged wrought-iron bridge nail heads (wakugi 和釘) + dark tannin halo near plank ends!
			vec2 nail_p=vec2(abs(rail_dist-1.19),abs(abs(section.x)-.039));
			float nd=length(nail_p);
			float nail_head=(1.-smoothstep(.0075,.0115,nd))*smoothstep(.82,.98,up);
			float nail_ring=(1.-smoothstep(.010,.028,nd))*smoothstep(.82,.98,up);
			col*=1.-.36*nail_ring;
			col=mix(col,vec3(.075,.068,.064),nail_head*.92);
			// Creeping dark emerald-olive moss tufts nestled strictly along outer railing joints & wet plank gaps!
			float moss_seed=w_noise(world.xz*5.2+vec2(2.1,-1.4))*.6+w_noise(world.xz*16.5)*.4;
			float edge_moss=smoothstep(1.18,1.50,rail_dist+(moss_seed-.5)*.26)*smoothstep(.54,.82,moss_seed)*smoothstep(.55,.95,up);
			float joint_moss=gap_shadow*damp_edge*smoothstep(.46,.76,moss_seed)*.78;
			float moss=clamp(max(edge_moss*.72,joint_moss),0.,.82);
			vec3 moss_col=mix(vec3(.062,.108,.042),vec3(.135,.195,.068),moss_seed);
			col=mix(col,moss_col,moss);
			// Rain darkening + dappled canopy cloud shadows.
			col*=(1.-wet*(.26+.12*(1.-worn)))*cinema_cloud(world,TIME);
			// Combine base normal with high-frequency longitudinal wood fibres & micro grain.
			vec3 nrm_fine=texture(relief,uvw*vec2(2.4,5.2)).rgb;
			nrm_tex=normalize(vec3((nrm_tex.xy-.5)+(nrm_fine.xy-.5)*.52,nrm_tex.z))*.5+.5;
			n_depth=mix(1.08,.48,moss)*(1.-.22*wet);
			float pore=texture(pores,uvw*vec2(1.25,2.4)).g;
			float dry_r=clamp(.50+.24*pore+.14*(1.-grain_n)-.11*worn+.28*moss,.38,.90);
			float wet_r=mix(.14+.09*pore,.52,moss);
			rough=mix(dry_r,wet_r,wet);
			rough=mix(rough,.34,nail_head);
			metal=nail_head*.78;
			spec=mix(.30+.08*worn,.58,wet);
			coat=wet*.52*(1.-moss);
			AO=clamp((1.-.50*gap_shadow-.22*crack-.16*damp_edge)*(1.-.32*nail_ring),.36,1.);
			AO_LIGHT_AFFECT=.72;
			// Natural drifted winter snow across bridge planks (thicker along rail shoulders, soft center dusting).
			if(shrine_weather.y>.02){
				float wn=w_noise(world.xz*1.9)*.62+w_noise(world.xz*7.4)*.38;
				float side_drift=smoothstep(.42,1.25,rail_dist+(wn-.5)*.36);
				float snow_base=shrine_weather.y*smoothstep(.35,.82,up);
				mantle=max(smoothstep(wn*.38,wn*.38+.34,snow_base*.92),side_drift*smoothstep(.05,.45,snow_base));
			}
		}
		vec3 snow_col=vec3(.75,.83,.89)*(.94+.06*w_noise(world.xz*5.5));
		ALBEDO=mix(col,snow_col,mantle*.93);
		NORMAL_MAP=nrm_tex;NORMAL_MAP_DEPTH=n_depth*(1.-.68*mantle);
		ROUGHNESS=mix(rough,.88,mantle);
		METALLIC=metal*(1.-mantle);
		SPECULAR=mix(spec,.22,mantle);
		CLEARCOAT=coat*(1.-mantle);
		CLEARCOAT_ROUGHNESS=.14;
	}
}
