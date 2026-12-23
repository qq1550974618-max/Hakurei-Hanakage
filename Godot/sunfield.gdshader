shader_type spatial;
render_mode diffuse_burley;
#include "res://walk_detail.gdshaderinc"
#include "res://meadow_wind.gdshaderinc"
global uniform vec4 shrine_weather;
global uniform vec3 garden_sun;
uniform sampler2D botanical : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D veins : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D cavity : filter_linear_mipmap;
uniform vec4 watch=vec4(0.0);
varying float variation;
varying float light_cloud;
varying float crease;
varying float frost;
void vertex(){
 vec3 anchor=MODEL_MATRIX[3].xyz;
 float seed=fract(.722*anchor.x+.177*anchor.z);
 vec3 sun=normalize(garden_sun+vec3(0.,.0001,0.));
 float neck=smoothstep(.99,1.23,VERTEX.y);
 float yaw=atan(-sun.x,max(.06,-sun.z))*neck;
 float pitch=(asin(clamp(sun.y,.22,.99))-radians(53.))*neck;
 // The same neck pivot and wind as the sun tracker. Rotate only the
 // first rows flanking the tea garden, in local space for each plant.
 if(watch.w>0.0 && abs(anchor.x+158.)<4.15 && abs(anchor.z+230.+1.67*sin((anchor.x+158.)*.163))<3.10){
    // A travelling reaction across the two verges, independent of frame rate.
    float across=anchor.x+158.;
    float delay=.055+.155*abs(across)+.14*seed+.14*step(0.,across);
    float beat=watch.w-delay;
    float attention=smoothstep(0.,.42,beat);
    float settle=smoothstep(.19,.43,beat)*(1.-smoothstep(.43,.80,beat));
    vec3 delta=(inverse(MODEL_MATRIX)*vec4(watch.xyz,1.)).xyz-vec3(0.,1.37,-.060);
    float y=atan(-delta.x,-delta.z);
    float x=atan(delta.y,max(.01,length(delta.xz)))-radians(53.);
    float swing=y-yaw;
    yaw+=neck*atan(sin(swing),cos(swing))*(attention+.066*settle);
    pitch=mix(pitch,x*neck,attention)-.14*settle*neck;
    // Bend with the head as it inclines. The root stays planted.
    float bend=smoothstep(.24,1.40,VERTEX.y);
    VERTEX.xz+=delta.xz/max(.06,length(delta.xz))*(.148*attention+.033*settle)*bend*bend;
 }
 float c=cos(pitch),s=sin(pitch),a=cos(yaw),b=sin(yaw);
 mat3 nod=mat3(vec3(a,0.,-b),vec3(b*s,c,a*s),vec3(b*c,-s,a*c));
 vec3 pivot=vec3(0.,1.37,-.060);
 VERTEX=pivot+nod*(VERTEX-pivot);
 NORMAL=nod*NORMAL;
 TANGENT=nod*TANGENT;
 BINORMAL=nod*BINORMAL;
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float stem=smoothstep(-.04,1.30,VERTEX.y);
 vec4 wake=flower_furrow(anchor);
 vec4 contact=skirt_push(wp);
 vec2 breeze=cluster_breeze(anchor.xz,seed,TIME)*(1.-shrine_weather.y);
 wp=bend_plant(wp,anchor,(wake.xy*1.22+breeze*1.09+contact.xy)*stem);
 crease=max(contact.z,wake.z*.91);
 wp.y-=.19*crease*stem;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(wp,1.)).xyz;
 variation=seed;
 light_cloud=hill_cloud(anchor.xz,TIME);
 frost=shrine_weather.y*smoothstep(.31,.94,(MODEL_NORMAL_MATRIX*NORMAL).y);
}
void fragment(){
 vec3 dye=texture(botanical,UV).rgb;
 float flower=1.-step(.25,UV.x);
 float wet=shrine_weather.x;
 float ao=texture(cavity,UV).r;
 dye*=mix(vec3(.90,.83,.77),vec3(1.,1.04,1.0),variation);
 dye*=hill_tint(light_cloud)*light_cloud*(1.-.12*wet)*(1.-.18*crease);
 ALBEDO=mix(dye,vec3(.72,.79,.89),.78*frost);
 AO=mix(.42,1.,ao);
 NORMAL_MAP=texture(veins,UV).rgb;
 NORMAL_MAP_DEPTH=.47;
 ROUGHNESS=.78-.13*flower-.16*wet;
 SPECULAR=.18;
 BACKLIGHT=dye*(.065+.204*flower);
}