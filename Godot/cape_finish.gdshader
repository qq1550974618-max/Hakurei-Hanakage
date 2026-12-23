shader_type spatial;
render_mode diffuse_burley;
global uniform vec4 shrine_weather;
uniform int kind=0;
uniform sampler2D timber:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slate:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D faults:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 at;
varying flat float mineral_lot;
void vertex(){
    mineral_lot=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.317,.181)))*341.37);
    at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(kind==1 || kind==5){
        vec3 ref=abs(NORMAL.y)<.93?vec3(0.,1.,0.):vec3(0.,0.,1.);
        TANGENT=normalize(cross(ref,NORMAL));BINORMAL=normalize(cross(NORMAL,TANGENT));
    }
}
// Each planar normal is rotated onto its projection axes before blending.
vec3 shore_relief(vec3 p,vec3 n,vec3 weight,float scale){
    vec3 side=sign(n);
    vec2 x=texture(faults,vec2(p.z*side.x,p.y)*scale).rg*2.-1.;
    vec2 y=texture(faults,vec2(p.x,p.z*side.y)*scale).rg*2.-1.;
    vec2 z=texture(faults,vec2(p.x*side.z,p.y)*scale).rg*2.-1.;
    return weight.x*vec3(0.,x.y,x.x*side.x)+weight.y*vec3(y.x,0.,y.y*side.y)+weight.z*vec3(z.x*side.z,z.y,0.);
}
void fragment(){
	float wet=shrine_weather.x;
	if(kind==3){
		float flicker=.984+.016*sin(TIME*2.8);
		float fibre=texture(grain,UV*2.).b;
		ALBEDO=vec3(.71,.57,.36)*(.87+.19*fibre);
		EMISSION=vec3(1.48,.58,.13)*(.86+.23*fibre)*shrine_weather.w*flicker;
		ROUGHNESS=.92;SPECULAR=.08;
	}else if(kind==2){
		ALBEDO=mix(vec3(.095,.092,.067),vec3(.24,.174,.091),COLOR.r);
		METALLIC=.77;ROUGHNESS=.42-.11*wet;
	}else if(kind==1 || kind==5){
		vec3 normal_world=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec3 weights=pow(abs(normal_world),vec3(3.));weights/=max(.0001,dot(weights,vec3(1.)));
		vec3 stone=texture(slate,at.yz*.59).rgb*weights.x+texture(slate,at.xz*.59).rgb*weights.y+texture(slate,at.xy*.59).rgb*weights.z;
		vec3 beds=at*vec3(.76,2.65,.87);
        beds.y+=dot(at.xz,vec2(.12,-.074));
        vec3 medium=shore_relief(beds,normal_world,weights,.82);
        vec3 fine=shore_relief(at+vec3(2.6,.95,7.1),normal_world,weights,6.8);
        vec3 bevel=medium*.86+fine*.49;
        bevel-=normal_world*dot(bevel,normal_world);
        vec3 bump=mat3(VIEW_MATRIX)*bevel;
        vec3 tangent_normal=normalize(vec3(dot(bump,normalize(TANGENT)),dot(bump,normalize(BINORMAL)),1.));
        NORMAL_MAP=tangent_normal*.5+.5;NORMAL_MAP_DEPTH=.69;
        float pore=clamp(.5+dot(medium,vec3(.71,.42,-.38)),0.,1.);
        float strata=smoothstep(-.42,.74,sin(4.20*beds.y+pore*2.3));
        float tide=1.-smoothstep(-11.5+.28,-11.5+1.35,at.y);
        float moss=smoothstep(.62,.87,normal_world.y)*smoothstep(-11.5+2.2,-11.5+2.9,at.y)*smoothstep(.28,.72,pore);
        vec3 mineral=stone*mix(vec3(.73,.83,.90),vec3(.94,.98,.99),strata);
        mineral*=mix(vec3(.91,.96,1.035),vec3(1.085,1.005,.92),mineral_lot);
        mineral=mix(mineral,vec3(.063,.105,.044)*(.78+.41*pore),.54*moss);
        if(kind==5){
            float granite_value=dot(stone,vec3(.22,.63,.15));
            mineral=mix(vec3(.155,.124,.099),vec3(.334,.285,.218),clamp(granite_value*2.5+.20*pore,0.,1.));
            NORMAL_MAP_DEPTH=.38;tide=0.;
        }
        ALBEDO=mineral*mix(1.,.58,tide)*(1.-.21*wet*(1.-tide));
        ROUGHNESS=mix(.79-.20*wet,.26+.12*pore,tide);
        SPECULAR=mix(.20+.08*wet,.43,tide);
	}else{
		vec3 bark=texture(timber,UV).rgb;
		vec4 fibres=texture(grain,UV*vec2(1.7,1.2));
		float salt=smoothstep(.54,.83,fibres.a+.11*(COLOR.r-.8));
		float knot=sin(7.*UV.y+fibres.b*2.)*sin(1.21*UV.x+COLOR.b*5.);
		vec3 wood=mix(bark*vec3(1.10,.93,.76),mix(vec3(.218,.178,.131),bark,.46),salt*.47);
		ALBEDO=(kind==4?mix(vec3(.17,.118,.043),vec3(.34,.25,.111),fibres.b):wood)*(.78+.25*COLOR.r+.04*knot)*(1.-.29*wet);
		NORMAL_MAP=vec3(fibres.rg,1.);NORMAL_MAP_DEPTH=kind==4?.28:.24;
		ROUGHNESS=mix(.75,.56,fibres.b)-.17*wet;SPECULAR=.19+.13*wet;
		AO=.82+.18*fibres.a;AO_LIGHT_AFFECT=.36;
	}
}
