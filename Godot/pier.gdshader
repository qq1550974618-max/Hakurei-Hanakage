shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec4 shrine_weather;
uniform sampler2D face : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cavities : hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint:source_color=vec4(1.);
uniform float roughness=.63;
uniform bool stone=false;
varying vec3 absolute_point;
void vertex(){
 absolute_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 vec3 base=texture(face,UV).rgb;
 vec3 surface=base*tint.rgb;
 float wear=dot(base,vec3(.23,.63,.14));
 float ash=smoothstep(.22,.48,wear);
 float fleck=smoothstep(.25,.64,texture(face,UV*2.13+vec2(.21,.46)).g);
 float upward=smoothstep(.43,.95,n.y);
 float wet=shrine_weather.x*(.47+.53*upward);
 float ao=texture(cavities,UV).r;
 if(stone){
    float crack=texture(face,absolute_point.xz*.32).r;
    float moss=(1.-smoothstep(.241,.46,crack))*smoothstep(.64,1.24,abs(absolute_point.x-3.31814));
    surface=mix(surface*vec3(.841,.88,.892)*(.889+.19*fleck),vec3(.083,.111,.062),moss*.33);
    surface*=.89+.159*smoothstep(.13,.53,wear);
 }else{
    // Directional grain stays in the UV basis of each rail, board, seat and brace.
    surface*=.818+.11*upward+.094*smoothstep(.075,.265,wear);
    surface=mix(surface,vec3(.226,.164,.111),(.037+.094*ash)*upward);
 }
 float snow=shrine_weather.y*upward*smoothstep(.19,.73,upward+.24*fleck);
 ALBEDO=mix(surface*(1.-wet*.23),vec3(.696,.761,.833)*(.94+.08*fleck),.83*snow);
 NORMAL_MAP=texture(relief,UV).rgb;
 NORMAL_MAP_DEPTH=(stone?.77:.65)*(1.-.58*snow);
 ROUGHNESS=clamp(roughness+(wear-.26)*.14-.21*wet+.16*snow,.29,.93);
 SPECULAR=(stone?.23:.281)+.142*wet;
 AO=ao;AO_LIGHT_AFFECT=.3;
}