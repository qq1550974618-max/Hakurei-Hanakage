shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
global uniform vec4 shrine_weather;
uniform vec3 mountain_tint = vec3(1.);
uniform bool raised_fold=false;
uniform bool baked_copper=false;
uniform sampler2D bloom : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patina_albedo : source_color,filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
uniform sampler2D patina_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patina_rough : filter_linear_mipmap_anisotropic,repeat_enable,hint_default_white;
varying vec3 point;
varying vec3 world_n;
varying float slope;
#include "res://cinema_cloud.gdshaderinc"
#include "res://roof_snow.gdshaderinc"
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    slope=world_n.y;
    if(shrine_weather.y>.05) {
        float lift=roof_snow_lift(point,slope,shrine_weather.y,raised_fold);
        VERTEX+=inverse(mat3(MODEL_MATRIX))*vec3(0.,lift,0.);
    }
}
void fragment(){
    float roof_ao=baked_copper ? clamp(COLOR.r,0.,1.) : 1.;
    float warmth=baked_copper ? (COLOR.g*2.-1.) : 0.;
    vec3 wn=normalize(world_n);
    float side_w=smoothstep(.25,.75,abs(wn.x)/(abs(wn.x)+abs(wn.z)+.001));
    vec2 ruv=mix(vec2(point.x*.38,point.z*.34-point.y*.44),vec2(point.z*.38,point.x*.34-point.y*.44),side_w);
    vec3 p_mix=mix(texture(patina_albedo,ruv).rgb,texture(patina_albedo,ruv*2.15+vec2(.31,.57)).rgb,.38);
    float rough_map=mix(texture(patina_rough,ruv).r,texture(patina_rough,ruv*2.15).r,.42);
    vec3 n_lo=texture(patina_normal,ruv).rgb;
    vec3 n_hi=texture(patina_normal,ruv*2.15).rgb;
    vec2 wp=point.xz+point.y*vec2(.165,.19);
    float cloud=texture(bloom,mat2(vec2(.073,.038),vec2(-.038,.073))*wp).a;
    float drift=texture(bloom,wp*.142+vec2(.11,.69)).b;
    float p_luma=dot(p_mix,vec3(.2126,.7152,.0722));
    float mineral=smoothstep(.12,.88,.54*cloud+.26*drift+.20*p_luma);
    float bronze_patch=smoothstep(.02,.18,p_mix.r-p_mix.g*.78);
    vec3 copper=mix(vec3(.018,.058,.044),vec3(.038,.112,.082),mineral);
    copper*=mix(vec3(1.),clamp((p_mix/max(.08,p_luma))*vec3(.82,1.10,.96),vec3(.65),vec3(1.32)),.48);
    copper=mix(copper,vec3(.055,.044,.026),clamp(bronze_patch*.58+(1.-roof_ao)*.28,0.,.62));
    copper*=mountain_tint*(1.+vec3(.055,.016,-.038)*warmth);
    if(raised_fold)copper=mix(copper*vec3(1.06,1.02,.92),vec3(.072,.084,.058),.26);
    float rain=shrine_weather.x;
    float snow=smoothstep(.04,.82,shrine_weather.y)*smoothstep(.18,.72,slope);
    if(raised_fold) snow*=.84;
    ALBEDO=mix(copper*(1.-.18*rain)*cinema_cloud(point,TIME),vec3(.78,.85,.91)*(.94+.06*drift),snow);
    NORMAL_MAP=normalize(vec3((n_lo.rg+n_hi.rg-1.)*.78,1.))*.5+.5;
    NORMAL_MAP_DEPTH=(raised_fold?.15:.24)*(1.-snow*.85);
    float dry_rough=raised_fold ? mix(.26,.38,rough_map) : mix(.36,.54,rough_map);
    ROUGHNESS=mix(mix(dry_rough,.17,rain),.86,snow);
    METALLIC=(raised_fold ? .50 : mix(.22,.34,1.-rough_map))*(1.-snow);
    SPECULAR=mix(.42,.24,snow);
    AO=mix(mix(.40,1.0,roof_ao),1.0,snow*.72);
    AO_LIGHT_AFFECT=.76;
}
