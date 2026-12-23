// Shared materials, portrait expressions and time-of-day lighting for both characters.
uniform sampler2D colour_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray original_paint : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2DArray original_normals : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool full_paint=false;
uniform bool full_normals=false;
vec3 atlas_layer(vec2 uv){
	vec2 at=clamp(uv,vec2(0.),vec2(.999999))*4.;
	vec2 tile=floor(at);
	return vec3((fract(at)*768.+8.)/784.,tile.x+tile.y*4.);
}
uniform float face_light = 0.0;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float relief_strength=.12;
uniform int fabric_kind=0;
uniform bool hair_fiber=false;
uniform vec3 hair_tint=vec3(1.06,.95,.80);
uniform vec3 hair_spec_tint=vec3(.147,.102,.048);
uniform bool use_local_shelter=false;
uniform float local_shelter=0.;
#ifdef REIMU_PORTRAIT
const bool projected_face=true;
#else
const bool projected_face=false;
#endif
uniform sampler2D local_lids : source_color,filter_linear_mipmap,repeat_disable;
varying vec3 strand_axis;
uniform sampler2D weave : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool ribbon_silk=false;
uniform bool portrait=false;
uniform sampler2D brow_paint : source_color, filter_linear_mipmap, repeat_disable;
uniform float brow_lift=0.;
uniform float brow_tilt=0.;
uniform float brow_asym=0.;
uniform bool head_complexion=false;
uniform vec3 skull_center=vec3(-.002,1.475,.022);
uniform sampler2D mouth_sheet : source_color,filter_linear_mipmap,repeat_disable;
uniform vec4 mouth_state=vec4(1.,0.,0.,0.);
uniform sampler2DArray eyelids : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D iris_paint : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec2 eye_gaze=vec2(0.0);
uniform float blush : hint_range(0.0,0.14)=0.06;
uniform float eye_sparkle : hint_range(0.0,1.0)=1.0;
uniform float blink=0.;
uniform float blink_other=0.;
uniform bool illustrated=false;
uniform bool colour_fusion=false;
global uniform vec4 shrine_weather;
global uniform float rider_shelter;
global uniform vec3 courtyard_fill;
global uniform vec3 garden_sun;

global uniform float shrine_waterline;
global uniform float river_clip;
varying float reflected_h;
varying flat float reflection_pass;
void fragment(){
	if(river_clip>.5 && reflection_pass>.5 && reflected_h<shrine_waterline-.015) discard;
	float shelter=use_local_shelter ? local_shelter : rider_shelter;
	vec3 colour = ribbon_silk ? mix(vec3(.70,.63,.61),vec3(.87,.82,.76),smoothstep(.04,.44,UV.x)*(1.-smoothstep(.83,.99,UV.x))) : (full_paint ? textureGrad(original_paint,atlas_layer(UV),dFdx(UV)*(3072./784.),dFdy(UV)*(3072./784.)).rgb : texture(colour_atlas,UV).rgb);
	if(portrait && (!projected_face || UV2.y>.002)){
		vec3 open_colour=colour;
		// The character's right eye is on the left of the frontal UV2 portrait.
		float step_id=clamp(mix(blink_other,blink,smoothstep(.47,.53,UV2.x)),0.,1.)*7.;
		float a=floor(step_id),b=min(7.,a+1.);
		vec2 pos=clamp(UV2,vec2(.0005),vec2(.9995));
		vec4 t0=projected_face ? texture(local_lids,(vec2(mod(a,4.),floor(a/4.))+pos)/vec2(4.,2.)) : texture(eyelids,vec3(pos,a));
		vec4 t1=projected_face ? texture(local_lids,(vec2(mod(b,4.),floor(b/4.))+pos)/vec2(4.,2.)) : texture(eyelids,vec3(pos,b));
		colour=mix(mix(colour,t0.rgb,t0.a),mix(colour,t1.rgb,t1.a),fract(step_id));
		vec2 paint_uv=vec2(UV2.x,(UV2.y-.375)*4.);
		vec4 still=texture(iris_paint,paint_uv);
		// The iris strip is 512 x 128. Move both eyes in the same face-space direction.
		vec2 limit=vec2(.036,.014);
		vec2 gaze=clamp(eye_gaze,-limit,limit);
		vec2 iris_mid=UV2.x<.5 ? vec2(.283,.506) : vec2(.736,.508);
#ifdef REIMU_PORTRAIT
		iris_mid=UV2.x<.5 ? vec2(.258,.501) : vec2(.731,.502);
#endif
		vec2 local_eye=UV2-iris_mid;
		// The perimeter stays anchored to the eyelid even during a fast turn.
		float edge=1.-smoothstep(.079,.104,abs(local_eye.x));
		float lid_top=-.044;
#ifdef REIMU_PORTRAIT
		// The shrine maiden's strip also contains her eyeliner.
		// Track the painted lower lash as the eight lid poses close over the iris.
		lid_top=(-26.+step_id*(7.4+.40*step_id))/512.;
		lid_top+=local_eye.x*(UV2.x<.5 ? .11 : -.11)*(1.-step_id/7.);
#endif
		float top=smoothstep(lid_top,lid_top+.022,local_eye.y);
		float bottom=1.-smoothstep(.060,.090,local_eye.y);
		float aperture=smoothstep(.04,.92,still.a)*edge*top*bottom;
		// Keep the newly exposed white inside the strip's sclera, away from the canthi.
		vec2 sample_eye=local_eye-gaze*vec2(1.,top*bottom);
		sample_eye.x=clamp(sample_eye.x,-.085,.085);
		vec2 eye_uv=iris_mid+sample_eye;
		vec3 turned=texture(iris_paint,vec2(eye_uv.x,(eye_uv.y-.375)*4.)).rgb;
		// The blink atlas owns every covered pixel, including at half closure.
		float visible=aperture*(1.-smoothstep(4.5,6.4,step_id));
#ifndef REIMU_PORTRAIT
		// Slight squints contain a softer copy of the open iris. Do not leave that copy behind.
		float covered=smoothstep(.035,.20,length(colour-open_colour));
		visible*=1.-covered*smoothstep(.70,1.20,step_id);
#endif
		colour=mix(colour,turned,smoothstep(.0002,.002,length(gaze))*visible);
		// Build the frontal UV2 basis in view space. The original albedo atlas
		// has unrelated UV islands, so its tangents cannot drive eye parallax.
		vec2 dx=dFdx(UV2),dy=dFdy(UV2);
		float sign_uv=sign(dx.x*dy.y-dx.y*dy.x);
		vec3 u=dFdx(VERTEX)*dy.y-dFdy(VERTEX)*dx.y;
		vec3 v=dFdy(VERTEX)*dx.x-dFdx(VERTEX)*dy.x;
		vec2 eye_view=sign_uv*vec2(dot(VIEW,u)*inversesqrt(max(dot(u,u),1e-18)),
			dot(VIEW,v)*inversesqrt(max(dot(v,v),1e-18)));
		vec2 light_uv=UV2-(iris_mid+gaze+vec2(-.023,-.023)+eye_view*.005);
		float pixel=clamp(length(fwidth(UV2))*.45,.0007,.006);
		float glint=1.-smoothstep(.005-pixel,.005+pixel,length(light_uv));
		glint+=.53*(1.-smoothstep(.0024-pixel,.0024+pixel,length(light_uv-vec2(.031,.037))));
		colour=mix(colour,vec3(1.,.96,.82),min(1.,glint)*.86*visible*eye_sparkle);
		// The atlas carries a matched skin repair and the isolated original brow pigment.
		if(UV2.y>.258 && UV2.y<.40){
			vec2 pixel_uv=UV2*512.;
			float side=pixel_uv.x<256.?1.:-1.;
			float pivot=side>0.?137.:374.;
			vec2 local=pixel_uv-vec2(pivot,172.);
			float lift=5.1*brow_lift+side*4.4*brow_asym;
			float angle=side*radians(9.)*brow_tilt;
			vec2 rest=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*(local+vec2(0.,lift))+vec2(pivot,172.);
			vec2 under_uv=vec2(UV2.x,(pixel_uv.y-144.)/96.);
			if(under_uv.y>0. && under_uv.y<.5){
				vec4 clean=texture(brow_paint,under_uv);
				colour=mix(colour,clean.rgb,clean.a);
			}
			if(rest.y>144. && rest.y<192.){
				vec4 brow=texture(brow_paint,vec2(rest.x/512.,.5+(rest.y-144.)/96.));
				colour=mix(colour,brow.rgb,brow.a);
			}
		}
		vec2 mouth=(UV2*512.-vec2(208.,396.))/vec2(96.,40.);
#ifdef REIMU_PORTRAIT
		if(all(greaterThan(mouth,vec2(0.))) && all(lessThan(mouth,vec2(1.)))){
			vec3 lip=vec3(0.);
			for(int state=0;state<4;state++){
				vec2 tile=vec2(state%2,state/2);
				vec4 ink=texture(mouth_sheet,(tile+mouth)*.5);
				// Express the tint relative to the underlying complexion, also in porch shadow.
				lip+=mouth_state[state]*mix(colour,colour*min(vec3(1.),ink.rgb/vec3(.93,.73,.70)),ink.a);
			}
			colour=lip;
		}
#else
		if(all(greaterThan(mouth,vec2(0.))) && all(lessThan(mouth,vec2(1.))) && mouth_state.x<.998){
			vec3 result=colour*mouth_state.x;
			for(int state=1;state<4;state++){
				vec2 tile=vec2(state%2,state/2);
				vec4 tone=texture(mouth_sheet,(tile+mouth)*.5);
				result+=mouth_state[state]*mix(colour,tone.rgb,tone.a);
			}
			colour=result;
		}
#endif
		vec2 cheek=UV2-(UV2.x<.5?vec2(.223,.629):vec2(.777,.629));
		float flush=exp(-dot(cheek/vec2(.109,.051),cheek/vec2(.109,.051)));
		colour=mix(colour,colour*vec3(1.04,.54,.63)+vec3(.026,.004,.008),blush*flush);
	}
	vec3 facing=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float key=dot(facing,normalize(garden_sun));
	if(!portrait && face_light<.5){
		float shade=(1.-smoothstep(.10,.67,key))*(1.-smoothstep(.20,.57,dot(colour,vec3(.21,.72,.07))));
		vec3 sky_tint=courtyard_fill/max(.18,max(courtyard_fill.r,max(courtyard_fill.g,courtyard_fill.b)));
		colour=mix(colour,colour*sky_tint,shade*(colour_fusion?.09:.025));
	}
	if((illustrated || colour_fusion) && face_light<.5){
		float key_weight=colour_fusion?.45:.82;
		float ink=smoothstep(-.30,-.21,key);
		colour*=mix(vec3(1.),mix(vec3(.70,.76,.86),vec3(1.06,1.03,.99),ink),key_weight);
		float edge=1.-smoothstep(.07,.27,abs(dot(normalize(NORMAL),normalize(VIEW))));
		colour*=mix(vec3(1.),vec3(.59,.56,.65),key_weight*edge*(1.-face_light*.24));
	}
	ALBEDO = colour;
	NORMAL_MAP=face_light>.5 ? vec3(.5,.5,1.) : full_normals ? textureGrad(original_normals,atlas_layer(UV),dFdx(UV)*(3072./784.),dFdy(UV)*(3072./784.)).rgb : texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=face_light>.5 ? 0. : relief_strength;
	if(fabric_kind>0){
		float pitch=fabric_kind==2?69.:(fabric_kind==1?50.:40.);
		vec2 fiber=texture(weave,UV*pitch).rg*2.-1.;
		float fiber_depth=fabric_kind==2?.16:(fabric_kind==3?.35:.29);
		#ifdef REIMU_PORTRAIT
		NORMAL_MAP.xy+=fiber*.065;
		NORMAL_MAP_DEPTH=relief_strength;
#else
		NORMAL_MAP.xy+=fiber*fiber_depth;
		NORMAL_MAP_DEPTH=max(relief_strength,.43);
#endif
		float cotton=smoothstep(.29,.61,dot(colour,vec3(.21,.72,.07)));
		float close=1.-smoothstep(1.8,4.8,length(VERTEX));
		ALBEDO*=1.+dot(fiber,vec2(.064,.050))*(.66+close*cotton);
		BACKLIGHT=colour*cotton*.15*(1.-.68*shrine_weather.w);
	}
	float wet=shrine_weather.x*.27;
	ROUGHNESS = mix(.92,.60,wet);
	SPECULAR = .11*wet;
	if(fabric_kind>0){
		float linen=smoothstep(.24,.62,dot(colour,vec3(.21,.72,.07)));
		ROUGHNESS=mix(fabric_kind==2?.94:mix(.75,.89,linen),.66,wet*.63);
	}
	// Stable portrait lighting supplies the broad forms. World lights add contact and time of day.
	float shape=smoothstep(-.57,.76,dot(normalize(NORMAL),normalize(vec3(-.38,.59,.71))));
	float skin=smoothstep(.38,.63,face_light);
	float roll=illustrated?smoothstep(.18,.79,shape):shape;
	if(colour_fusion)roll=mix(shape,smoothstep(.22,.75,shape),.46);
	float night=shrine_weather.w;
	float cloth_luma=dot(colour,vec3(.2126,.7152,.0722));
	float night_cloth=mix(mix(.080,.122,roll),mix(.048,.078,roll),smoothstep(.42,.82,cloth_luma));
	float cloth_fill=mix(mix(.28,.38,roll),night_cloth,night);
#ifdef REIMU_PORTRAIT
	float madder=fabric_kind>0 ? smoothstep(.035,.19,colour.r-max(colour.g,colour.b)) : 0.;
	float pigment_light=cloth_luma;
	colour=mix(colour,vec3(pigment_light),.15*night*madder);
	ALBEDO=mix(ALBEDO,vec3(dot(ALBEDO,vec3(.2126,.7152,.0722))),.15*night*madder);
	cloth_fill=mix(cloth_fill,mix(.048,.082,roll),night*madder);
#endif
	// The painted values on the face carry the eyes, lips and brow. Warm only skin midtones.
	vec3 cloth_ambient=mix(vec3(.97,.978,.997),vec3(1.),roll);
	cloth_ambient=mix(cloth_ambient,vec3(1.04,.89,.74),night*shelter*.55);
	EMISSION=colour*cloth_ambient*cloth_fill;
	if(fabric_kind>0 && night>0.){
		// Let textiles pick up a little of the portrait light already present on exposed skin.
		vec3 bounce_tint=mix(vec3(1.),vec3(1.,.88,.84),.68+.27*shelter);
		float bounce=(.34-cloth_fill)*mix(.080,.126,roll)*night*(1.-.10*shrine_weather.x);
		EMISSION+=colour*bounce_tint*max(bounce,0.);
	}
	if(skin>.5){
		float flesh=smoothstep(.30,.62,dot(colour,vec3(.21,.72,.07)));
		vec3 peach=mix(colour,colour*vec3(1.045,.935,.902)+vec3(.010,.002,.003),flesh);
#ifdef REIMU_PORTRAIT
		peach*=mix(vec3(1.),vec3(1.012,1.001,.994),flesh);
#endif
		ALBEDO=peach;
		ROUGHNESS=1.; SPECULAR=0.; NORMAL_MAP_DEPTH=0.;
		float painted_fill=mix(.79,.34,night)*(1.-.10*shrine_weather.x);
		EMISSION=peach*mix(vec3(1.),vec3(1.,.88,.84),flesh*(.32+.45*shelter))*painted_fill;
	}
	if(hair_fiber){
		float hair_fill=mix(mix(.58,.72,roll),mix(.22,.29,roll),night)*(1.-.08*shrine_weather.x);
		EMISSION=colour*mix(hair_tint,vec3(1.015,.985,.94),roll*.52)*hair_fill;
		float crossing=dot(normalize(strand_axis),normalize(VIEW));
		float variability=.05*sin(UV.x*224.+sin(UV.y*61.));
#ifdef REIMU_PORTRAIT
		// Soft matte-silky anime sheen blended with natural hair pigment; no greasy scalp ring.
		float band=exp(-pow((crossing-.18+variability)/.21,2.));
		float volume=smoothstep(.10,.72,dot(normalize(NORMAL),normalize(VIEW)));
		float crown_calm=1.-.55*smoothstep(.50,.90,facing.y);
		EMISSION+=hair_spec_tint*mix(colour*1.35,vec3(1.,.94,.88),.30)*band*volume*crown_calm*(1.-.88*night);
#else
		float band=exp(-pow((crossing-.20+variability)/.125,2.));
		float volume=smoothstep(.06,.67,dot(normalize(NORMAL),normalize(VIEW)));
		EMISSION+=hair_spec_tint*band*volume*(1.-.88*night);
#endif
	}
	EMISSION*=mix(vec3(1.),(hair_fiber ? vec3(.76,.74,.72) : mix(vec3(.57,.505,.458),vec3(.72,.685,.675),skin)),shelter);
}
void light(){
	float wrapped = dot(NORMAL,LIGHT);
	float diffuse = mix(.075,.48,smoothstep(mix(-.16,-.34,face_light),mix(.64,.53,face_light),wrapped));
	vec3 incident=LIGHT_COLOR/3.141593;
	float luminance=dot(incident,vec3(.2126,.7152,.0722));
	float skin=smoothstep(.38,.63,face_light);
	float warm_local=(LIGHT_IS_DIRECTIONAL ? 0. : 1.)*shrine_weather.w;
	float sat_mix=mix(mix(.45,.72,warm_local),colour_fusion?.34:.25,skin);
	vec3 light_strength=mix(vec3(luminance),incident,sat_mix)*mix(.83,.71,skin);
	if(skin>.5){
		float ramp=smoothstep(-.12,.16,wrapped);
		vec3 skin_shadow=vec3(.96,.80,.77);
		vec3 tint=mix(skin_shadow,vec3(1.,.97,.945),ramp);
		vec3 skylight=mix(vec3(luminance),incident,mix(.09,.36,warm_local));
		DIFFUSE_LIGHT+=skylight*tint*(.038+.215*ramp+.035*smoothstep(.50,.75,wrapped))*ATTENUATION;
	} else if(hair_fiber){
		float visibility=LIGHT_IS_DIRECTIONAL ? mix(mix(.56,.18,shrine_weather.w),1.,ATTENUATION) : ATTENUATION;
		float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.1)*smoothstep(-.64,.48,wrapped);
#ifdef REIMU_PORTRAIT
		DIFFUSE_LIGHT+=light_strength*(vec3(1.01,.975,.93)*diffuse+vec3(.095,.076,.058)*rim)*visibility;
#else
		DIFFUSE_LIGHT+=light_strength*(vec3(1.04,.985,.88)*diffuse+vec3(.21,.142,.059)*rim)*visibility;
#endif
	} else {
		// Crucial: only directional sun/moon gets shadow-floor lift; local OmniLight3D lanterns MUST strictly obey ATTENUATION
		// so shadowed / out-of-range / distance-faded shrine lanterns never turn cloth into a glowing lightbulb at night!
		float cloth_vis=LIGHT_IS_DIRECTIONAL ? mix(mix(.26,.12,shrine_weather.w),1.,ATTENUATION) : ATTENUATION;
		float local_calm=mix(1.,0.72,warm_local*smoothstep(.45,.88,dot(ALBEDO,vec3(.21,.72,.07))));
		if(illustrated){
			float band=smoothstep(-.17,.015,wrapped);
			float mid=smoothstep(.28,.46,wrapped);
			float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),3.4)*smoothstep(.12,.80,wrapped);
			DIFFUSE_LIGHT+=light_strength*(vec3(.12,.13,.18)+band*vec3(.25,.23,.21)+mid*vec3(.20,.19,.17)+rim*vec3(.36,.27,.17))*cloth_vis*local_calm;
		} else {
			DIFFUSE_LIGHT+=light_strength*vec3(.995,1.,1.015)*diffuse*cloth_vis*local_calm;
		}
	}
	float wet_highlight=pow(max(0.,dot(normalize(LIGHT+VIEW),NORMAL)),24.)*.018*shrine_weather.x;
	SPECULAR_LIGHT+=light_strength*ATTENUATION*wet_highlight*(1.-skin);
	if(hair_fiber){
		vec3 half_dir=normalize(LIGHT+VIEW);
		float along=dot(normalize(strand_axis),half_dir)-.14;
#ifdef REIMU_PORTRAIT
		// Replace intense blonde plastic specular (.58) with subtle, broad, pigment-tinted matte silk.
		float band=exp(-along*along*20.)*smoothstep(-.05,.72,wrapped);
		vec3 w_norm=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		float crown_tame=1.-.62*smoothstep(.45,.88,w_norm.y);
		vec3 satin=mix(ALBEDO*1.35,vec3(.96,.88,.80),.22);
		SPECULAR_LIGHT+=satin*light_strength*(LIGHT_IS_DIRECTIONAL?mix(.30*(1.-shrine_weather.w),1.,ATTENUATION):ATTENUATION)*.085*crown_tame*band;
#else
		float band=exp(-along*along*65.)*smoothstep(-.07,.70,wrapped);
		SPECULAR_LIGHT+=vec3(1.,.86,.56)*light_strength*(LIGHT_IS_DIRECTIONAL?mix(.35*(1.-shrine_weather.w),1.,ATTENUATION):ATTENUATION)*.58*band;
#endif
	}
	if(fabric_kind>0){
		float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),2.5);
		float wrap=smoothstep(-.18,.74,wrapped);
		float luma=dot(ALBEDO,vec3(.21,.72,.07));
		float nap=fabric_kind==2?.17:(fabric_kind==3?.15:mix(.11,.085,smoothstep(.18,.70,luma)));
		float shoulder=pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))),9.);
		vec3 silk=mix(vec3(.74,.77,.88),vec3(1.,.96,.88),smoothstep(.14,.69,luma));
		SPECULAR_LIGHT+=light_strength*ATTENUATION*silk*nap*(rim*wrap+shoulder*.43);
	}
}
