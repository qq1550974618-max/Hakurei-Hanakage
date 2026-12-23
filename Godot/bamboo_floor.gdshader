shader_type spatial;
render_mode cull_disabled, diffuse_burley;
global uniform vec4 shrine_weather;
varying float variation;
void vertex(){vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;variation=.5+.5*sin(p.x*2.7+p.z*1.45);}
void fragment(){
    float spine=1.-smoothstep(.015,.13,abs(UV.x-.5));
    float tip=smoothstep(.15,.9,UV.y);
    vec3 pigment=mix(vec3(.16,.092,.037),vec3(.31,.207,.079),.45*tip+.55*variation);
    pigment*=.91+.09*spine;
    ALBEDO=mix(pigment,vec3(.61,.65,.63),shrine_weather.y*.78);
    EMISSION=pigment*vec3(.083,.103,.093)*(1.-shrine_weather.w);
    BACKLIGHT=pigment*.16;ROUGHNESS=.81-.10*shrine_weather.x;SPECULAR=.09;
}
