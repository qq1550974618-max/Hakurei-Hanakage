#include "res://cinema_cloud.gdshaderinc"
global uniform vec4 horizon_scatter;
float hill_cloud(vec2 p,float t){
    float density=smoothstep(.31,.67,sky_density(p,t));
    float hill=smoothstep(71.,85.,-p.y);
    float clear=mix(mix(.84,1.035,density),mix(.60,1.06,density),hill);
    if(hk_fx.y>.5){
        vec2 sky_p=(p+vec2(-1.14,.46)*t)*.0085;
        float moving=textureLod(cloud_density_fbm,sky_p+vec2(.49,.13),0.).r;
        clear*=mix(.828,1.074,smoothstep(.29,.66,.48*density+.52*moving));
    }
    return mix(clear,.92,horizon_scatter.a*.84);
}
vec3 hill_tint(float shade){
	return mix(vec3(.82,.85,.98),vec3(1.06,1.02,.94),smoothstep(.62,1.065,shade));
}
