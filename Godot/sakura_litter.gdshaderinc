// Distribution is baked from the planted trees and stone edges, in world metres.
#include "res://petal_roof.gdshaderinc"
global uniform float petal_ground_fraction;
uniform sampler2D sakura_density : filter_linear_mipmap, repeat_disable;
uniform sampler2D fallen_petals : filter_linear_mipmap_anisotropic, repeat_enable;
vec4 litter_at(vec3 w, vec3 eye, float wet, bool mountain){
	if(petal_ground_fraction<.001)return vec4(0.);
	vec2 uv=mountain?(w.xz-vec2(-128.,-221.))/vec2(256.,159.):(w.xz+24.)/48.;
	if(any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) return vec4(0.);
	float view_range=1.-smoothstep(27.,51.,distance(eye,w));
	if(view_range<=.0 || sheltered_petal(w)>.5) return vec4(0.);
	float load=texture(sakura_density,vec2((uv.x+float(mountain))*.5,uv.y)).r;
	if(!mountain){
        float road=(1.-smoothstep(2.2,3.8,abs(w.x)))*smoothstep(-17.,-10.,w.z)*(1.-smoothstep(9.,16.,w.z));
        load*=mix(.83,.11,road);
        load*=mix(1.,smoothstep(.48,1.28,abs(w.x)),road);
    }
    if(load<.014) return vec4(0.);
	// The grain rotates with the prevailing wind. Sharp foreground clefts become a soft carpet in the distance.
	vec2 chart=mat2(vec2(.902,.431),vec2(-.431,.902))*w.xz*.91;
	vec4 tissue=texture(fallen_petals,chart);
	float near_d=1.-smoothstep(5.,13.,distance(eye,w));
	float reveal=smoothstep(1.-load-.045,1.-load+.055,tissue.r);
	float coverage=mix(pow(load,1.44)*.78,tissue.a*reveal,near_d)*view_range;
	float curled=smoothstep(.21,.73,tissue.b);
	vec3 pink=mix(vec3(.47,.225,.247),vec3(.90,.69,.64),tissue.g);
	pink*=mix(.82,1.07,curled)*(1.-.25*wet);
	return vec4(pink,coverage*petal_ground_fraction);
}
