shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform int species=0;
varying flat float pattern;
varying flat float joint;
varying vec3 rest;
mat2 rotate_pair(float a){float s=sin(a),c=cos(a);return mat2(vec2(c,s),vec2(-s,c));}
void vertex(){
    rest=VERTEX; joint=round(UV2.x); pattern=INSTANCE_CUSTOM.y;
    float seed=INSTANCE_CUSTOM.x,alert=INSTANCE_CUSTOM.z,pose=INSTANCE_CUSTOM.w;
    float t=TIME,side=sign(VERTEX.x);
    if(species==0 && joint==1.){
        float flap=sin(TAU*((14.+4.5*seed)*t+alert)+seed*63.);
        float angle=mix(.28+.77*flap,1.18+.065*sin(t*4.+seed),pose);
        angle+=(.11*flap)*smoothstep(.016,.048,abs(rest.x));
        VERTEX.xy=rotate_pair(side*angle)*(VERTEX.xy-vec2(side*.002,0.))+vec2(side*.002,0.);
        NORMAL.xy=rotate_pair(side*angle)*NORMAL.xy;
    }else if(species==2){
        float u=clamp((.14-rest.z)/.32,0.,1.);
        // Phase stays continuous as the fish beats its caudal fin faster during escape.
        float wave=sin(INSTANCE_CUSTOM.w*TAU-u*5.2);
        float yaw=wave*u*u*(.33+.48*alert);
        VERTEX.xz=rotate_pair(yaw)*(VERTEX.xz-vec2(0.,.086))+vec2(0.,.086);
        NORMAL.xz=rotate_pair(yaw)*NORMAL.xz;
    }else if(species>=3){
        float span=species==3?1.:.256;
        if(joint==1.){
            float wing=clamp(abs(rest.x)/(.54*span),0.,1.);
            float beat=sin(TAU*(species==3?2.6:8.6)*t+seed*22.-wing*.64);
            float angle=(.135+pose*(.69*beat+.17))*side;
            VERTEX.xy=rotate_pair(angle)*(VERTEX.xy-vec2(side*.045,.015)*span)+vec2(side*.045,.015)*span;
            NORMAL.xy=rotate_pair(angle)*NORMAL.xy;
            if(species==4){
                float fold=(1.-pose)*side*1.05;
                VERTEX.xz=rotate_pair(-fold)*VERTEX.xz;
                NORMAL.xz=rotate_pair(-fold)*NORMAL.xz;
            }
        }else if(joint==2. && species==4){
            float nod=.13*(1.-pose)*sin(t*4.4+seed*28.);
            VERTEX.yz=rotate_pair(nod)*(VERTEX.yz-vec2(.04,.10)*span)+vec2(.04,.10)*span;
            NORMAL.yz=rotate_pair(nod)*NORMAL.yz;
        }
    }
}
void fragment(){
    vec3 ink=COLOR.rgb;
    if(species==0 && joint==1.){
        vec3 colour=pattern<.335?vec3(.98,.66,.14):(pattern<.67?vec3(.94,.89,.81):vec3(.93,.46,.63));
        float span=abs(rest.x)/.050, along=rest.z/.05;
        float fan=abs(sin(atan(along-.03,span+.04)*15.+.64*span));
        float edge=smoothstep(.67,.96,span+.12*sin(along*23.));
        float pigment=mix(.96,.65,1.-smoothstep(.04,.14,fan));
        ink=mix(colour*pigment,vec3(.15,.105,.08),edge*.85);
        float pearl=smoothstep(.35,.82,sin(along*54.+.7))*smoothstep(.71,.77,span)*(1.-smoothstep(.85,.93,span));
        ink=mix(ink,vec3(1.,.92,.61),pearl*.85);BACKLIGHT=colour*.75;
    }else if(species==2 && joint==0. && max(ink.r,ink.g)>.34){
        vec2 p=rest.zx*vec2(24.,38.);
        float patch=sin(p.x*2.20+sin(p.y*2.1+pattern*15.))+.62*cos(p.x*1.08-p.y*2.53+pattern*7.);
        float back=smoothstep(-.045,.014,rest.y);
        vec3 base=pattern>.67?vec3(.83,.53,.105):vec3(.92,.85,.76);
        if(pattern<=.67)base=mix(base,vec3(.78,.106,.038),smoothstep(.04,.27,patch)*back);
        if(pattern>.33 && pattern<=.67)base=mix(base,vec3(.048,.055,.047),smoothstep(.58,.90,cos(p.x*2.7+p.y*.74))*back*.94);
        float scales=.967+.033*cos(rest.z*367.+cos(rest.y*430.)*.85);
        ink=base*scales*(.77+.23*back);
    }
    ALBEDO=ink;ROUGHNESS=species==2?.38:.79;SPECULAR=species==2?.32:.15;
}
