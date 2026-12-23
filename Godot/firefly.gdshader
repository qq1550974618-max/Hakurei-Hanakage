shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float visibility=0.0;
varying float halo;
varying float pulse;
varying float camera_fade;
void vertex(){
    halo=step(3.5,UV2.x);
    pulse=mix(.035,1.,pow(.5+.5*sin(TIME*TAU*(.35+.50*INSTANCE_CUSTOM.x)+INSTANCE_CUSTOM.y*TAU),1.25));
    vec3 core=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
    vec4 projected=PROJECTION_MATRIX*vec4(core,1.);
    vec2 screen=abs(projected.xy/max(.001,projected.w));
    camera_fade=smoothstep(1.30,4.10,-core.z)*(1.-smoothstep(.68,.995,max(screen.x,screen.y)));
    pulse=mix(.26+.39*pulse,pulse,camera_fade);
    if(halo>.5){
        POSITION=PROJECTION_MATRIX*vec4(core+vec3(VERTEX.xy*mix(1.20,2.2,camera_fade)*(.73+.32*pulse),0.),1.);
    }else{
        POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
    }
}
void fragment(){
    float d=length(2.*UV-1.);
    float haze=exp(-d*d*5.2)*(1.-smoothstep(.58,1.,d));
    ALBEDO=mix(vec3(.30,.25,.079),vec3(3.4,2.85,.92),pulse);
    ALPHA=visibility*camera_fade*(halo>.5?haze*.62*pulse:(.19+.70*pulse));
}
