shader_type spatial;
render_mode cull_back,diffuse_burley,specular_schlick_ggx;
#include "res://cinema_cloud.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;
uniform sampler2D fibres : filter_linear_mipmap_anisotropic,repeat_enable;
#include "res://bamboo_light.gdshaderinc"
uniform bool twig=false;
varying vec3 at_world;
varying float age;
void vertex(){
 at_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 age=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(42.41,11.735)))*412.69);
}
void fragment(){
 vec4 d=texture(fibres,vec2(UV.x*3.1,UV.y*.34));
 float powder=twig?0.:(1.-smoothstep(.011,.106,-UV2.y))*smoothstep(.0005,.019,-UV2.y);
 float line=twig?0.:1.-smoothstep(.002,.012,abs(UV2.y+.007));
 float scar=smoothstep(.36,.73,d.a)*smoothstep(.5,.87,age)*.17;
 vec3 living=mix(vec3(.11,.28,.08),vec3(.32,.44,.12),age);
 vec3 stalk=mix(living,vec3(.236,.207,.151),scar);
 stalk=mix(stalk,vec3(.53,.63,.38),powder*.43)*(1.+.23*line)*(.93+.16*d.b);
 float damp=shrine_weather.x;
 stalk=mix(stalk,vec3(.047,.060,.035),.32*(1.-smoothstep(.005,.092,UV2.x))*float(!twig));
 float lit=max(0.,dot(normalize(mat3(INV_VIEW_MATRIX)*NORMAL),garden_sun));
 stalk=mix(stalk,mix(vec3(.332,.658,.042),vec3(.578,.792,.107),age),lit*nte_noon_mix*.78);
 stalk*=1.+(d.b-.5)*.095*nte_noon_mix;
 ALBEDO=stalk*cinema_cloud(at_world,TIME)*(1.-.135*damp);
 float rim=pow(1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.),3.);
 EMISSION=vec3(.038,.095,.015)*rim*(.28+.72*max(0.,dot(-normalize(mat3(INV_VIEW_MATRIX)*VIEW),garden_sun)))*(1.-shrine_weather.w);
 float shade=1.-smoothstep(-.45,.45,dot(NORMAL,mat3(VIEW_MATRIX)*garden_sun));
 EMISSION+=stalk*vec3(.068,.125,.11)*shade*(1.-.92*shrine_weather.w);
 ROUGHNESS=mix(.30,.44,clamp(d.b*.61+powder*.39,0.,1.))*(1.-damp*.16);
 NORMAL_MAP=vec3(d.rg,1.);NORMAL_MAP_DEPTH=.16;
 SPECULAR=.30;
}
