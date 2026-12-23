shader_type spatial;
#include "res://walk_detail.gdshaderinc"
uniform bool botany_visible=false;
render_mode cull_disabled,diffuse_burley;
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
varying float blade_h;
varying float lightness;
varying float flattened;
void vertex(){
    vec3 root=(MODEL_MATRIX*vec4(UV2.x,0.,UV2.y,1.)).xyz;
    vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float lod=1.-smoothstep(29.+INSTANCE_CUSTOM.b*6.,47.+INSTANCE_CUSTOM.b*5.,distance(root,detail_origin(CAMERA_POSITION_WORLD)));
    if(botany_visible)lod*=mix(.52,1.,smoothstep(15.,26.,distance(root,detail_origin(CAMERA_POSITION_WORLD))));
    p=mix(root,p,lod);
    vec4 mark=flower_furrow(root);
    vec4 body_push=skirt_push(p);
    vec2 sway=cluster_breeze(MODEL_MATRIX[3].xz,INSTANCE_CUSTOM.b,TIME);
    float tip_w=pow(UV.y,1.18);
    vec2 force=(mark.xy*1.65+body_push.xy*1.32+sway)*tip_w;
    p=bend_plant(p,root,force);
    p.y-=min(.22,max(0.,p.y-root.y)*.55)*max(body_push.z,mark.z*.85)*tip_w;
    VERTEX=(inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
    blade_h=UV.y;
    flattened=mark.z;
    lightness=hill_cloud(root.xz,TIME)*(.86+.16*COLOR.g);
    NORMAL=normalize(vec3(NORMAL.x*.36,1.,NORMAL.z*.36));
}
void fragment(){
    vec3 c=mix(vec3(.034,.105,.035),mix(vec3(.16,.34,.091),vec3(.28,.44,.13),COLOR.g),smoothstep(.02,.94,blade_h));
    c*=hill_tint(lightness)*lightness*(1.-.28*flattened);
    ALBEDO=mix(c,vec3(.75,.80,.77),shrine_weather.y*(.66+.26*blade_h));
    BACKLIGHT=c*(.24+.40*blade_h);ROUGHNESS=.83-.13*shrine_weather.x;SPECULAR=.10;
	BACKLIGHT*=1.-.83*shrine_weather.y;
}
