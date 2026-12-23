shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
global uniform vec4 shrine_weather;
global uniform vec4 omote_art;
uniform sampler2D rock_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D moss_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D roof_cover:filter_linear,repeat_disable;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
#include "res://cinema_cloud.gdshaderinc"
vec3 planar(sampler2D surface,vec3 p,vec3 axis){
    return texture(surface,p.yz).rgb*axis.x+texture(surface,p.xz).rgb*axis.y+texture(surface,p.xy).rgb*axis.z;
}
void fragment(){
    vec3 n=normalize(world_n);
    vec3 axis=pow(abs(n)+vec3(.001),vec3(4.)); axis/=dot(axis,vec3(1.));
    vec3 ink=planar(rock_map,world_p*.73,axis);
    vec3 quilt=planar(moss_map,world_p*1.23,axis);
    vec3 grit=planar(grain,world_p*3.26,axis);
    float ridge=clamp(.50*COLOR.r+.30*grit.b+.20*ink.r,.0,1.);
    float moss=smoothstep(.23,.8,n.y)*smoothstep(.24,.72,COLOR.b*.74+quilt.g*.96+grit.b*.23);
    float level=dot(ink,vec3(.22,.64,.14));
    vec3 stone=mix(vec3(.154,.147,.139),vec3(.346,.346,.320),clamp(.61*ridge+.85*level,.0,1.));
    vec3 algae=mix(vec3(.048,.079,.028),vec3(.149,.202,.079),clamp(quilt.g*2.7+grit.b*.28,0.,1.));
    ALBEDO=mix((stone*.70+ink*.30)*(.69+.84*sqrt(max(.001,level))),algae*(.74+.39*grit.b),moss);
    float approach=smoothstep(15.,17.,world_p.z)*(1.-smoothstep(40.,43.,world_p.z))
        *(1.-smoothstep(7.1,9.5,abs(world_p.x)))*step(.5,omote_art.y);
    // Keep the existing stone and lichen. Reduce the photo-grain contrast only by the stairs.
    ALBEDO=mix(ALBEDO,mix(stone*.78,algae*.93,moss),approach*.28);
    if(shrine_weather.y>.05){
        vec2 rg=texture(roof_cover,(world_p.xz*vec2(1.,-1.)+vec2(54.,84.))/vec2(108.,166.)).rg;
        float sky=smoothstep(-.44,-.025,world_p.y-(dot(rg,vec2(65280.,255.)/65535.)*54.-16.));
        ALBEDO=mix(ALBEDO,vec3(.70,.76,.81),sky*shrine_weather.y*smoothstep(.36,.93,n.y));
    }
    NORMAL_MAP=vec3(.5+(grit.rg-.5)*.47,1.);
    NORMAL_MAP_DEPTH=.48-.097*approach;
    AO=clamp(.42+.51*COLOR.r+.16*ridge,.50,1.);
    AO_LIGHT_AFFECT=.52;
		float wet=shrine_weather.x*(1.-shrine_weather.y);
		ALBEDO*=1.-wet*mix(.28,.38,clamp(1.-ridge,0.,1.));
		float border=max(smoothstep(19.5,23.8,world_p.z),1.-smoothstep(-2.75,-1.8,world_p.y));
		float shoulder=(1.-smoothstep(14.,18.,abs(world_p.x)))*(1.-smoothstep(40.,44.,world_p.z))*smoothstep(10.,16.,world_p.z);
		float outside_gi=border*shoulder;
		// Reconstruct the small skylight contribution lost on the interior side of the probe.
		float damp_sky=wet*shoulder*(1.-.88*border)*(1.-shrine_weather.w);
		IRRADIANCE=vec4(vec3(.80,.83,.84),.92*damp_sky*smoothstep(.12,.75,n.y));
		ALBEDO*=mix(vec3(1.),vec3(.76,.72,.66),outside_gi*wet*smoothstep(.25,.85,n.y));
		float cover=moss;
		float relief=clamp(ridge,0.,1.);
		ROUGHNESS=mix(.81,mix(.515-.15*relief,.696-.11*relief,cover),wet);
		SPECULAR=mix(.23,mix(.287,.243,cover),wet);
    ALBEDO*=cinema_cloud(world_p,TIME);
}